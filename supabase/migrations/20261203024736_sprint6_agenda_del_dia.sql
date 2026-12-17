-- La corrección queda en la bitácora sin ejecutar una transición de estado.
do $$
declare
  regla text;
begin
  select pg_get_expr(conbin, conrelid) into strict regla
  from pg_constraint
  where conrelid = 'public.solicitud_estado_eventos'::regclass
    and conname = 'solicitud_estado_eventos_transicion_valida';

  if position('corregir_hora_agenda' in regla) = 0 then
    alter table public.solicitud_estado_eventos
      drop constraint solicitud_estado_eventos_transicion_valida;
    execute format(
      'alter table public.solicitud_estado_eventos
         add constraint solicitud_estado_eventos_transicion_valida
         check ((%s) or (accion = %L and estado_anterior = estado_nuevo))',
      regla, 'corregir_hora_agenda'
    );
  end if;
end $$;

create or replace function hulp_ofertas.agenda_inicio_ciclo(p_s public.solicitudes_servicio)
returns timestamptz
language sql stable set search_path = ''
as $$
  select greatest(
    '-infinity'::timestamptz,
    (select p.creada_en from hulp_ofertas.publicaciones p where p.id = p_s.publicacion_id),
    (select max(e.ocurrido_en)
       from public.solicitud_estado_eventos e
       where e.solicitud_id = p_s.id
         and e.accion in ('cancelar_proveedor', 'reemplazar_proveedor', 'reabrir_medianoche', 'vencer_oferta')),
    case when p_s.estado not in ('cancelada', 'canceladas') then p_s.fecha_cancelacion end
  );
$$;

create or replace function hulp_ofertas.agenda_clave_ciclo(
  p_publicacion uuid, p_proveedor uuid, p_inicio timestamptz
)
returns text
language sql immutable set search_path = ''
as $$
  select md5(concat_ws(':', coalesce(p_publicacion::text, '-'),
      coalesce(p_proveedor::text, '-'), extract(epoch from p_inicio)::text));
$$;

create or replace function hulp_ofertas.agenda_pasos(
  p_s public.solicitudes_servicio, p_publicacion uuid, p_proveedor uuid,
  p_inicio timestamptz, p_fin timestamptz, p_vigente boolean
)
returns jsonb
language sql stable set search_path = ''
as $$
  with eventos as (
    select coalesce(e.detalles->>'paso', e.accion) as paso,
      case when e.accion = 'corregir_hora_agenda'
        then (e.detalles->>'hora_nueva')::timestamptz else e.ocurrido_en end as hora,
      e.id::text as version, e.ocurrido_en as registrado_en,
      case when e.accion = 'corregir_hora_agenda' then 2 else 1 end as prioridad
    from public.solicitud_estado_eventos e
    where e.solicitud_id = p_s.id
      and (
        (e.accion = 'corregir_hora_agenda'
          and e.detalles->>'ciclo' = hulp_ofertas.agenda_clave_ciclo(p_publicacion, p_proveedor, p_inicio))
        or (e.accion in ('aceptar', 'en_camino', 'empece', 'termine')
          and e.publicacion_id is not distinct from p_publicacion
          and e.actor_id = p_proveedor
          and e.ocurrido_en >= p_inicio and e.ocurrido_en < p_fin)
      )
    union all
    select 'aceptar', p_s.fecha_aceptacion, md5(extract(epoch from p_s.fecha_aceptacion)::text),
           p_s.fecha_aceptacion, 0
    where p_vigente and p_proveedor is not null and p_s.fecha_aceptacion >= p_inicio
      and p_s.estado = any (array['aceptadas', 'iniciadas', 'en camino', 'en proceso', 'finalizadas'])
  ),
  ultimos as (
    select distinct on (paso) paso, hora, version
    from eventos order by paso, prioridad desc, registrado_en desc, version desc
  )
  select coalesce(jsonb_object_agg(paso, jsonb_build_object('hora', hora, 'version', version)), '{}'::jsonb)
  from ultimos;
$$;

create or replace function hulp_ofertas.agenda_ciclos(p_s public.solicitudes_servicio)
returns table (ciclo text, publicacion_id uuid, proveedor_id uuid,
  inicio_ciclo timestamptz, fin_ciclo timestamptz, vigente boolean)
language sql stable set search_path = ''
as $$
  with limites as (
    select e.ocurrido_en as instante
    from public.solicitud_estado_eventos e
    where e.solicitud_id = p_s.id
      and e.accion in ('cancelar_proveedor', 'reemplazar_proveedor', 'reabrir_medianoche', 'vencer_oferta')
    union
    select p_s.fecha_cancelacion where p_s.fecha_cancelacion is not null
  ),
  actual as (
    select p_s.publicacion_id as publicacion, p_s.profesional_id as proveedor,
           hulp_ofertas.agenda_inicio_ciclo(p_s) as desde,
           'infinity'::timestamptz as hasta, true as activo
  ),
  anteriores as (
    select distinct e.publicacion_id, e.actor_id,
      greatest('-infinity'::timestamptz, p.creada_en,
        (select max(l.instante) from limites l where l.instante <= e.ocurrido_en)),
      coalesce((select min(l.instante) from limites l where l.instante > e.ocurrido_en),
        'infinity'::timestamptz), false
    from public.solicitud_estado_eventos e
    left join hulp_ofertas.publicaciones p on p.id = e.publicacion_id
    cross join actual a
    where e.solicitud_id = p_s.id and e.actor_id is not null
      and e.accion in ('aceptar', 'en_camino', 'empece', 'termine')
      and (e.publicacion_id is distinct from a.publicacion or e.actor_id is distinct from a.proveedor
        or e.ocurrido_en < a.desde)
  )
  select hulp_ofertas.agenda_clave_ciclo(a.publicacion, a.proveedor, a.desde),
         a.publicacion, a.proveedor, a.desde, a.hasta, a.activo
  from (select * from actual union all select * from anteriores) a;
$$;

create or replace function public.solicitud_agenda_dia_v1(
  p_fecha date, p_ciudad uuid default null, p_proveedor uuid default null,
  p_marcador text default null, p_cursor_hora time default null,
  p_cursor_ticket integer default null, p_cursor_id uuid default null
)
returns jsonb
language sql stable set search_path = ''
as $$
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
$$;

create or replace function public.solicitud_agenda_aceptaciones_v1(p_ids uuid[])
returns jsonb
language sql stable set search_path = ''
as $$
  select coalesce(jsonb_object_agg(r.id, r.hora) filter (where r.hora is not null), '{}'::jsonb)
  from (
    select s.id, hulp_ofertas.agenda_pasos(s, s.publicacion_id, s.profesional_id,
      hulp_ofertas.agenda_inicio_ciclo(s), 'infinity'::timestamptz, true)->'aceptar'->>'hora' as hora
    from public.solicitudes_servicio s where s.id = any(p_ids)
  ) r;
$$;

create or replace function public.solicitud_agenda_ciclos_v1(p_id uuid)
returns jsonb
language sql stable set search_path = ''
as $$
  select jsonb_build_object('ciclos', coalesce(jsonb_agg(jsonb_build_object(
      'ciclo', c.ciclo, 'vigente', c.vigente,
      'inicio_ciclo', case when isfinite(c.inicio_ciclo) then c.inicio_ciclo end,
      'proveedor', nullif(btrim(concat_ws(' ', p.nombres, p.apellidos)), ''),
      'pasos', hulp_ofertas.agenda_pasos(s, c.publicacion_id, c.proveedor_id,
        c.inicio_ciclo, c.fin_ciclo, c.vigente)
    ) order by c.vigente desc, c.inicio_ciclo desc, c.ciclo), '[]'::jsonb))
  from public.solicitudes_servicio s
  cross join lateral hulp_ofertas.agenda_ciclos(s) c
  left join public.usuarios p on p.id = c.proveedor_id
  where s.id = p_id;
$$;

create or replace function public.solicitud_agenda_corregir_hora_v1(
  p_actor uuid, p_id uuid, p_ciclo text, p_paso text, p_hora timestamptz,
  p_motivo text, p_operacion uuid, p_version text default null
)
returns jsonb
language plpgsql set search_path = ''
as $$
declare
  s public.solicitudes_servicio;
  operacion public.solicitud_estado_eventos;
  ciclo record;
  pasos jsonb;
  orden text[] := array['aceptar', 'en_camino', 'empece', 'termine'];
  posicion integer := array_position(orden, p_paso);
  motivo text := btrim(p_motivo);
begin
  if not exists (select 1 from public.usuarios u where u.id = p_actor and u.rol = 'administrador') then
    raise sqlstate 'PT403' using message = 'Sin permiso';
  end if;
  if posicion is null or p_hora is null or not isfinite(p_hora)
     or p_hora > clock_timestamp() or p_operacion is null
     or motivo is null or char_length(motivo) not between 1 and 500 then
    raise sqlstate 'PT400' using message = 'Revisa el paso, la fecha, la hora y el motivo.';
  end if;

  select * into s from public.solicitudes_servicio where id = p_id for update;
  if not found then
    raise sqlstate 'PT404' using message = 'Solicitud no encontrada.';
  end if;
  select * into operacion from public.solicitud_estado_eventos
  where solicitud_id = p_id and actor_id = p_actor and idempotencia_id = p_operacion;
  if found then
    if operacion.accion = 'corregir_hora_agenda'
      and operacion.detalles->>'ciclo' = p_ciclo and operacion.detalles->>'paso' = p_paso
      and (operacion.detalles->>'hora_nueva')::timestamptz = p_hora
      and operacion.detalles->>'motivo' = motivo then
      return jsonb_build_object('guardado', true);
    end if;
    raise sqlstate 'PT409' using message = 'La operación ya fue utilizada.';
  end if;

  select * into ciclo from hulp_ofertas.agenda_ciclos(s) c where c.ciclo = p_ciclo;
  if not found then
    raise sqlstate 'PT409' using message = 'La asignación cambió. Vuelve a consultar las horas.';
  end if;
  if p_hora < ciclo.inicio_ciclo or p_hora >= ciclo.fin_ciclo
     or (ciclo.proveedor_id is null and (p_paso = 'aceptar' or s.estado = 'entrantes'))
     or (ciclo.vigente and s.estado in ('cancelada', 'canceladas') and p_hora >= s.fecha_cancelacion) then
    raise sqlstate 'PT400' using message = 'La hora debe pertenecer al ciclo de asignación elegido.';
  end if;
  pasos := hulp_ofertas.agenda_pasos(s, ciclo.publicacion_id, ciclo.proveedor_id,
    ciclo.inicio_ciclo, ciclo.fin_ciclo, ciclo.vigente);
  if pasos->p_paso->>'version' is distinct from p_version then
    raise sqlstate 'PT409' using message = 'La hora cambió. Vuelve a consultar antes de editar.';
  end if;
  if exists (
    select 1 from unnest(orden) with ordinality as paso(nombre, indice)
    where (indice < posicion and (pasos->nombre->>'hora')::timestamptz > p_hora)
       or (indice > posicion and (pasos->nombre->>'hora')::timestamptz < p_hora)
  ) then
    raise sqlstate 'PT400' using message = 'La hora no respeta el orden de los pasos registrados.';
  end if;

  insert into public.solicitud_estado_eventos
    (solicitud_id, accion, estado_anterior, estado_nuevo, actor_id, ocurrido_en,
     idempotencia_id, publicacion_id, detalles)
  values (p_id, 'corregir_hora_agenda', s.estado, s.estado, p_actor, clock_timestamp(),
    p_operacion, ciclo.publicacion_id, jsonb_build_object(
      'ciclo', p_ciclo, 'paso', p_paso, 'proveedor_id', ciclo.proveedor_id,
      'hora_anterior', pasos->p_paso->'hora', 'hora_nueva', p_hora, 'motivo', motivo));
  return jsonb_build_object('guardado', true);
end;
$$;

-- El canal privado transmite una invalidación sin información personal.
create or replace function hulp_ofertas.agenda_notificar()
returns trigger
language plpgsql set search_path = ''
as $$
begin
  perform realtime.send(jsonb_build_object('id', new.solicitud_id),
    'actualizar', 'agenda-solicitudes-admin', true);
  return new;
end;
$$;

drop trigger if exists agenda_notificar_hora on public.solicitud_estado_eventos;
create trigger agenda_notificar_hora after insert on public.solicitud_estado_eventos
for each row when (new.accion = 'corregir_hora_agenda')
execute function hulp_ofertas.agenda_notificar();

drop trigger if exists agenda_notificar_whatsapp on public.solicitud_confirmaciones_whatsapp;
create trigger agenda_notificar_whatsapp after insert on public.solicitud_confirmaciones_whatsapp
for each row execute function hulp_ofertas.agenda_notificar();

drop policy if exists agenda_broadcast_lectura_admin on realtime.messages;
create policy agenda_broadcast_lectura_admin on realtime.messages for select to authenticated
using (extension = 'broadcast' and (select realtime.topic()) = 'agenda-solicitudes-admin'
  and exists (select 1 from public.usuarios u
    where u.id = (select auth.uid()) and u.rol = 'administrador'));

revoke all on function
  hulp_ofertas.agenda_inicio_ciclo(public.solicitudes_servicio),
  hulp_ofertas.agenda_clave_ciclo(uuid, uuid, timestamptz),
  hulp_ofertas.agenda_pasos(public.solicitudes_servicio, uuid, uuid, timestamptz, timestamptz, boolean),
  hulp_ofertas.agenda_ciclos(public.solicitudes_servicio),
  hulp_ofertas.agenda_notificar(),
  public.solicitud_agenda_dia_v1(date, uuid, uuid, text, time, integer, uuid),
  public.solicitud_agenda_aceptaciones_v1(uuid[]),
  public.solicitud_agenda_ciclos_v1(uuid),
  public.solicitud_agenda_corregir_hora_v1(uuid, uuid, text, text, timestamptz, text, uuid, text)
from public, anon, authenticated;

grant execute on function
  hulp_ofertas.agenda_inicio_ciclo(public.solicitudes_servicio),
  hulp_ofertas.agenda_clave_ciclo(uuid, uuid, timestamptz),
  hulp_ofertas.agenda_pasos(public.solicitudes_servicio, uuid, uuid, timestamptz, timestamptz, boolean),
  hulp_ofertas.agenda_ciclos(public.solicitudes_servicio),
  hulp_ofertas.agenda_notificar(),
  public.solicitud_agenda_dia_v1(date, uuid, uuid, text, time, integer, uuid),
  public.solicitud_agenda_aceptaciones_v1(uuid[]),
  public.solicitud_agenda_ciclos_v1(uuid),
  public.solicitud_agenda_corregir_hora_v1(uuid, uuid, text, text, timestamptz, text, uuid, text)
to service_role;
