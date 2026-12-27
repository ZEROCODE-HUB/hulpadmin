create table hulp_ofertas.confirmaciones_reserva (
  solicitud_id uuid primary key references public.solicitudes_servicio(id) on delete cascade,
  confirmado_en timestamptz not null,
  origen text not null check (origen in ('admin', 'whatsapp', 'cancelacion_proveedor')),
  actor_id uuid references public.usuarios(id) on delete set null
);
alter table hulp_ofertas.confirmaciones_reserva enable row level security;
revoke all on hulp_ofertas.confirmaciones_reserva from public, anon, authenticated;
grant select, insert on hulp_ofertas.confirmaciones_reserva to service_role;

-- La confirmación conserva la primera evidencia y la fase de la solicitud.
create function hulp_ofertas.estado_reserva(p_estado text, p_confirmada boolean, p_cliente boolean)
returns text
language sql immutable
set search_path = ''
as $func$
  select case
    when p_estado = 'entrantes' and p_confirmada then 'confirmado'
    when p_estado in ('aceptadas', 'iniciadas') and p_cliente then 'confirmado'
    else p_estado
  end;
$func$;

create or replace function public.solicitud_crear_sprint4(
  p_actor uuid, p_datos jsonb, p_finanzas jsonb, p_items jsonb, p_tipo text
)
returns jsonb
language plpgsql
set search_path = ''
as $func$
declare
  tipo_previo text := coalesce(current_setting('hulp_sprint4.tipo_alta', true), '');
  es_admin boolean := exists (
    select 1 from public.usuarios where id = p_actor and rol = 'administrador'
  );
  resultado jsonb;
  id_solicitud uuid;
  instante timestamptz;
begin
  if p_tipo is not null and (p_tipo not in ('abierta', 'directa', 'sin_asignar') or not es_admin) then
    raise exception using errcode = '42501', message = 'Tipo de asignación no permitido.';
  end if;
  perform set_config('hulp_sprint4.tipo_alta', coalesce(p_tipo, ''), true);
  resultado := public.solicitud_crear_v1(p_actor, p_datos, p_finanzas, p_items);
  perform set_config('hulp_sprint4.tipo_alta', tipo_previo, true);
  if es_admin then
    id_solicitud := (resultado->>'solicitud_id')::uuid;
    instante := clock_timestamp();
    insert into hulp_ofertas.confirmaciones_reserva(solicitud_id, confirmado_en, origen, actor_id)
    values (id_solicitud, instante, 'admin', p_actor);
    insert into public.solicitud_confirmaciones_whatsapp(solicitud_id, confirmado_en)
    values (id_solicitud, instante)
    on conflict (solicitud_id) do nothing;
  end if;
  return resultado;
end;
$func$;

-- El mismo control de Admin admite las dos formas de pago de una reserva por app.
create or replace function public.solicitud_confirmar_whatsapp_v1(p_actor uuid, p_id uuid)
returns void
language plpgsql
set search_path = ''
as $func$
declare
  solicitud public.solicitudes_servicio%rowtype;
  instante timestamptz;
begin
  if not exists (select 1 from public.usuarios where id = p_actor and rol = 'administrador') then
    raise exception using errcode = '42501', message = 'Solo Admin puede confirmar por WhatsApp';
  end if;
  select * into solicitud from public.solicitudes_servicio where id = p_id for update;
  if not found or solicitud.tipo is distinct from 'app' then
    raise exception using errcode = 'PT409', message = 'La solicitud no admite confirmación por WhatsApp';
  end if;
  if exists (select 1 from public.solicitud_confirmaciones_whatsapp where solicitud_id = p_id) then
    return;
  end if;
  if solicitud.estado not in ('entrantes', 'aceptadas', 'iniciadas', 'en camino', 'en proceso') then
    raise exception using errcode = 'PT409', message = 'La solicitud ya no admite confirmación.';
  end if;
  instante := clock_timestamp();
  insert into hulp_ofertas.confirmaciones_reserva(solicitud_id, confirmado_en, origen, actor_id)
  values (p_id, instante, 'whatsapp', p_actor)
  on conflict (solicitud_id) do nothing;
  insert into public.solicitud_confirmaciones_whatsapp(solicitud_id, confirmado_en)
  values (p_id, instante);
  -- El historial del cliente escucha cambios en solicitudes_servicio.
  update public.solicitudes_servicio set estado = solicitud.estado where id = p_id;
end;
$func$;

create function hulp_ofertas.confirmar_reserva_por_cancelacion()
returns trigger
language plpgsql
set search_path = ''
as $func$
begin
  insert into hulp_ofertas.confirmaciones_reserva(solicitud_id, confirmado_en, origen, actor_id)
  values (new.solicitud_id, new.ocurrido_en, 'cancelacion_proveedor', new.actor_id)
  on conflict (solicitud_id) do nothing;
  return new;
end;
$func$;

revoke all on function hulp_ofertas.confirmar_reserva_por_cancelacion() from public, anon, authenticated;
grant execute on function hulp_ofertas.confirmar_reserva_por_cancelacion() to service_role;
create trigger confirmar_reserva_por_cancelacion
after insert on public.solicitud_estado_eventos
for each row when (new.accion = 'cancelar_proveedor' and new.estado_nuevo = 'entrantes')
execute function hulp_ofertas.confirmar_reserva_por_cancelacion();

create function hulp_ofertas.cerrar_oferta_por_cancelacion_total()
returns trigger
language plpgsql security definer
set search_path = ''
as $func$
begin
  if old.estado = 'finalizadas' then
    raise exception using errcode = 'PT409', message = 'Una solicitud finalizada no se puede cancelar.';
  end if;
  update hulp_ofertas.publicaciones
    set cerrada_en = clock_timestamp()
    where solicitud_id = new.id and cerrada_en is null;
  return new;
end;
$func$;

revoke all on function hulp_ofertas.cerrar_oferta_por_cancelacion_total() from public, anon, authenticated;
create trigger cerrar_oferta_por_cancelacion_total
after update of estado on public.solicitudes_servicio
for each row when (old.estado is distinct from new.estado and new.estado in ('cancelada', 'canceladas'))
execute function hulp_ofertas.cerrar_oferta_por_cancelacion_total();

-- El alta histórica externa acredita su origen. El contacto por WhatsApp
-- sólo se conserva donde ya estaba registrado.
insert into hulp_ofertas.confirmaciones_reserva(solicitud_id, confirmado_en, origen)
select solicitud_id, confirmado_en, 'whatsapp'
from public.solicitud_confirmaciones_whatsapp;
insert into hulp_ofertas.confirmaciones_reserva(solicitud_id, confirmado_en, origen)
select id, creado_en at time zone 'UTC', 'admin'
from public.solicitudes_servicio
where tipo = 'externo' and creado_en is not null
on conflict (solicitud_id) do nothing;
insert into hulp_ofertas.confirmaciones_reserva(solicitud_id, confirmado_en, origen, actor_id)
select distinct on (e.solicitud_id)
  e.solicitud_id, e.ocurrido_en, 'cancelacion_proveedor', u.id
from public.solicitud_estado_eventos e
join public.solicitudes_servicio s on s.id = e.solicitud_id
left join public.usuarios u on u.id = e.actor_id
where e.accion = 'cancelar_proveedor' and e.estado_nuevo = 'entrantes'
  and s.estado = 'entrantes'
order by e.solicitud_id, e.ocurrido_en desc, e.id desc
on conflict (solicitud_id) do nothing;

-- Registrar la revisión sin reescribir la fase ni los eventos históricos.
create table hulp_ofertas.desplazamientos_historicos_por_revisar (
  solicitud_id uuid primary key references public.solicitudes_servicio(id) on delete cascade,
  publicacion_id uuid
);
alter table hulp_ofertas.desplazamientos_historicos_por_revisar enable row level security;
revoke all on hulp_ofertas.desplazamientos_historicos_por_revisar from public, anon, authenticated;
insert into hulp_ofertas.desplazamientos_historicos_por_revisar(solicitud_id, publicacion_id)
select s.id, s.publicacion_id
from public.solicitudes_servicio s
where s.estado = 'en camino' and not exists (
  select 1 from public.solicitud_estado_eventos e
  where e.solicitud_id = s.id and e.accion = 'en_camino'
    and e.publicacion_id is not distinct from s.publicacion_id
);

CREATE OR REPLACE FUNCTION public.solicitud_activar_admin_v1(p_actor uuid, p_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_estado text;
  v_evento_id uuid;
  v_evento_previo text := coalesce(current_setting('hulp_sprint3.evento_id', true), '');
begin
  if not exists (
    select 1 from public.usuarios where id = p_actor and rol = 'administrador'
  ) then
    raise exception using errcode = '42501', message = 'La acción requiere un perfil de administrador.';
  end if;

  select estado into v_estado
  from public.solicitudes_servicio where id = p_id for update;
  if not found then
    raise exception using errcode = 'PT404', message = 'La solicitud no existe.';
  end if;
  if v_estado = 'en camino' then
    return false;
  end if;
  if v_estado is null or v_estado not in ('aceptadas', 'iniciadas') then
    raise exception using errcode = 'PT409', message = 'La solicitud debe estar aceptada para marcarla En camino.';
  end if;

  insert into public.solicitud_estado_eventos
    (solicitud_id, accion, estado_anterior, estado_nuevo, actor_id, ocurrido_en, idempotencia_id, detalles)
  values
    (p_id, 'activar_admin', v_estado, 'en camino', p_actor, clock_timestamp(), gen_random_uuid(), jsonb_build_object('desplazamiento', true))
  returning id into v_evento_id;

  perform set_config('hulp_sprint3.evento_id', v_evento_id::text, true);
  update public.solicitudes_servicio set estado = 'en camino' where id = p_id;
  perform set_config('hulp_sprint3.evento_id', v_evento_previo, true);
  return true;
end;
$function$;

-- Añadir columnas sin alterar los filtros de acceso ni el orden de las existentes.
do $migracion$
declare
  vista regclass := 'public.vw_solicitudes_servicios_completa'::regclass;
  definicion text := rtrim(pg_get_viewdef(vista, true), E';\n\r ');
  opciones text;
  ancla constant text := 'AS asignacion_admin';
begin
  if (select count(*) from regexp_matches(definicion, ancla, 'gi')) <> 1 then
    raise exception 'No se encontró la proyección de asignación de solicitudes';
  end if;
  select array_to_string(reloptions, ', ') into opciones from pg_class where oid = vista;
  definicion := regexp_replace(definicion, ancla, $columnas$AS asignacion_admin,
    hulp_ofertas.estado_reserva(s.estado, conf.solicitud_id is not null, false) AS estado_operativo,
    hulp_ofertas.estado_reserva(s.estado, conf.solicitud_id is not null, true) AS estado_cliente,
    conf.origen AS confirmacion_origen,
    conf.confirmado_en AS confirmacion_en,
    (w_conf.solicitud_id is not null) AS confirmacion_whatsapp_registrada,
    (s.estado = 'en camino' and revision_camino.solicitud_id is not null) AS desplazamiento_por_revisar$columnas$, 'i');
  execute format('create or replace view public.vw_solicitudes_servicios_completa %s as %s
      left join hulp_ofertas.confirmaciones_reserva conf on conf.solicitud_id = s.id
      left join public.solicitud_confirmaciones_whatsapp w_conf on w_conf.solicitud_id = s.id
      left join hulp_ofertas.desplazamientos_historicos_por_revisar revision_camino
        on revision_camino.solicitud_id = s.id
        and revision_camino.publicacion_id is not distinct from s.publicacion_id',
    coalesce('with (' || opciones || ')', ''), definicion);
end;
$migracion$;

CREATE OR REPLACE FUNCTION public.solicitud_agenda_dia_v1(p_fecha date, p_ciudad uuid DEFAULT NULL::uuid, p_proveedor uuid DEFAULT NULL::uuid, p_marcador text DEFAULT NULL::text, p_cursor_hora time without time zone DEFAULT NULL::time without time zone, p_cursor_ticket integer DEFAULT NULL::integer, p_cursor_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with base as not materialized (
    select s.*, coalesce(s.ticket, 2147483647) as orden_ticket,
      coalesce(s.hora, '23:59:59.999999'::time) as orden_hora
    from public.solicitudes_servicio s
    where s.fecha = p_fecha
      and coalesce(s.estado, '') not in ('canceladas', 'cancelada', 'reagendadas', 'reagendada')
  ),
  filtradas as (
    select b.*, coalesce(m.revision_activa, false) as revision_activa,
      coalesce(m.cambio_activo, false) as cambio_activo, coalesce(m.version, 0) as marca_version
    from base b
    left join public.solicitud_marcadores m on m.solicitud_id = b.id
    where (p_ciudad is null or b.ciudad_id = p_ciudad)
      and (p_proveedor is null or b.profesional_id = p_proveedor)
      and (p_marcador is null or case p_marcador
        when 'revision' then m.revision_activa
        when 'cambio' then m.cambio_activo
        when 'sin_marcador' then not coalesce(m.revision_activa or m.cambio_activo, false)
        else false end)
      and (p_cursor_id is null or (b.orden_hora, b.orden_ticket, b.id) >
                                   (p_cursor_hora, p_cursor_ticket, p_cursor_id))
    order by b.orden_hora, b.orden_ticket, b.id
    limit 201
  ),
  pagina as (
    select f.orden_hora, f.orden_ticket, f.id,
      jsonb_build_object(
        'solicitud_id', f.id, 'ticket', f.ticket, 'estado_solicitud', f.estado,
        'usuario_id', f.usuario_id, 'solicitud_origen', f.tipo,
        'cliente_nombre_completo', nullif(btrim(concat_ws(' ', u.nombres, u.apellidos)), ''),
        'solicitud_ciudad', c.nombre,
        'servicio_nombre', coalesce(f.servicio_nombre, sv.nombre),
        'profesional_id', f.profesional_id, 'publicacion_id', f.publicacion_id,
        'proveedor_nombre_completo', nullif(btrim(concat_ws(' ', pr.nombres, pr.apellidos)), ''),
        'proveedor_cancelacion', f.proveedor_cancelacion, 'cancelacion_proveedor_en', f.cancelacion_proveedor_en,
        'perfil_enviado_en', f.perfil_enviado_en, 'confirmacion_aplica', f.forma_pago = 'directo',
        'whatsapp_confirmado', w.confirmado_en is not null,
        'confirmacion_whatsapp_registrada', w.confirmado_en is not null,
        'confirmacion_origen', conf.origen,
        'confirmacion_en', conf.confirmado_en,
        'estado_operativo', hulp_ofertas.estado_reserva(s.estado, conf.solicitud_id is not null, false),
        'agendada_en', (f.fecha + f.hora) at time zone 'America/Bogota',
        'marcadores', jsonb_build_object('revision_activa', f.revision_activa,
          'cambio_activo', f.cambio_activo, 'version', f.marca_version),
        'pasos', hulp_ofertas.agenda_pasos(s, f.publicacion_id, f.profesional_id,
          hulp_ofertas.agenda_inicio_ciclo(s), 'infinity'::timestamptz, true)
      ) as fila
    from (select * from filtradas order by orden_hora, orden_ticket, id limit 200) f
    join public.solicitudes_servicio s on s.id = f.id
    left join public.usuarios u on u.id = f.usuario_id
    left join public.usuarios pr on pr.id = f.profesional_id
    left join public.servicios sv on sv.id = f.servicio_id
    left join public.ciudades c on c.id = f.ciudad_id
    left join public.solicitud_confirmaciones_whatsapp w on w.solicitud_id = f.id
    left join hulp_ofertas.confirmaciones_reserva conf on conf.solicitud_id = f.id
  )
  select jsonb_build_object(
    'ahora', statement_timestamp(),
    'filas', coalesce((select jsonb_agg(fila order by orden_hora, orden_ticket, id) from pagina), '[]'::jsonb),
    'siguiente', case when (select count(*) from filtradas) > 200 then
      (select jsonb_build_object('hora', orden_hora, 'ticket', orden_ticket, 'id', id)
        from pagina order by orden_hora desc, orden_ticket desc, id desc limit 1) end,
    'ciudades', case when p_cursor_id is null then coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'nombre', c.nombre) order by lower(c.nombre), c.id)
      from public.ciudades c where exists (select 1 from base b where b.ciudad_id = c.id)
    ), '[]'::jsonb) end,
    'proveedores', case when p_cursor_id is null then coalesce((
      select jsonb_agg(jsonb_build_object('id', p.id, 'nombre', p.nombre) order by lower(p.nombre), p.id)
      from (
        select u.id, coalesce(nullif(btrim(concat_ws(' ', u.nombres, u.apellidos)), ''), 'Proveedor') as nombre
        from public.usuarios u where exists (select 1 from base b where b.profesional_id = u.id)
      ) p
    ), '[]'::jsonb) end
  );
$function$;

notify pgrst, 'reload schema';
