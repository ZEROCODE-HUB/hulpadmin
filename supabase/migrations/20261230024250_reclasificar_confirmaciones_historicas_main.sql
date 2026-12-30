-- Corrección de datos de main, después de las 12 migraciones de diciembre.
-- Los tickets se obtuvieron de la revisión del 29 de diciembre de 2026, hora de Bogotá.
-- El #12562 conserva su modo de asignación hasta que se cambie desde Admin.
begin;
set local lock_timeout = '5s';

do $migracion$
declare
  v_tickets constant integer[] := array[
    12525, 12527, 12531, 12534, 12535, 12536, 12549, 12550,
    12553, 12557, 12558, 12560, 12561, 12562, 12563, 12564,
    12568, 12571, 12574, 12576, 12582, 12583, 12584, 12585,
    12586, 12587, 12588, 12589, 12590, 12591, 12592, 12593
  ];
  v_revisado_hasta constant timestamptz := '2026-12-29 21:23:53.559174-05';
  v_confirmacion_origen constant text := 'activacion_admin_historica';
  v_accion constant text := 'reclasificar_activo_historico';
  v_cambio_previo text := coalesce(current_setting('hulp_sprint4.cambio', true), '');
  v_regla_eventos text;
  v_reclasificada_en timestamptz;
  v_publicacion_cerrada boolean;
  v_ticket record;
  v_actualizados integer[] := '{}';
  v_omitidos integer[];
begin
  -- Reservar las solicitudes antes de volver a leer su estado y sus eventos.
  perform 1
  from public.solicitudes_servicio s
  where s.ticket = any(v_tickets)
  order by s.id
  for update;

  -- Mantener los orígenes existentes y distinguir la activación histórica de un alta.
  alter table hulp_ofertas.confirmaciones_reserva
    drop constraint confirmaciones_reserva_origen_check,
    add constraint confirmaciones_reserva_origen_check
      check (origen in ('admin', 'whatsapp', 'cancelacion_proveedor', 'activacion_admin_historica'));

  -- Conservar la regla vigente y permitir solo la transición de corrección nueva.
  select pg_get_expr(c.conbin, c.conrelid) into strict v_regla_eventos
  from pg_constraint c
  where c.conrelid = 'public.solicitud_estado_eventos'::regclass
    and c.conname = 'solicitud_estado_eventos_transicion_valida'
    and c.contype = 'c';

  if position(quote_literal(v_accion) in v_regla_eventos) = 0 then
    execute format(
      'alter table public.solicitud_estado_eventos
         drop constraint solicitud_estado_eventos_transicion_valida,
         add constraint solicitud_estado_eventos_transicion_valida check (
           (%s) or (accion = %L and estado_anterior = %L and estado_nuevo = %L)
         )',
      v_regla_eventos, v_accion, 'en camino', 'entrantes'
    );
  end if;

  v_reclasificada_en := clock_timestamp();

  for v_ticket in
    select s.id, s.ticket, s.publicacion_id,
           activacion.id as activacion_id,
           activacion.actor_id as administrador_id,
           activacion.ocurrido_en as activada_en
    from public.solicitudes_servicio s
    join lateral (
      select e.id, e.actor_id, e.ocurrido_en
      from public.solicitud_estado_eventos e
      where e.solicitud_id = s.id
        and e.accion = 'activar_admin'
        and e.estado_anterior = 'entrantes'
        and e.estado_nuevo = 'en camino'
      order by e.ocurrido_en desc, e.id desc
      limit 1
    ) activacion on true
    join public.usuarios administrador on administrador.id = activacion.actor_id
    where s.ticket = any(v_tickets)
      and s.estado = 'en camino'
      and s.profesional_id is null
      and s.fecha_aceptacion is null
      and s.tipo_asignacion in ('abierta', 'sin_asignar')
      and activacion.ocurrido_en <= v_revisado_hasta
      and not exists (
        select 1
        from public.solicitud_estado_eventos e
        where e.solicitud_id = s.id
          and (
            e.accion in ('aceptar', 'perfil_enviado', 'en_camino', 'empece',
                         'iniciar_admin', 'termine', 'finalizar_admin')
            or e.estado_nuevo in ('aceptadas', 'iniciadas', 'en proceso', 'finalizadas')
            or (
              (e.ocurrido_en, e.id) > (activacion.ocurrido_en, activacion.id)
              and e.estado_anterior is distinct from e.estado_nuevo
            )
          )
      )
    order by s.id
  loop
    insert into hulp_ofertas.confirmaciones_reserva (
      solicitud_id, confirmado_en, origen, actor_id
    ) values (
      v_ticket.id, v_ticket.activada_en, v_confirmacion_origen, v_ticket.administrador_id
    )
    on conflict (solicitud_id) do nothing;

    -- Evitar que el cron registre un nuevo vencimiento al volver a entrantes.
    -- La publicación se conserva como parte del historial, con su vencimiento original.
    update hulp_ofertas.publicaciones
    set cerrada_en = v_reclasificada_en
    where id = v_ticket.publicacion_id
      and solicitud_id = v_ticket.id
      and cerrada_en is null
      and vence_en <= v_reclasificada_en;
    v_publicacion_cerrada := found;

    -- Usar la vía de transición del backend que permite volver a entrantes.
    perform set_config('hulp_sprint4.cambio', v_ticket.id::text, true);
    update public.solicitudes_servicio
    set estado = 'entrantes'
    where id = v_ticket.id;
    perform set_config('hulp_sprint4.cambio', v_cambio_previo, true);

    insert into public.solicitud_estado_eventos (
      solicitud_id, accion, estado_anterior, estado_nuevo, ocurrido_en,
      idempotencia_id, publicacion_id, detalles
    ) values (
      v_ticket.id, v_accion, 'en camino', 'entrantes', v_reclasificada_en,
      gen_random_uuid(), v_ticket.publicacion_id,
      jsonb_build_object(
        'motivo', 'Activo histórico usado como confirmación de la reserva',
        'activacion_id', v_ticket.activacion_id,
        'activacion_en', v_ticket.activada_en,
        'activacion_actor_id', v_ticket.administrador_id,
        'publicacion_vencida_cerrada', v_publicacion_cerrada
      )
    );

    v_actualizados := array_append(v_actualizados, v_ticket.ticket);
  end loop;

  select array_agg(ticket order by ticket) into v_omitidos
  from unnest(v_tickets) as revisados(ticket)
  where ticket <> all(v_actualizados);

  raise notice 'Confirmaciones históricas reclasificadas: %. Tickets omitidos o ya corregidos: %',
    cardinality(v_actualizados), coalesce(v_omitidos, '{}'::integer[]);
end;
$migracion$;

commit;
