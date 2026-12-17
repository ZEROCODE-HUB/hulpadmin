-- Las solicitudes pendientes consultan el perfil actual. Las copias anteriores
-- se conservan para no alterar datos históricos existentes.
drop trigger if exists solicitud_capturar_fe on public.solicitudes_servicio;

create or replace function public.solicitud_leer_datos_fe_v1(p_actor uuid, p_id uuid)
returns jsonb
language plpgsql stable security invoker set search_path = ''
as $$
declare
  s public.solicitudes_servicio;
  factura public.solicitud_facturacion;
  perfil jsonb;
begin
  if not exists (select 1 from public.usuarios where id=p_actor and rol='administrador') then
    raise exception using errcode='42501',message='Solo Admin puede consultar estos datos.';
  end if;
  select * into s from public.solicitudes_servicio where id=p_id;
  if not found then
    raise exception using errcode='PT404',message='No se encontró la solicitud.';
  end if;
  select * into factura from public.solicitud_facturacion where solicitud_id=p_id;
  if found then
    if factura.requiere_fe is true and factura.datos_fe is not null
       and factura.datos_fe <> '{}'::jsonb then
      return factura.datos_fe || jsonb_build_object('facturada',true,'copia_facturada',true);
    end if;
    return jsonb_build_object('facturada',true,'factura_sin_copia',
      case when factura.requiere_fe is true then 'sin_datos' else 'consumidor_final' end);
  end if;
  select jsonb_strip_nulls(to_jsonb(p)-array[
    'cliente_id','requiere_fe','revision','actualizado_en','actualizado_por'])
    into perfil from public.cliente_datos_facturacion p where p.cliente_id=s.usuario_id;
  return coalesce(perfil,'{}'::jsonb) ||
    jsonb_build_object('facturada',false,'perfil_actual',true,'requiere_fe',s.requiere_fe);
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
    -- El guardado del perfil bloquea esta misma fila de usuarios.
    perform 1 from public.usuarios where id=s.usuario_id for share;
    select jsonb_strip_nulls(to_jsonb(p)-array[
      'cliente_id','requiere_fe','revision','actualizado_en','actualizado_por'])
      into copia from public.cliente_datos_facturacion p where p.cliente_id=s.usuario_id;
    if copia is null or copia = '{}'::jsonb then
      raise exception using errcode='PT409',
        message='Agrega los datos de facturación del cliente antes de facturar.';
    end if;
  end if;
  insert into public.solicitud_facturacion(solicitud_id,facturado_por,requiere_fe,datos_fe)
    values(s.id,p_actor,s.requiere_fe,copia)
    returning facturado_en into fecha;
  return fecha;
end;
$$;

-- Compatibilidad con versiones anteriores del panel que solicitan guardar una
-- copia antes de facturar. La copia definitiva se genera al registrar la factura.
create or replace function public.solicitud_guardar_copia_fe_v1(p_actor uuid, p_id uuid)
returns void
language plpgsql security invoker set search_path = ''
as $$
declare
  s public.solicitudes_servicio;
begin
  if not exists (select 1 from public.usuarios where id=p_actor and rol='administrador') then
    raise exception using errcode='42501',message='Solo Admin puede consultar estos datos.';
  end if;
  select * into s from public.solicitudes_servicio where id=p_id;
  if not found then
    raise exception using errcode='PT404',message='No se encontró la solicitud.';
  end if;
  if exists (select 1 from public.solicitud_facturacion where solicitud_id=p_id) then
    raise exception using errcode='PT409',message='La solicitud ya está facturada.';
  end if;
  if s.requiere_fe is distinct from true then
    raise exception using errcode='PT409',message='Guarda primero Requiere FE en la solicitud.';
  end if;
end;
$$;

revoke all on function public.solicitud_leer_datos_fe_v1(uuid,uuid),
  public.solicitud_facturar_v1(uuid,uuid), public.solicitud_guardar_copia_fe_v1(uuid,uuid)
  from public, anon, authenticated;
grant execute on function public.solicitud_leer_datos_fe_v1(uuid,uuid),
  public.solicitud_facturar_v1(uuid,uuid), public.solicitud_guardar_copia_fe_v1(uuid,uuid)
  to service_role;
