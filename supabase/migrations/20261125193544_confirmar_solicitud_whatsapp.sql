-- La confirmación tiene su propio registro para conservar la fecha y evitar
-- que su escritura dispare una recarga del listado de solicitudes.
create table public.solicitud_confirmaciones_whatsapp (
  solicitud_id uuid primary key references public.solicitudes_servicio(id) on delete cascade,
  confirmado_en timestamptz not null default now()
);
alter table public.solicitud_confirmaciones_whatsapp enable row level security;
revoke all on table public.solicitud_confirmaciones_whatsapp from public, anon, authenticated;
grant select, insert on table public.solicitud_confirmaciones_whatsapp to service_role;

create function public.solicitud_confirmar_whatsapp_v1(p_actor uuid, p_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.usuarios where id = p_actor and rol = 'administrador'
  ) then
    raise exception using errcode = '42501', message = 'Solo Admin puede confirmar por WhatsApp';
  end if;
  if not exists (
    select 1 from public.solicitudes_servicio
    where id = p_id and tipo = 'app' and forma_pago = 'directo'
  ) then
    raise exception using errcode = 'PT409', message = 'La solicitud no admite confirmación por WhatsApp';
  end if;

  insert into public.solicitud_confirmaciones_whatsapp(solicitud_id)
  values (p_id)
  on conflict (solicitud_id) do nothing;
end;
$$;
revoke all on function public.solicitud_confirmar_whatsapp_v1(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.solicitud_confirmar_whatsapp_v1(uuid, uuid) to service_role;

do $$
declare definicion text := rtrim(
  pg_get_viewdef('public.vw_solicitudes_servicios_completa'::regclass, true), E';\n\r '
);
begin
  -- Conserva la proyección y las reglas de visibilidad anteriores de la vista.
  execute format($vista$
    create or replace view public.vw_solicitudes_servicios_completa with (security_barrier = true) as
    select v.*,
      case when current_user = 'service_role' or (select exists (
        select 1 from public.usuarios u where u.id = (select auth.uid()) and u.rol = 'administrador'
      )) then (
        select c.solicitud_id is not null
        from public.solicitudes_servicio s
        left join public.solicitud_confirmaciones_whatsapp c on c.solicitud_id = s.id
        where s.id = v.solicitud_id and s.tipo = 'app' and s.forma_pago = 'directo'
      ) end as whatsapp_confirmado
    from (%s) v
  $vista$, definicion);
end;
$$;
