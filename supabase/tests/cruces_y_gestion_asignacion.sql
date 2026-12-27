-- Ejecutar en Test. Revierte solicitudes, historial y avisos sin ejecutar el job de envíos.
begin;

create function pg_temp.crear_solicitud_cruce(
  p_admin uuid,p_cliente uuid,p_ciudad uuid,p_servicio uuid,p_cuota numeric,
  p_fecha date,p_hora time,p_proveedor uuid default null
) returns public.solicitudes_servicio language plpgsql as $$
declare s public.solicitudes_servicio;
begin
  perform set_config('hulp_sprint4.tipo_alta',case when p_proveedor is null then 'abierta' else 'directa' end,true);
  insert into public.solicitudes_servicio(
    usuario_id,ciudad_id,servicio_id,ubicacion,fecha,hora,precio,precio_base,profesional_id,
    estado,estado_pago,tipo,forma_pago,ticket,finanzas_version,finanzas_revision
  ) values (
    p_cliente,p_ciudad,p_servicio,'Prueba transaccional de cruces',p_fecha,p_hora,p_cuota,p_cuota,
    p_proveedor,'entrantes','pendiente','externo','app',null,1,0
  ) returning id into s.id;
  perform hulp_finanzas.guardar_v1(s.id,0,p_admin,
    jsonb_build_object('precio_base',p_cuota,'precio',p_cuota,'requiere_fe',false),
    '[]'::jsonb,'Prueba de cruces');
  select * into strict s from public.solicitudes_servicio where id=s.id;
  return s;
end;
$$;

do $test$
declare
  hoy date := (clock_timestamp() at time zone 'America/Bogota')::date;
  operador uuid;
  cliente uuid;
  proveedor uuid;
  ciudad uuid;
  ciudad_nombre text;
  servicio uuid;
  cuota numeric;
  minutos integer;
  primera public.solicitudes_servicio;
  segunda public.solicitudes_servicio;
  contigua public.solicitudes_servicio;
  abierta public.solicitudes_servicio;
  directa public.solicitudes_servicio;
  otra_directa public.solicitudes_servicio;
  directa_para_rechazar public.solicitudes_servicio;
  reabierta uuid;
begin
  select id into strict operador from public.usuarios where rol='administrador' limit 1;
  select id into strict cliente from public.usuarios where rol='usuario' limit 1;
  select c.id,c.nombre,s.id,s.precio,hulp_ofertas.minutos_catalogo(s.id)
    into strict ciudad,ciudad_nombre,servicio,cuota,minutos
  from public.ciudades c cross join public.servicios s
  where c.nombre='Bogotá D.C.' and c.activo and s.estado='activo' and s.precio>0
    and hulp_ofertas.minutos_catalogo(s.id) between 30 and 480
  limit 1;
  proveedor:=gen_random_uuid();
  insert into auth.users(id,last_sign_in_at) values(proveedor,now());
  insert into public.usuarios(id,nombres,apellidos,rol,verificado,disponibilidad,ciudad)
    values(proveedor,'Profesional','Prueba','proveedor','verificado',true,ciudad_nombre);
  insert into public.profesional_servicios(usuario_id,servicio_id) values(proveedor,servicio);

  assert hulp_ofertas.franja_servicio(hoy,time '22:00',480)
    && hulp_ofertas.franja_servicio(hoy+1,time '01:00',240), 'Cruce entre días';
  assert not (hulp_ofertas.franja_servicio(hoy,time '08:00',240)
    && hulp_ofertas.franja_servicio(hoy,time '12:00',480)), 'Franjas contiguas';
  assert hulp_ofertas.franja_servicio(hoy,time '08:00',null)
    && hulp_ofertas.franja_servicio(hoy,time '19:00',30), 'Duración desconocida protege el día';

  primera:=pg_temp.crear_solicitud_cruce(operador,cliente,ciudad,servicio,cuota,hoy+1,time '08:00');
  segunda:=pg_temp.crear_solicitud_cruce(operador,cliente,ciudad,servicio,cuota,hoy+1,time '08:15');
  contigua:=pg_temp.crear_solicitud_cruce(operador,cliente,ciudad,servicio,cuota,hoy+1,
    time '08:00'+make_interval(mins=>minutos));
  assert (select d.minutos from hulp_ofertas.duraciones_solicitud d where d.solicitud_id=primera.id)=minutos,
    'Se guarda la duración operativa';
  assert hulp_ofertas.esta_disponible(primera.publicacion_id,proveedor)
    and hulp_ofertas.esta_disponible(segunda.publicacion_id,proveedor), 'Ambas ofertas empiezan visibles';
  perform public.solicitud_transicion_sprint4(proveedor,primera.id,'aceptar',gen_random_uuid(),primera.publicacion_id);
  assert not hulp_ofertas.esta_disponible(segunda.publicacion_id,proveedor), 'Aceptar oculta el cruce';
  assert hulp_ofertas.esta_disponible(contigua.publicacion_id,proveedor), 'Un servicio contiguo sigue visible';
  begin
    perform public.solicitud_transicion_sprint4(proveedor,segunda.id,'aceptar',gen_random_uuid(),segunda.publicacion_id);
    raise exception 'Una segunda aceptación cruzada debe fallar';
  exception when sqlstate 'PT409' then
    assert sqlerrm like '%cruza%', 'La segunda aceptación falla por el cruce';
  end;

  perform set_config('request.jwt.claims',jsonb_build_object('sub',operador,'role','authenticated')::text,true);
  assert exists(select 1 from public.solicitud_cruces_admin_v1(proveedor,segunda.id,
    jsonb_build_array(jsonb_build_object('fecha',hoy+1,'hora','08:15','servicio_id',servicio)))),
    'Admin recibe un aviso de cruce';
  perform public.solicitud_asignar_sprint4(operador,segunda.id,'directa',proveedor,segunda.publicacion_id);
  select * into segunda from public.solicitudes_servicio where id=segunda.id;
  assert segunda.tipo_asignacion='directa' and not hulp_ofertas.esta_disponible(segunda.publicacion_id,proveedor),
    'Admin puede guardar la Directa cruzada y su destinatario no puede aceptarla aún';
  assert hulp_ofertas.oferta_visible(segunda.publicacion_id,proveedor)
    and not hulp_ofertas.oferta_visible(segunda.publicacion_id,cliente),
    'Solo el destinatario ve la Directa cruzada';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',proveedor,'role','authenticated')::text,true);
  assert public.puede_leer_solicitud_sprint4(segunda.id), 'Talento puede leer la Directa cruzada';
  assert exists(select 1 from public.solicitud_directa_cruces_talento_v1() where solicitud_id=segunda.id),
    'Talento recibe la señal de cruce';
  directa_para_rechazar:=pg_temp.crear_solicitud_cruce(
    operador,cliente,ciudad,servicio,cuota,hoy+1,time '08:15',proveedor);
  assert hulp_ofertas.oferta_visible(directa_para_rechazar.publicacion_id,proveedor)
    and not hulp_ofertas.esta_disponible(directa_para_rechazar.publicacion_id,proveedor),
    'La Directa en conflicto sigue visible sin habilitar la aceptación';
  perform public.solicitud_transicion_sprint4(proveedor,directa_para_rechazar.id,
    'rechazar',gen_random_uuid(),directa_para_rechazar.publicacion_id);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',operador,'role','authenticated')::text,true);
  perform public.solicitud_asignar_sprint4(operador,primera.id,'abierta',null,primera.publicacion_id);
  assert exists(select 1 from public.solicitudes_servicio where id=primera.id and estado='entrantes'
    and profesional_id is null and fecha_aceptacion is null), 'Admin puede quitar al profesional aceptado';
  assert exists(select 1 from public.solicitud_estado_eventos where solicitud_id=primera.id
    and accion='reemplazar_proveedor' and actor_id=operador), 'El retiro se atribuye al equipo';
  assert hulp_ofertas.esta_disponible(segunda.publicacion_id,proveedor), 'Quitar la aceptada libera la Directa';

  abierta:=pg_temp.crear_solicitud_cruce(operador,cliente,ciudad,servicio,cuota,hoy+2,time '08:15');
  directa:=pg_temp.crear_solicitud_cruce(operador,cliente,ciudad,servicio,cuota,hoy+2,time '08:00',proveedor);
  otra_directa:=pg_temp.crear_solicitud_cruce(operador,cliente,ciudad,servicio,cuota,hoy+2,time '08:15',proveedor);
  assert not hulp_ofertas.esta_disponible(abierta.publicacion_id,proveedor)
    and hulp_ofertas.esta_disponible(directa.publicacion_id,proveedor)
    and not hulp_ofertas.esta_disponible(otra_directa.publicacion_id,proveedor),
    'La primera Directa reserva el intervalo';
  perform public.solicitud_transicion_sprint4(proveedor,directa.id,'rechazar',gen_random_uuid(),directa.publicacion_id);
  assert hulp_ofertas.esta_disponible(otra_directa.publicacion_id,proveedor), 'El rechazo libera la otra Directa';
  select publicacion_id into reabierta from public.solicitudes_servicio where id=directa.id;
  assert not hulp_ofertas.esta_disponible(reabierta,proveedor), 'La rechazada excluye al destinatario';
  assert (select asignacion_admin->>'rechazado_por' from public.vw_solicitudes_servicios_completa
    where solicitud_id=directa.id) is not null, 'Admin recibe los datos del rechazo';
  perform public.solicitud_transicion_sprint4(proveedor,otra_directa.id,'rechazar',gen_random_uuid(),otra_directa.publicacion_id);
  assert hulp_ofertas.esta_disponible(abierta.publicacion_id,proveedor), 'Se recuperan las otras ofertas';

  perform set_config('request.jwt.claims',jsonb_build_object('sub',cliente,'role','authenticated')::text,true);
  assert (select asignacion_admin from public.vw_solicitudes_servicios_completa
    where solicitud_id=directa.id) is null, 'Los datos de asignación son administrativos';
  begin
    perform public.solicitud_cruces_admin_v1(proveedor,segunda.id,'[]'::jsonb);
    raise exception 'Un cliente no puede consultar la agenda de un profesional';
  exception when insufficient_privilege then null;
  end;
end;
$test$;

set constraints all immediate;
select 'Cruces, prioridad, retiro, rechazo y permisos verificados' as resultado;
rollback;
