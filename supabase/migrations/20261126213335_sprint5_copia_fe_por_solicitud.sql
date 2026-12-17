-- Los datos de la solicitud se congelan por separado del registro de factura.
create table public.solicitud_datos_fe (
  solicitud_id uuid primary key references public.solicitudes_servicio(id) on delete cascade,
  datos_fe jsonb not null check (jsonb_typeof(datos_fe) = 'object' and datos_fe <> '{}'::jsonb),
  capturado_en timestamptz not null default clock_timestamp()
);
alter table public.solicitud_datos_fe enable row level security;
revoke all on table public.solicitud_datos_fe from public, anon, authenticated, service_role;
grant select, insert on table public.solicitud_datos_fe to service_role;

create function hulp_finanzas.copiar_datos_fe(p_id uuid, p_cliente uuid)
returns jsonb
language sql security invoker set search_path = ''
as $$
  insert into public.solicitud_datos_fe(solicitud_id, datos_fe)
  select p_id, datos.copia
  from public.cliente_datos_facturacion p
  cross join lateral (
    select jsonb_strip_nulls(to_jsonb(p)
      -array['cliente_id','requiere_fe','revision','actualizado_en','actualizado_por']) as copia
  ) datos
  where p.cliente_id=p_cliente and datos.copia <> '{}'::jsonb
  on conflict (solicitud_id) do nothing;

  select datos_fe from public.solicitud_datos_fe where solicitud_id=p_id;
$$;

create function hulp_finanzas.capturar_fe_al_activar()
returns trigger
language plpgsql security invoker set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and old.requiere_fe is true then
    return new;
  end if;
  perform hulp_finanzas.copiar_datos_fe(new.id, new.usuario_id);
  return new;
end;
$$;

create trigger solicitud_capturar_fe
after insert or update of requiere_fe on public.solicitudes_servicio
for each row when (new.requiere_fe is true)
execute function hulp_finanzas.capturar_fe_al_activar();

create function public.solicitud_guardar_copia_fe_v1(p_actor uuid, p_id uuid)
returns void
language plpgsql security invoker set search_path = ''
as $$
declare
  s public.solicitudes_servicio;
begin
  if not exists (select 1 from public.usuarios where id=p_actor and rol='administrador') then
    raise exception using errcode='42501',message='Solo Admin puede guardar datos de facturación.';
  end if;
  select * into s from public.solicitudes_servicio where id=p_id for update;
  if not found then
    raise exception using errcode='PT404',message='No se encontró la solicitud.';
  end if;
  if s.requiere_fe is distinct from true then
    raise exception using errcode='PT409',message='Guarda primero Requiere FE en la solicitud.';
  end if;
  if hulp_finanzas.copiar_datos_fe(s.id,s.usuario_id) is null then
    raise exception using errcode='PT409',message='Agrega los datos de facturación en el perfil del cliente.';
  end if;
end;
$$;

create or replace function public.solicitud_facturar_v1(p_actor uuid, p_id uuid)
returns timestamptz
language plpgsql security invoker set search_path = ''
as $$
declare
  s public.solicitudes_servicio;
  fecha timestamptz;
  copia jsonb;
begin
  if not exists (select 1 from public.usuarios where id=p_actor and rol='administrador') then
    raise exception using errcode='42501',message='Solo Admin puede marcar la factura.';
  end if;
  select * into s from public.solicitudes_servicio where id=p_id for update;
  if not found then
    raise exception using errcode='PT404',message='No se encontró la solicitud.';
  end if;
  select facturado_en into fecha from public.solicitud_facturacion where solicitud_id=p_id;
  if found then return fecha; end if;

  if s.requiere_fe is true then
    -- Para solicitudes anteriores sin copia, tomar los datos disponibles al emitir.
    copia := hulp_finanzas.copiar_datos_fe(s.id,s.usuario_id);
  end if;
  insert into public.solicitud_facturacion(solicitud_id,facturado_por,requiere_fe,datos_fe)
    values(s.id,p_actor,s.requiere_fe,copia)
    returning facturado_en into fecha;
  return fecha;
end;
$$;

revoke all on function hulp_finanzas.copiar_datos_fe(uuid,uuid),
  hulp_finanzas.capturar_fe_al_activar(), public.solicitud_guardar_copia_fe_v1(uuid,uuid)
  from public, anon, authenticated;
grant execute on function hulp_finanzas.copiar_datos_fe(uuid,uuid),
  hulp_finanzas.capturar_fe_al_activar(), public.solicitud_guardar_copia_fe_v1(uuid,uuid)
  to service_role;
