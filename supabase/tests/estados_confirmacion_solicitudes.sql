-- Verificación funcional en Test. Las solicitudes nuevas se revierten.
begin;
do $test$
declare
  operador uuid;
  cliente uuid;
  ciudad uuid;
  servicio uuid;
  cuota numeric;
  alta uuid;
  tercero uuid;
  profesional uuid := gen_random_uuid();
  oferta uuid;
  republicada uuid;
  aceptacion jsonb;
  lote jsonb;
  movil uuid;
  ficha jsonb;
  fin jsonb;
  fecha_prueba date := (clock_timestamp() at time zone 'America/Bogota')::date + 2;
begin
  select id into strict operador from public.usuarios where rol='administrador' limit 1;
  select id into strict cliente from public.usuarios where rol='usuario' limit 1;
  select c.id,s.id,s.precio into strict ciudad,servicio,cuota
  from public.ciudades c cross join public.servicios s
  where c.nombre='Bogotá D.C.' and c.activo and s.estado='activo' and s.precio>0
  limit 1;
  ficha := jsonb_build_object('usuario_id',cliente,'servicio_id',servicio,'ciudad_id',ciudad,
    'ubicacion','Prueba de confirmación','fecha',fecha_prueba,'hora','08:00','forma_pago','directo');
  fin := jsonb_build_object('precio_base',cuota,'precio',cuota);
  alta := (public.solicitud_crear_sprint4(operador,ficha,fin,'[]','abierta')->>'solicitud_id')::uuid;
  assert exists (select 1 from public.vw_solicitudes_servicios_completa where solicitud_id=alta
     and estado_solicitud='entrantes' and estado_operativo='confirmado' and estado_cliente='confirmado'
     and confirmacion_whatsapp_registrada and confirmacion_origen='admin');
  movil := (public.solicitud_crear_sprint4(cliente,ficha,fin,'[]',null)->>'solicitud_id')::uuid;
  assert exists (select 1 from public.vw_solicitudes_servicios_completa where solicitud_id=movil
     and estado_operativo='entrantes' and estado_cliente='entrantes' and not confirmacion_whatsapp_registrada);
  perform public.solicitud_confirmar_whatsapp_v1(operador,movil);
  perform public.solicitud_confirmar_whatsapp_v1(operador,movil);
  assert exists (select 1 from public.vw_solicitudes_servicios_completa where solicitud_id=movil
     and estado_operativo='confirmado' and estado_cliente='confirmado'
     and confirmacion_whatsapp_registrada and confirmacion_origen='whatsapp');
  assert exists (select 1 from jsonb_array_elements(public.solicitud_agenda_dia_v1(fecha_prueba)->'filas') fila
    where fila->>'solicitud_id'=alta::text and fila->>'estado_operativo'='confirmado');
  lote := public.solicitud_lote_admin_v1(operador,gen_random_uuid(),
    ficha - array['fecha','hora','servicio_id','forma_pago'],'abierta',
    jsonb_build_array(
      jsonb_build_object('clave',gen_random_uuid(),'fecha',fecha_prueba+1,'hora','10:00','servicio_id',servicio,'entradas',fin,'items','[]'::jsonb),
      jsonb_build_object('clave',gen_random_uuid(),'fecha',fecha_prueba+2,'hora','10:00','servicio_id',servicio,'entradas',fin,'items','[]'::jsonb)));
  assert (select count(*) from jsonb_array_elements(lote) fila
    join public.vw_solicitudes_servicios_completa s on s.solicitud_id=(fila->>'solicitud_id')::uuid
    where estado_operativo='confirmado' and confirmacion_whatsapp_registrada) = 2, 'Ambas fechas del lote confirmadas';

  insert into auth.users(id,last_sign_in_at) values (profesional,now());
  insert into public.usuarios(id,nombres,apellidos,rol,verificado,disponibilidad,ciudad)
  values (profesional,'Profesional','Prueba','proveedor','verificado',true,'Bogotá D.C.');
  insert into public.profesional_servicios(usuario_id,servicio_id) values (profesional,servicio);
  select publicacion_id into strict oferta from public.solicitudes_servicio where id=movil;
  aceptacion := public.solicitud_transicion_sprint4(profesional,movil,'aceptar',gen_random_uuid(),oferta);
  assert aceptacion->>'confirmada' = 'true';
  assert exists (select 1 from public.vw_solicitudes_servicios_completa where solicitud_id=movil
     and estado_operativo='aceptadas' and estado_cliente='confirmado');
  perform public.solicitud_transicion_sprint4(profesional,movil,'cancelar_proveedor',gen_random_uuid(),oferta);
  tercero := (public.solicitud_crear_sprint4(cliente,ficha || '{"hora":"11:00"}',fin,'[]',null)->>'solicitud_id')::uuid;
  select publicacion_id into strict oferta from public.solicitudes_servicio where id=tercero;
  aceptacion := public.solicitud_transicion_sprint4(profesional,tercero,'aceptar',gen_random_uuid(),oferta);
  assert aceptacion->>'confirmada' = 'false';
  assert exists (select 1 from public.vw_solicitudes_servicios_completa where solicitud_id=tercero
     and estado_operativo='aceptadas' and estado_cliente='aceptadas' and confirmacion_origen is null);
  begin
    perform public.solicitud_confirmar_whatsapp_v1(operador,tercero);
    assert exists (select 1 from public.vw_solicitudes_servicios_completa where solicitud_id=tercero
       and estado_operativo='aceptadas' and estado_cliente='confirmado' and confirmacion_whatsapp_registrada);
    raise exception using errcode = 'P0101', message = 'Revertir sólo la confirmación para probar la cancelación sin WhatsApp.';
  exception when sqlstate 'P0101' then
    null;
  end;
  perform public.solicitud_transicion_sprint4(profesional,tercero,'cancelar_proveedor',gen_random_uuid(),oferta);
  select publicacion_id into strict republicada from public.solicitudes_servicio where id=tercero;
  assert republicada is distinct from oferta and republicada is not null, 'Reapertura con una publicación nueva';
  assert exists (select 1 from public.vw_solicitudes_servicios_completa where solicitud_id=tercero
     and profesional_id is null and estado_operativo='confirmado' and estado_cliente='confirmado'
     and confirmacion_origen='cancelacion_proveedor' and not confirmacion_whatsapp_registrada);
  update public.solicitudes_servicio set estado='canceladas' where id=tercero;
  assert (select cerrada_en is not null from hulp_ofertas.publicaciones where id=republicada);
  assert exists (select 1 from public.vw_solicitudes_servicios_completa where solicitud_id=tercero
     and estado_operativo='canceladas' and estado_cliente='canceladas');
  assert hulp_ofertas.estado_reserva('aceptadas',false,true)='aceptadas';
  assert hulp_ofertas.estado_reserva('aceptadas',true,true)='confirmado';
  assert hulp_ofertas.estado_reserva('aceptadas',false,false)='aceptadas';
end;
$test$;

set constraints all immediate;
rollback;
