alter table public.solicitud_facturacion
  add column id uuid not null default gen_random_uuid(),
  add column datos_solicitud jsonb,
  add column desmarcado_en timestamptz,
  add column desmarcado_por uuid references public.usuarios(id) on delete set null,
  add column motivo_desmarcado text,
  drop constraint solicitud_facturacion_pkey,
  add primary key (id),
  add constraint solicitud_facturacion_desmarcado_check check (
    (desmarcado_en is not null or (desmarcado_por is null and motivo_desmarcado is null))
    and (motivo_desmarcado is null or char_length(motivo_desmarcado) between 1 and 500)
  );

create unique index solicitud_facturacion_activa_idx
  on public.solicitud_facturacion (solicitud_id) where desmarcado_en is null;
create index solicitud_facturacion_historial_idx
  on public.solicitud_facturacion (solicitud_id, id);
create index solicitud_facturacion_desmarcado_por_idx
  on public.solicitud_facturacion (desmarcado_por);

grant update (desmarcado_en, desmarcado_por, motivo_desmarcado)
  on public.solicitud_facturacion to service_role;

create function public.solicitud_facturar_v2(p_actor uuid, p_id uuid, p_operacion uuid)
returns timestamptz
language plpgsql security invoker set search_path = ''
as $$
declare
  s public.solicitudes_servicio;
  fecha timestamptz;
  copia_fe jsonb;
  copia_solicitud jsonb;
begin
  if not exists (select 1 from public.usuarios where id = p_actor and rol = 'administrador') then
    raise exception using errcode = '42501', message = 'Solo Admin puede marcar la factura.';
  end if;
  select * into s from public.solicitudes_servicio where id = p_id for update;
  if not found then
    raise exception using errcode = 'PT404', message = 'No se encontró la solicitud.';
  end if;

  if p_operacion is not null then
    select facturado_en into fecha from public.solicitud_facturacion
      where id = p_operacion and solicitud_id = p_id and facturado_por = p_actor;
    if found then return fecha; end if;
  end if;
  select facturado_en into fecha from public.solicitud_facturacion
    where solicitud_id = p_id and desmarcado_en is null;
  if found then
    if p_operacion is null then return fecha; end if;
    raise exception using errcode = 'PT409', message = 'La solicitud ya está facturada.';
  end if;

  if s.requiere_fe is true then
    perform 1 from public.usuarios where id = s.usuario_id for share;
    select jsonb_strip_nulls(to_jsonb(p) - array[
      'cliente_id','requiere_fe','revision','actualizado_en','actualizado_por'])
      into copia_fe from public.cliente_datos_facturacion p where p.cliente_id = s.usuario_id;
    if copia_fe is null or copia_fe = '{}'::jsonb then
      raise exception using errcode = 'PT409',
        message = 'Agrega los datos de facturación del cliente antes de facturar.';
    end if;
  end if;

  select jsonb_build_object(
    'ticket', s.ticket,
    'servicio', coalesce(s.servicio_nombre,
      (select nombre from public.servicios where id = s.servicio_id)),
    'descripcion', s.descripcion,
    'fecha', s.fecha,
    'precio_base', s.precio_base,
    'precio', s.precio,
    'precio_adicionales', s.precio_adicionales,
    'materiales_total', s.materiales_total,
    'total_cliente', s.total_cliente,
    'items', coalesce(jsonb_agg(jsonb_build_object(
      'tipo_item', i.tipo_item, 'descripcion', i.descripcion,
      'cantidad', i.cantidad, 'precio_unitario', i.precio_unitario, 'total', i.total
    ) order by i.orden, i.id), '[]'::jsonb)
  ) into copia_solicitud
  from public.solicitud_items i where i.solicitud_id = p_id;

  insert into public.solicitud_facturacion
    (id, solicitud_id, facturado_por, requiere_fe, datos_fe, datos_solicitud)
  values
    (coalesce(p_operacion, gen_random_uuid()), s.id, p_actor, s.requiere_fe, copia_fe, copia_solicitud)
  returning facturado_en into fecha;
  return fecha;
end;
$$;

-- Conserva el contrato de versiones del panel que no envían un id de operación.
create or replace function public.solicitud_facturar_v1(p_actor uuid, p_id uuid)
returns timestamptz
language sql security invoker set search_path = ''
as $$
  select public.solicitud_facturar_v2(p_actor, p_id, null);
$$;

create function public.solicitud_desmarcar_factura_v1(
  p_actor uuid, p_id uuid, p_facturado_en timestamptz, p_motivo text
)
returns void
language plpgsql security invoker set search_path = ''
as $$
declare
  motivo text := nullif(btrim(p_motivo), '');
begin
  if not exists (select 1 from public.usuarios where id = p_actor and rol = 'administrador') then
    raise exception using errcode = '42501', message = 'Solo Admin puede desmarcar la factura.';
  end if;
  if p_facturado_en is null or char_length(motivo) > 500 then
    raise exception using errcode = '22023', message = 'Revisa los datos para desmarcar la factura.';
  end if;
  perform 1 from public.solicitudes_servicio where id = p_id for update;
  if not found then
    raise exception using errcode = 'PT404', message = 'No se encontró la solicitud.';
  end if;

  update public.solicitud_facturacion
    set desmarcado_en = clock_timestamp(), desmarcado_por = p_actor, motivo_desmarcado = motivo
    where solicitud_id = p_id and facturado_en = p_facturado_en and desmarcado_en is null;
  if not found then
    raise exception using errcode = 'PT409',
      message = 'La marca de facturación cambió. Revisa el estado e inténtalo de nuevo.';
  end if;
end;
$$;

revoke all on function public.solicitud_facturar_v2(uuid,uuid,uuid),
  public.solicitud_desmarcar_factura_v1(uuid,uuid,timestamptz,text) from public, anon, authenticated;
grant execute on function public.solicitud_facturar_v2(uuid,uuid,uuid),
  public.solicitud_desmarcar_factura_v1(uuid,uuid,timestamptz,text) to service_role;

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
  select * into factura from public.solicitud_facturacion where solicitud_id=p_id and desmarcado_en is null;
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
  if exists (select 1 from public.solicitud_facturacion where solicitud_id=p_id and desmarcado_en is null) then
    raise exception using errcode='PT409',message='La solicitud ya está facturada.';
  end if;
  if s.requiere_fe is distinct from true then
    raise exception using errcode='PT409',message='Guarda primero Requiere FE en la solicitud.';
  end if;
end;
$$;

-- Se conserva la definición vigente de la vista y se limita el join a la marca activa.
do $$
declare
  definicion text := pg_get_viewdef('public.vw_solicitudes_servicios_completa'::regclass, true);
  patron text := '\mleft join (public\.)?solicitud_facturacion f\M';
  actualizada text;
begin
  actualizada := regexp_replace(definicion, patron,
    'LEFT JOIN (SELECT * FROM public.solicitud_facturacion WHERE desmarcado_en IS NULL) f', 'i');
  if actualizada = definicion then
    raise exception 'No se encontró el join de facturación en la vista de solicitudes.';
  end if;
  execute 'create or replace view public.vw_solicitudes_servicios_completa as ' || actualizada;
end;
$$;
