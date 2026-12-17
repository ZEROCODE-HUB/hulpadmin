begin;

create table public.solicitud_marcadores (
  solicitud_id uuid primary key references public.solicitudes_servicio(id) on delete cascade,
  revision_activa boolean not null default false,
  cambio_activo boolean not null default false,
  revision_dia_evaluado date,
  proveedor_anterior_id uuid,
  tipo_reemplazo_pendiente text check (tipo_reemplazo_pendiente in ('cancelacion', 'reemplazo')),
  publicacion_reemplazo_id uuid,
  version integer not null default 0 check (version >= 0),
  actualizado_en timestamptz not null default clock_timestamp(),
  check ((tipo_reemplazo_pendiente is null and proveedor_anterior_id is null and publicacion_reemplazo_id is null)
    or (tipo_reemplazo_pendiente is not null and proveedor_anterior_id is not null))
);

create table public.solicitud_marcador_eventos (
  id uuid primary key default gen_random_uuid(),
  solicitud_id uuid not null references public.solicitudes_servicio(id) on delete cascade,
  marcador text not null check (marcador in ('revision', 'cambio')),
  activo_anterior boolean not null,
  activo_nuevo boolean not null,
  origen text not null check (origen in ('manual','cancelacion','alta','dia_servicio','aceptacion','perfil_enviado')),
  motivo text check (char_length(motivo) <= 500),
  actor_id uuid references public.usuarios(id) on delete set null,
  publicacion_id uuid,
  evento_origen_id uuid,
  idempotencia_id uuid,
  ocurrido_en timestamptz not null default clock_timestamp(),
  check (activo_anterior <> activo_nuevo),
  check (marcador <> 'revision' or nullif(btrim(motivo), '') is not null),
  unique (solicitud_id, idempotencia_id),
  unique (evento_origen_id, marcador)
);

create index solicitud_marcador_eventos_por_solicitud_idx
  on public.solicitud_marcador_eventos(solicitud_id, id);
create index solicitudes_pendientes_fecha_marcadores_idx
  on public.solicitudes_servicio(fecha, id) where estado = 'entrantes';

alter table public.solicitud_marcadores enable row level security;
alter table public.solicitud_marcador_eventos enable row level security;
revoke all on public.solicitud_marcadores, public.solicitud_marcador_eventos from public, anon, authenticated;
grant select on public.solicitud_marcadores, public.solicitud_marcador_eventos to authenticated;
grant select, insert, update, delete on public.solicitud_marcadores, public.solicitud_marcador_eventos to service_role;

create policy marcadores_lectura_admin on public.solicitud_marcadores for select to authenticated
  using (exists (select 1 from public.usuarios u where u.id = (select auth.uid()) and u.rol = 'administrador'));
create policy marcador_eventos_lectura_admin on public.solicitud_marcador_eventos for select to authenticated
  using (exists (select 1 from public.usuarios u where u.id = (select auth.uid()) and u.rol = 'administrador'));

alter publication supabase_realtime add table public.solicitud_marcadores;

-- Todos los llamadores bloquean primero la solicitud, no las tablas de marcadores.
create function hulp_ofertas.guardar_marcador_sprint6(
  p_id uuid, p_marcador text, p_activo boolean, p_origen text, p_motivo text,
  p_actor uuid, p_publicacion uuid, p_evento uuid default null,
  p_idempotencia uuid default null
) returns void language plpgsql set search_path = '' as $$
declare
  m public.solicitud_marcadores%rowtype;
  anterior boolean;
  instante timestamptz := clock_timestamp();
begin
  select * into m from public.solicitud_marcadores where solicitud_id = p_id;
  anterior := coalesce(case when p_marcador = 'revision' then m.revision_activa else m.cambio_activo end, false);
  if anterior = p_activo then return; end if;

  insert into public.solicitud_marcador_eventos (
    solicitud_id, marcador, activo_anterior, activo_nuevo, origen, motivo,
    actor_id, publicacion_id, evento_origen_id, idempotencia_id, ocurrido_en
  ) values (
    p_id, p_marcador, anterior, p_activo, p_origen, p_motivo,
    p_actor, p_publicacion, p_evento, p_idempotencia, instante
  ) on conflict do nothing;
  if not found then return; end if;

  insert into public.solicitud_marcadores (solicitud_id, revision_activa, cambio_activo, version, actualizado_en)
    values (p_id, p_marcador = 'revision' and p_activo, p_marcador = 'cambio' and p_activo, 1, instante)
  on conflict (solicitud_id) do update set
    revision_activa = case when p_marcador = 'revision' then p_activo else solicitud_marcadores.revision_activa end,
    cambio_activo = case when p_marcador = 'cambio' then p_activo else solicitud_marcadores.cambio_activo end,
    version = solicitud_marcadores.version + 1,
    actualizado_en = instante;
end;
$$;

create function public.solicitud_guardar_marcador_admin_v1(
  p_actor uuid, p_id uuid, p_marcador text, p_activo boolean, p_motivo text,
  p_version integer, p_idempotencia uuid
) returns jsonb language plpgsql set search_path = '' as $$
declare
  s public.solicitudes_servicio%rowtype;
  m public.solicitud_marcadores%rowtype;
  e public.solicitud_marcador_eventos%rowtype;
  motivo text := nullif(regexp_replace(p_motivo, '^[[:space:]]+|[[:space:]]+$', '', 'g'), '');
begin
  if not exists (select 1 from public.usuarios u where u.id = p_actor and u.rol = 'administrador') then
    raise exception using errcode = '42501', message = 'Solo un administrador puede cambiar marcadores.';
  end if;
  if p_marcador is null or p_marcador not in ('revision', 'cambio') or p_activo is null
    or p_version is null or p_version < 0 or p_idempotencia is null then
    raise exception using errcode = '22023', message = 'Datos de marcador inválidos.';
  end if;
  if char_length(motivo) > 500 or (p_marcador = 'revision' and motivo is null) then
    raise exception using errcode = '22023', message = 'Escribe un motivo de hasta 500 caracteres para Revisión.';
  end if;
  select * into s from public.solicitudes_servicio where id = p_id for update;
  if not found then raise exception using errcode = 'PT404', message = 'No se encontró la solicitud.'; end if;
  select * into e from public.solicitud_marcador_eventos
    where solicitud_id = p_id and idempotencia_id = p_idempotencia;
  if found then
    if (e.actor_id, e.marcador, e.activo_nuevo, e.motivo) is distinct from (p_actor, p_marcador, p_activo, motivo) then
      raise exception using errcode = 'PT409', message = 'La operación ya se usó para otro cambio.';
    end if;
  else
    select * into m from public.solicitud_marcadores where solicitud_id = p_id;
    if coalesce(m.version, 0) <> p_version then
      raise exception using errcode = 'PT409', message = 'Los marcadores cambiaron. Revisa la fila antes de volver a guardar.';
    end if;
    perform hulp_ofertas.guardar_marcador_sprint6(
      p_id, p_marcador, p_activo, 'manual', motivo, p_actor, s.publicacion_id, null, p_idempotencia);
  end if;
  select * into m from public.solicitud_marcadores where solicitud_id = p_id;
  return jsonb_build_object(
    'solicitud_id', p_id, 'revision_activa', coalesce(m.revision_activa, false),
    'cambio_activo', coalesce(m.cambio_activo, false), 'version', coalesce(m.version, 0));
end;
$$;

create function hulp_ofertas.marcar_dia_servicio_sprint6(
  p_s public.solicitudes_servicio, p_hoy date, p_origen text
) returns void language plpgsql set search_path = '' as $$
begin
  if p_s.estado is distinct from 'entrantes' or p_s.fecha is distinct from p_hoy
    or p_s.fecha_aceptacion is not null then return; end if;
  insert into public.solicitud_marcadores (solicitud_id, revision_dia_evaluado)
    values (p_s.id, p_hoy)
  on conflict (solicitud_id) do update set revision_dia_evaluado = excluded.revision_dia_evaluado
    where solicitud_marcadores.revision_dia_evaluado is distinct from excluded.revision_dia_evaluado;
  if found then
    perform hulp_ofertas.guardar_marcador_sprint6(
      p_s.id, 'revision', true, p_origen, 'Servicio del día sin aceptación', null, p_s.publicacion_id);
  end if;
end;
$$;

create function hulp_ofertas.marcadores_solicitud_sprint6()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    perform hulp_ofertas.marcar_dia_servicio_sprint6(
      new, (clock_timestamp() at time zone 'America/Bogota')::date, 'alta');
  elsif new.publicacion_id is distinct from old.publicacion_id then
    update public.solicitud_marcadores set publicacion_reemplazo_id = new.publicacion_id
      where solicitud_id = new.id and tipo_reemplazo_pendiente is not null;
  end if;
  return new;
end;
$$;

-- Los eventos nacen en las operaciones existentes, dentro de su misma transacción.
create function hulp_ofertas.marcadores_evento_sprint6()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  s public.solicitudes_servicio%rowtype;
  m public.solicitud_marcadores%rowtype;
  proveedor_anterior uuid;
begin
  select * into s from public.solicitudes_servicio where id = new.solicitud_id for update;
  if new.accion in ('cancelar_proveedor', 'reemplazar_proveedor') then
    proveedor_anterior := case when new.accion = 'cancelar_proveedor' then new.actor_id
      else nullif(new.detalles->>'proveedor_anterior', '')::uuid end;
    if proveedor_anterior is null then return new; end if;
    insert into public.solicitud_marcadores (
      solicitud_id, proveedor_anterior_id, tipo_reemplazo_pendiente, publicacion_reemplazo_id)
    values (
      s.id, proveedor_anterior,
      case when new.accion = 'cancelar_proveedor' then 'cancelacion' else 'reemplazo' end,
      s.publicacion_id)
    on conflict (solicitud_id) do update set
      proveedor_anterior_id = excluded.proveedor_anterior_id,
      tipo_reemplazo_pendiente = excluded.tipo_reemplazo_pendiente,
      publicacion_reemplazo_id = excluded.publicacion_reemplazo_id;
    if new.accion = 'cancelar_proveedor' then
      perform hulp_ofertas.guardar_marcador_sprint6(
        s.id, 'revision', true, 'cancelacion', 'Canceló el proveedor', new.actor_id, new.publicacion_id, new.id);
    end if;
  elsif new.accion = 'aceptar' and s.publicacion_id is not distinct from new.publicacion_id then
    perform hulp_ofertas.guardar_marcador_sprint6(
      s.id, 'revision', false, 'aceptacion', 'Aceptación del proveedor', new.actor_id, new.publicacion_id, new.id);
    select * into m from public.solicitud_marcadores where solicitud_id = s.id;
    if m.tipo_reemplazo_pendiente is not null and m.publicacion_reemplazo_id = new.publicacion_id then
      if m.proveedor_anterior_id is distinct from new.actor_id then
        perform hulp_ofertas.guardar_marcador_sprint6(
          s.id, 'cambio', true, 'aceptacion', null, new.actor_id, new.publicacion_id, new.id);
      end if;
      update public.solicitud_marcadores set proveedor_anterior_id = null,
        tipo_reemplazo_pendiente = null, publicacion_reemplazo_id = null where solicitud_id = s.id;
    end if;
  elsif new.accion = 'perfil_enviado' and s.publicacion_id is not distinct from new.publicacion_id then
    perform hulp_ofertas.guardar_marcador_sprint6(
      s.id, 'cambio', false, 'perfil_enviado', null, new.actor_id, new.publicacion_id, new.id);
  end if;
  return new;
end;
$$;

create trigger zz_sprint6_marcadores_solicitud
  after insert or update of publicacion_id on public.solicitudes_servicio
  for each row execute function hulp_ofertas.marcadores_solicitud_sprint6();
create trigger sprint6_marcadores_evento after insert on public.solicitud_estado_eventos
  for each row when (new.accion in ('cancelar_proveedor','reemplazar_proveedor','aceptar','perfil_enviado'))
  execute function hulp_ofertas.marcadores_evento_sprint6();

create function hulp_ofertas.procesar_marcadores_sprint6()
returns void language plpgsql set search_path = '' as $$
declare
  hoy date := (clock_timestamp() at time zone 'America/Bogota')::date;
  s public.solicitudes_servicio%rowtype;
begin
  for s in
    select ss.* from public.solicitudes_servicio ss
    left join public.solicitud_marcadores m on m.solicitud_id = ss.id
    where ss.estado = 'entrantes' and ss.fecha = hoy and ss.fecha_aceptacion is null
      and m.revision_dia_evaluado is distinct from hoy
    order by ss.id for update of ss skip locked
  loop
    perform hulp_ofertas.marcar_dia_servicio_sprint6(s, hoy, 'dia_servicio');
  end loop;
end;
$$;

revoke execute on function public.solicitud_guardar_marcador_admin_v1(uuid,uuid,text,boolean,text,integer,uuid)
  from public, anon, authenticated;
grant execute on function public.solicitud_guardar_marcador_admin_v1(uuid,uuid,text,boolean,text,integer,uuid)
  to service_role;
revoke execute on function hulp_ofertas.guardar_marcador_sprint6(uuid,text,boolean,text,text,uuid,uuid,uuid,uuid),
  hulp_ofertas.marcar_dia_servicio_sprint6(public.solicitudes_servicio,date,text),
  hulp_ofertas.marcadores_solicitud_sprint6(), hulp_ofertas.marcadores_evento_sprint6(),
  hulp_ofertas.procesar_marcadores_sprint6() from public, anon, authenticated;
grant execute on function hulp_ofertas.guardar_marcador_sprint6(uuid,text,boolean,text,text,uuid,uuid,uuid,uuid)
  to service_role;

-- Recupera el contexto pendiente solo si la bitácora identifica al proveedor anterior.
insert into public.solicitud_marcadores (
  solicitud_id, proveedor_anterior_id, tipo_reemplazo_pendiente, publicacion_reemplazo_id)
select s.id, previo.proveedor,
  case when e.accion = 'cancelar_proveedor' then 'cancelacion' else 'reemplazo' end,
  s.publicacion_id
from public.solicitudes_servicio s
cross join lateral (
  select ev.accion, ev.detalles, ev.actor_id from public.solicitud_estado_eventos ev
  where ev.solicitud_id = s.id and ev.accion in ('aceptar','cancelar_proveedor','reemplazar_proveedor')
  order by ev.ocurrido_en desc, ev.id desc limit 1
) e
cross join lateral (
  select case when e.accion = 'cancelar_proveedor' then e.actor_id
    when e.accion = 'reemplazar_proveedor' then nullif(e.detalles->>'proveedor_anterior','')::uuid end as proveedor
) previo
where s.estado = 'entrantes' and s.perfil_pendiente and previo.proveedor is not null;

do $$
declare s public.solicitudes_servicio%rowtype;
begin
  for s in select ss.* from public.solicitudes_servicio ss
    join public.solicitud_marcadores m on m.solicitud_id = ss.id
    where m.tipo_reemplazo_pendiente = 'cancelacion' order by ss.id for update of ss
  loop
    perform hulp_ofertas.guardar_marcador_sprint6(
      s.id, 'revision', true, 'cancelacion', 'Canceló el proveedor', null, s.publicacion_id);
  end loop;
end;
$$;

select hulp_ofertas.procesar_marcadores_sprint6();
select cron.alter_job(jobid, command :=
  'select hulp_ofertas.procesar_vencimientos(); select hulp_ofertas.procesar_marcadores_sprint6();')
from cron.job where jobname = 'hulp_sprint4_vencimientos';

commit;
