-- Ejecutar en Supabase Test. Las solicitudes, eventos y avisos de prueba
-- se revierten juntos. No se ejecuta el job que envía las notificaciones.
begin;

do $test$
declare
  hoy date := (clock_timestamp() at time zone 'America/Bogota')::date;
  administrador uuid;
  cliente uuid;
  proveedor uuid;
  ciudad uuid;
  ciudad_nombre text;
  servicio uuid;
  cuota numeric;
  caso record;
  solicitud public.solicitudes_servicio;
  programada uuid;
  pendiente uuid;
  tardia uuid;
  id_programada uuid;
  id_pendiente uuid;
  id_tardia uuid;
  publicaciones uuid[];
begin
  select id into strict administrador from public.usuarios where rol='administrador' limit 1;
  select id into strict cliente from public.usuarios where rol='usuario' limit 1;
  select c.id,c.nombre,s.id,s.precio into strict ciudad,ciudad_nombre,servicio,cuota
  from public.ciudades c cross join public.servicios s
  where c.nombre='Bogotá D.C.' and c.activo and s.estado='activo' and s.precio>0
  limit 1;
  proveedor:=gen_random_uuid();
  insert into auth.users(id,last_sign_in_at) values(proveedor,now());
  insert into public.usuarios(id,nombres,apellidos,rol,verificado,disponibilidad,ciudad)
    values(proveedor,'Profesional','Prueba','proveedor','verificado',true,ciudad_nombre);
  insert into public.profesional_servicios(usuario_id,servicio_id) values(proveedor,servicio);

  assert hulp_ofertas.reapertura_directa_en(date '2027-01-01', timestamptz '2026-12-31 22:59:59+00')
    = timestamptz '2026-12-31 23:00:00+00', 'Corte de las 18:00 de Bogotá al cambiar de año';
  assert hulp_ofertas.reapertura_directa_en(date '2027-01-01', timestamptz '2026-12-31 23:00:00+00')
    is null, 'Una invitación tardía no se reabre automáticamente';

  for caso in select * from (values
    ('programada', 'abierta', 5),
    ('limite', 'abierta', 3),
    ('pendiente', 'directa', 0),
    ('tardia', 'directa', 0),
    ('rechazo', 'directa', 5),
    ('cancelacion', 'directa', 6),
    ('aceptada', 'directa', 4),
    ('reprogramada', 'abierta', 1)
  ) casos(nombre, tipo, dias) loop
    perform set_config('hulp_sprint4.tipo_alta',caso.tipo,true);
    insert into public.solicitudes_servicio(
      usuario_id,ciudad_id,servicio_id,ubicacion,fecha,hora,precio,precio_base,
      profesional_id,estado,estado_pago,tipo,forma_pago,ticket,finanzas_version,finanzas_revision
    ) values (
      cliente,ciudad,servicio,'Prueba transaccional de publicación',hoy+caso.dias,
      time '23:59:59',cuota,cuota,case when caso.tipo='directa' then proveedor end,
      'entrantes','pendiente','externo','app',null,1,0
    ) returning id into solicitud.id;
    perform hulp_finanzas.guardar_v1(solicitud.id,0,administrador,
      jsonb_build_object('precio_base',cuota,'precio',cuota,'requiere_fe',false),
      '[]'::jsonb,'Prueba de publicación');
    select * into strict solicitud from public.solicitudes_servicio where id=solicitud.id;

    if caso.nombre='programada' then
      programada:=solicitud.publicacion_id;
      id_programada:=solicitud.id;
      assert (select programada_para from hulp_ofertas.publicaciones where id=programada)
        = hulp_ofertas.hora_servicio(hoy+2,time '00:00'), 'Apertura tres días calendario antes';
      assert not hulp_ofertas.esta_disponible(programada,proveedor), 'No visible antes de publicar';
      assert not exists (select 1 from hulp_ofertas.avisos where publicacion_id=programada), 'Sin aviso anticipado';
      begin
        perform public.solicitud_transicion_sprint4(proveedor,solicitud.id,'aceptar',gen_random_uuid(),programada);
        raise exception 'Una oferta programada no admite aceptación';
      exception when sqlstate 'PT409' then null;
      end;
    elsif caso.nombre='limite' then
      assert hulp_ofertas.esta_disponible(solicitud.publicacion_id,proveedor), 'Apertura inmediata a tres días';
    elsif caso.nombre='pendiente' then
      pendiente:=solicitud.publicacion_id;
      id_pendiente:=solicitud.id;
      update hulp_ofertas.publicaciones
        set creada_en=hulp_ofertas.hora_servicio(hoy-1,time '17:59')
        where id=pendiente;
      assert not hulp_ofertas.esta_disponible(pendiente,proveedor), 'La exclusiva terminó en el corte';
      begin
        perform public.solicitud_transicion_sprint4(proveedor,solicitud.id,'aceptar',gen_random_uuid(),pendiente);
        raise exception 'El servidor debe impedir una aceptación directa tardía';
      exception when sqlstate 'PT409' then null;
      end;
    elsif caso.nombre='tardia' then
      tardia:=solicitud.publicacion_id;
      id_tardia:=solicitud.id;
      assert hulp_ofertas.esta_disponible(tardia,proveedor), 'La Directa tardía conserva al destinatario';
    elsif caso.nombre='reprogramada' then
      update public.solicitudes_servicio set fecha=hoy+5 where id=solicitud.id;
      assert exists (
        select 1 from public.solicitudes_servicio s join hulp_ofertas.publicaciones p on p.id=s.publicacion_id
        where s.id=solicitud.id and p.programada_para=hulp_ofertas.hora_servicio(hoy+2,time '00:00')
      ), 'Reprogramar fuera de la ventana genera una publicación programada';
    else
      assert hulp_ofertas.esta_disponible(solicitud.publicacion_id,proveedor), 'La Directa se publica sin esperar tres días';
      if caso.nombre='rechazo' then
        perform public.solicitud_transicion_sprint4(
          proveedor,solicitud.id,'rechazar',gen_random_uuid(),solicitud.publicacion_id);
      else
        perform public.solicitud_transicion_sprint4(
          proveedor,solicitud.id,'aceptar',gen_random_uuid(),solicitud.publicacion_id);
        if caso.nombre='cancelacion' then
          perform public.solicitud_transicion_sprint4(
            proveedor,solicitud.id,'cancelar_proveedor',gen_random_uuid(),solicitud.publicacion_id);
        end if;
      end if;
      if caso.nombre='rechazo' then
        assert exists (
          select 1 from public.solicitudes_servicio s join hulp_ofertas.publicaciones p on p.id=s.publicacion_id
          where s.id=solicitud.id and p.tipo='abierta' and p.programada_para is null
            and p.excluido_id=proveedor and p.cerrada_en is null
        ), 'El rechazo abre de inmediato y excluye al destinatario';
      elsif caso.nombre='cancelacion' then
        assert exists (
          select 1 from public.solicitudes_servicio s join hulp_ofertas.publicaciones p on p.id=s.publicacion_id
          where s.id=solicitud.id and p.tipo='abierta' and p.excluido_id is null
            and p.cerrada_en is null and p.programada_para=hulp_ofertas.hora_servicio(hoy+3,time '00:00')
        ), 'La cancelación respeta la ventana de tres días';
      end if;
    end if;
  end loop;

  -- Simula el día de publicación manteniendo alineados la cita y su reloj,
  -- sin pasar por la reprogramación normal, que se prueba aparte.
  perform set_config('hulp_sprint4.cambio',id_programada::text,true);
  update public.solicitudes_servicio set fecha=hoy+3 where id=id_programada;
  perform set_config('hulp_sprint4.cambio','',true);
  update hulp_ofertas.publicaciones
    set programada_para=hulp_ofertas.hora_servicio(hoy,time '00:00'),
        vence_en=hulp_ofertas.hora_servicio(hoy+3,time '23:59:59'),
        creada_en=now()-interval '30 days'
    where id=programada;
  assert not hulp_ofertas.esta_disponible(programada,proveedor), 'La publicación espera al procesador';
  perform hulp_ofertas.procesar_vencimientos();
  assert (select publicacion_id from public.solicitudes_servicio where id=id_tardia)=tardia,
    'El cron conserva la Directa tardía';
  assert exists (
    select 1 from public.solicitudes_servicio s join hulp_ofertas.publicaciones p on p.id=s.publicacion_id
    where s.id=id_pendiente and p.id<>pendiente and p.tipo='abierta' and p.programada_para is null
      and s.estado='entrantes' and s.profesional_id is null
  ), 'El cron relanza la Directa pendiente como Abierta';
  assert exists (
    select 1 from public.solicitudes_servicio s join hulp_ofertas.publicaciones p on p.id=s.publicacion_id
    join hulp_ofertas.avisos a on a.publicacion_id=p.id
    where s.id=id_programada and p.id<>programada and a.proveedor_id=proveedor
      and hulp_ofertas.esta_disponible(p.id,proveedor) and a.estado='pendiente'
  ), 'La programada publica y genera un aviso para un proveedor elegible';

  select array_agg(publicacion_id order by id) into publicaciones from public.solicitudes_servicio
    where id in (id_programada,id_pendiente,id_tardia);
  perform hulp_ofertas.procesar_vencimientos();
  assert publicaciones = (select array_agg(publicacion_id order by id) from public.solicitudes_servicio
    where id in (id_programada,id_pendiente,id_tardia)), 'El reintento no repite publicaciones';
  assert (select count(*) from public.solicitud_estado_eventos
    where solicitud_id=id_pendiente and accion='reabrir_corte_directa')=1, 'Una reapertura en Historial';
end;
$test$;

set constraints all immediate;
select 'Ventana de tres días y corte de las 18:00 verificados' as resultado;
rollback;
