-- Sprint 5, puntos 18 a 23. La marca de factura es independiente del pago.
create table public.cliente_datos_facturacion (
  cliente_id uuid primary key references public.usuarios(id) on delete cascade,
  requiere_fe boolean not null default false,
  tipo_persona text check (tipo_persona in ('natural', 'juridica')),
  nombre_razon_social text check (length(nombre_razon_social) <= 200),
  tipo_documento text check (tipo_documento in ('CC', 'NIT')),
  numero_documento text check (numero_documento ~ '^[0-9]{1,30}$'),
  digito_verificacion text check (digito_verificacion ~ '^[0-9]$' and tipo_documento is not distinct from 'NIT'),
  correo_fe text check (length(correo_fe) <= 254 and correo_fe ~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'),
  direccion_facturacion text check (length(direccion_facturacion) <= 500),
  ciudad_facturacion text check (length(ciudad_facturacion) <= 120),
  revision integer not null default 1,
  actualizado_en timestamptz not null default now(),
  actualizado_por uuid references public.usuarios(id) on delete set null
);
create index cliente_datos_facturacion_actualizado_por_idx
  on public.cliente_datos_facturacion(actualizado_por);

create table public.solicitud_facturacion (
  solicitud_id uuid primary key references public.solicitudes_servicio(id) on delete cascade,
  facturado_en timestamptz not null default clock_timestamp(),
  facturado_por uuid references public.usuarios(id) on delete set null,
  requiere_fe boolean,
  datos_fe jsonb
);
create index solicitud_facturacion_facturado_por_idx
  on public.solicitud_facturacion(facturado_por);

alter table public.cliente_datos_facturacion enable row level security;
alter table public.solicitud_facturacion enable row level security;
revoke all on table public.cliente_datos_facturacion, public.solicitud_facturacion
  from public, anon, authenticated, service_role;
grant select, insert, update on table public.cliente_datos_facturacion to service_role;
grant select, insert on table public.solicitud_facturacion to service_role;

create function public.cliente_guardar_facturacion_v1(
  p_actor uuid, p_cliente uuid, p_datos jsonb, p_revision integer
) returns jsonb
language plpgsql security invoker set search_path = ''
as $$
declare
  anterior public.cliente_datos_facturacion;
  nuevo public.cliente_datos_facturacion;
  campos text[] := array['requiere_fe','tipo_persona','nombre_razon_social',
    'tipo_documento','numero_documento','digito_verificacion','correo_fe',
    'direccion_facturacion','ciudad_facturacion'];
  metadatos text[] := array['cliente_id','revision','actualizado_en','actualizado_por'];
begin
  if not exists (select 1 from public.usuarios where id=p_actor and rol='administrador') then
    raise exception using errcode='42501',message='Solo Admin puede guardar datos de facturación.';
  end if;
  perform 1 from public.usuarios where id=p_cliente and rol='usuario' for update;
  if not found then
    raise exception using errcode='PT404',message='No se encontró el cliente.';
  end if;
  if jsonb_typeof(p_datos) is distinct from 'object'
     or jsonb_typeof(p_datos->'requiere_fe') is distinct from 'boolean' then
    raise exception using errcode='22023',message='Datos de facturación inválidos.';
  end if;
  if exists (select 1 from jsonb_each(p_datos) j
    where not (j.key=any(campos))
      or (j.key<>'requiere_fe' and jsonb_typeof(j.value) not in ('string','null'))) then
    raise exception using errcode='22023',message='Campos de facturación inválidos.';
  end if;
  select * into anterior from public.cliente_datos_facturacion where cliente_id=p_cliente;
  nuevo := jsonb_populate_record(null::public.cliente_datos_facturacion, (
    select jsonb_object_agg(j.key, case when jsonb_typeof(j.value)='string'
      then to_jsonb(nullif(btrim(j.value #>> '{}'),'')) else j.value end)
    from jsonb_each(p_datos) j
  ));
  if anterior.cliente_id is not null and to_jsonb(anterior)-metadatos=to_jsonb(nuevo)-metadatos then
    return to_jsonb(anterior)-array['cliente_id','actualizado_por','actualizado_en'];
  end if;
  if coalesce(anterior.revision,0) is distinct from p_revision then
    raise exception using errcode='PT409',message='El perfil cambió. Vuelve a abrir Facturación.';
  end if;
  insert into public.cliente_datos_facturacion (
    cliente_id,requiere_fe,tipo_persona,nombre_razon_social,tipo_documento,
    numero_documento,digito_verificacion,correo_fe,direccion_facturacion,
    ciudad_facturacion,revision,actualizado_en,actualizado_por
  ) values (
    p_cliente,nuevo.requiere_fe,nuevo.tipo_persona,nuevo.nombre_razon_social,nuevo.tipo_documento,
    nuevo.numero_documento,nuevo.digito_verificacion,nuevo.correo_fe,nuevo.direccion_facturacion,
    nuevo.ciudad_facturacion,p_revision+1,clock_timestamp(),p_actor
  ) on conflict (cliente_id) do update set
    requiere_fe=excluded.requiere_fe,tipo_persona=excluded.tipo_persona,
    nombre_razon_social=excluded.nombre_razon_social,tipo_documento=excluded.tipo_documento,
    numero_documento=excluded.numero_documento,digito_verificacion=excluded.digito_verificacion,
    correo_fe=excluded.correo_fe,direccion_facturacion=excluded.direccion_facturacion,
    ciudad_facturacion=excluded.ciudad_facturacion,revision=excluded.revision,
    actualizado_en=excluded.actualizado_en,actualizado_por=excluded.actualizado_por
  returning * into nuevo;
  return to_jsonb(nuevo)-array['cliente_id','actualizado_por','actualizado_en'];
end;
$$;

create function public.solicitud_facturar_v1(p_actor uuid, p_id uuid)
returns timestamptz
language plpgsql security invoker set search_path = ''
as $$
declare
  s public.solicitudes_servicio;
  fecha timestamptz;
  perfil jsonb;
begin
  if not exists (select 1 from public.usuarios where id=p_actor and rol='administrador') then
    raise exception using errcode='42501',message='Solo Admin puede marcar la factura.';
  end if;
  select * into s from public.solicitudes_servicio where id=p_id for update;
  if not found then
    raise exception using errcode='PT404',message='No se encontró la solicitud.';
  end if;
  if s.requiere_fe is true then
    select to_jsonb(p)-array['cliente_id','requiere_fe','revision','actualizado_en','actualizado_por']
      into perfil from public.cliente_datos_facturacion p where p.cliente_id=s.usuario_id;
  end if;
  insert into public.solicitud_facturacion(solicitud_id,facturado_por,requiere_fe,datos_fe)
    values(s.id,p_actor,s.requiere_fe,perfil) on conflict (solicitud_id) do nothing;
  select facturado_en into fecha from public.solicitud_facturacion where solicitud_id=p_id;
  return fecha;
end;
$$;

revoke all on function public.cliente_guardar_facturacion_v1(uuid,uuid,jsonb,integer),
  public.solicitud_facturar_v1(uuid,uuid) from public, anon, authenticated;
grant execute on function public.cliente_guardar_facturacion_v1(uuid,uuid,jsonb,integer),
  public.solicitud_facturar_v1(uuid,uuid) to service_role;

-- Anexa la fecha sobre la definición efectiva de la vista, incluida la confirmación de WhatsApp.
do $$
declare definicion text := rtrim(
  pg_get_viewdef('public.vw_solicitudes_servicios_completa'::regclass, true), E';\n\r '
);
begin
  execute format($vista$
    create or replace view public.vw_solicitudes_servicios_completa with (security_barrier = true) as
    select v.*, case when current_user = 'service_role' or (select exists (
      select 1 from public.usuarios u where u.id=(select auth.uid()) and u.rol='administrador'
    )) then f.facturado_en end as facturado_en
    from (%s) v left join public.solicitud_facturacion f on f.solicitud_id=v.solicitud_id
  $vista$, definicion);
end;
$$;

CREATE OR REPLACE FUNCTION public.solicitud_crear_v1(p_actor uuid, p_datos jsonb, p_finanzas jsonb, p_items jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare s public.solicitudes_servicio; id_nuevo uuid:=gen_random_uuid(); r jsonb; admin boolean; precio_catalogo numeric;
begin
 if not (select activado from hulp_finanzas.config where singleton) then
  raise exception 'Contrato financiero nuevo todavía no activado';
 end if;
 if jsonb_typeof(p_datos) is distinct from 'object' then raise exception 'Datos requeridos'; end if;
 if exists(select 1 from jsonb_object_keys(p_datos) k where k not in
  ('usuario_id','servicio_id','descripcion','informacion_adicional','notas_cliente','ubicacion',
   'fecha','hora','profesional_id','ciudad_id','latitud','longitud','direccion_usuario_id','forma_pago')) then
  raise exception 'Campo operativo no permitido';
 end if;
 select exists(select 1 from public.usuarios u where u.id=p_actor and u.rol='administrador') into admin;
 s:=jsonb_populate_record(null::public.solicitudes_servicio,p_datos);
 if not admin then
  if s.usuario_id is distinct from p_actor or s.profesional_id is not null
   or s.informacion_adicional is not null or s.descripcion is not null then
   raise exception 'Cliente no autorizado para esos datos' using errcode='42501';
  end if;
 end if;
 if s.fecha<(now() at time zone 'America/Bogota')::date then
  raise exception 'No se puede crear para fecha anterior';
 end if;
 if not exists(select 1 from public.usuarios u where u.id=s.usuario_id and u.rol='usuario') then
  raise exception 'Cliente inválido';
 end if;
 if not exists(select 1 from public.servicios where id=s.servicio_id and estado='activo') then
  raise exception 'Servicio activo requerido';
 end if;
 if s.forma_pago is not null then
  if admin or s.forma_pago not in ('app','directo') then
   raise exception 'Forma de pago no válida para esta reserva' using errcode='22023';
  end if;
  if s.forma_pago='app' and public.solicitud_metodo_predeterminado_v1(p_actor) is null then
   raise exception 'Configura un método de pago predeterminado activo' using errcode='PT422';
  end if;
  select precio into precio_catalogo from public.servicios where id=s.servicio_id and estado='activo';
  if precio_catalogo is null or precio_catalogo<=0
     or precio_catalogo is distinct from (p_finanzas->>'precio')::numeric then
   raise exception 'El precio del servicio cambió. Vuelve a abrir la reserva' using errcode='PT409';
  end if;
  p_finanzas:=jsonb_build_object(
   'precio_base',precio_catalogo,'precio',precio_catalogo,'aplica_wompi',s.forma_pago='app',
   'adelanto_proveedor',0,'aplica_ajuste_iva',false);
  p_items:='[]'::jsonb;
 end if;
 -- La excepción de Admin es booleana. Las reservas móviles siempre heredan el perfil.
 if admin and p_finanzas ? 'requiere_fe'
   and jsonb_typeof(p_finanzas->'requiere_fe') is distinct from 'boolean' then
  raise exception using errcode='22023', message='Requiere FE debe ser Sí o No.';
 end if;
 if not admin or not (p_finanzas ? 'requiere_fe') then
  p_finanzas:=p_finanzas || jsonb_build_object('requiere_fe',coalesce(
   (select f.requiere_fe from public.cliente_datos_facturacion f where f.cliente_id=s.usuario_id),false));
 end if;
 if not admin then
  s.descripcion:=(select descripcion from public.servicios where id=s.servicio_id);
 end if;
 insert into public.solicitudes_servicio(id,usuario_id,servicio_id,servicio_nombre,
  descripcion,informacion_adicional,notas_cliente,ubicacion,fecha,hora,precio,precio_base,
  precio_adicionales,estado,estado_pago,profesional_id,tipo,ciudad_id,latitud,longitud,
  direccion_usuario_id,finanzas_version,finanzas_revision,forma_pago)
 values(id_nuevo,s.usuario_id,s.servicio_id,(select nombre from public.servicios where id=s.servicio_id),
  s.descripcion,s.informacion_adicional,s.notas_cliente,s.ubicacion,s.fecha,s.hora,
  (p_finanzas->>'precio')::numeric,(p_finanzas->>'precio_base')::numeric,0,
  -- Preservar el comportamiento actual de asignación, no introducir otra
  -- transición operativa en esta entrega financiera.
  case when s.profesional_id is null then 'entrantes' else 'aceptadas' end,
  'pendiente',s.profesional_id,case when admin then 'externo' else 'app' end,
  s.ciudad_id,s.latitud,s.longitud,s.direccion_usuario_id,1,0,s.forma_pago);
 r:=hulp_finanzas.guardar_v1(id_nuevo,0,p_actor,p_finanzas,p_items,'Creación');
 return r || jsonb_build_object('ticket',(select ticket from public.solicitudes_servicio where id=id_nuevo));
end $function$;

CREATE OR REPLACE FUNCTION hulp_finanzas.proteger_solicitud()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare trusted boolean:=current_user in ('postgres','service_role'); activo boolean;
begin
 -- SECURITY INVOKER: lectura config solo requerida por INSERT de backend;
 -- clientes directos se rechazan al activar mediante 05.
 if tg_op='INSERT' then
  if not trusted then raise exception 'Crear mediante el backend financiero validado' using errcode='42501'; end if;
  if trusted then
   if (select activado from hulp_finanzas.config where singleton)
    and new.finanzas_version is distinct from 1 then
    raise exception 'Después de activar, crear únicamente mediante solicitud_crear_v1';
   end if;
  end if;
  if new.finanzas_version is null then return new; end if;
  if not trusted or new.finanzas_version<>1 or new.finanzas_revision<>0 then
   raise exception 'Creación versión 1 solo mediante backend validado' using errcode='42501';
  end if;
  return new;
 end if;
 if new.finanzas_version is distinct from old.finanzas_version then
  raise exception 'La versión financiera de una solicitud existente es inmutable';
 end if;
 if old.finanzas_version is null then
  -- Solo en la operación administrativa de edición se permite cambiar FE histórico.
  if trusted and current_setting('hulp_facturacion.editar_fe', true) = old.id::text then
   if (to_jsonb(new)-'requiere_fe') = (to_jsonb(old)-'requiere_fe') then return new; end if;
   raise exception 'La operación FE histórica solo puede cambiar Requiere FE';
  end if;
  if (to_jsonb(new)-array['id','usuario_id','servicio_id','servicio_nombre','descripcion',
   'informacion_adicional','ubicacion','fecha','hora','precio','estado','estado_pago',
   'profesional_id','creado_en','fecha_cancelacion','fecha_reagendamiento','fecha_pago',
   'fecha_aceptacion','solicitud_original_id','ticket','precio_base','tipo','precio_adicionales',
   'ciudad_id','latitud','longitud','direccion_usuario_id','notas_cliente'])
    is distinct from
   (to_jsonb(old)-array['id','usuario_id','servicio_id','servicio_nombre','descripcion',
   'informacion_adicional','ubicacion','fecha','hora','precio','estado','estado_pago',
   'profesional_id','creado_en','fecha_cancelacion','fecha_reagendamiento','fecha_pago',
   'fecha_aceptacion','solicitud_original_id','ticket','precio_base','tipo','precio_adicionales',
   'ciudad_id','latitud','longitud','direccion_usuario_id','notas_cliente']) then
   raise exception 'No rellenar resultados financieros nuevos en históricos';
  end if;
  return new;
 end if;
 if old.finanzas_version<>1 then raise exception 'Versión desconocida'; end if;
 if not trusted and row(new.precio,new.precio_base,new.precio_adicionales,new.estado_pago,
  new.motivo_precio_pagado,new.adelanto_proveedor,new.adelanto_motivo,
  new.aplica_wompi,new.aplica_ajuste_iva,new.requiere_fe,new.informacion_adicional,new.notas_cliente,
  new.materiales_total,new.pago_proveedor,new.saldo_transferir,new.comision_base,
  new.ajuste_iva_valor,new.comision_hulp_iva,new.comision_neta_hulp,new.iva_valor,
  new.comision_efectiva,new.wompi_valor,new.total_cliente,new.finanzas_revision,new.finanzas_calculadas_en)
  is distinct from row(old.precio,old.precio_base,old.precio_adicionales,old.estado_pago,
  old.motivo_precio_pagado,old.adelanto_proveedor,old.adelanto_motivo,
  old.aplica_wompi,old.aplica_ajuste_iva,old.requiere_fe,old.informacion_adicional,old.notas_cliente,
  old.materiales_total,old.pago_proveedor,old.saldo_transferir,old.comision_base,
  old.ajuste_iva_valor,old.comision_hulp_iva,old.comision_neta_hulp,old.iva_valor,
  old.comision_efectiva,old.wompi_valor,old.total_cliente,old.finanzas_revision,old.finanzas_calculadas_en) then
  raise exception 'Finanzas/notas privadas solo mediante backend validado' using errcode='42501';
 end if;
 return new;
end $function$;

CREATE OR REPLACE FUNCTION public.solicitud_editar_sprint4(p_actor uuid, p_id uuid, p_revision bigint, p_datos jsonb, p_finanzas jsonb, p_items jsonb, p_tipo text, p_profesional uuid, p_publicacion uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_res jsonb;
  v_previo text:=coalesce(current_setting('hulp_sprint4.cambio',true),'');
  s public.solicitudes_servicio;
  n public.solicitudes_servicio;
begin
  if p_tipo is null and not (p_revision is null and coalesce(p_finanzas ? 'requiere_fe',false)) then
    return public.solicitud_editar_v1(p_actor,p_id,p_revision,p_datos,p_finanzas,p_items);
  end if;
  if p_tipo is not null then
    perform set_config('hulp_sprint4.cambio',p_id::text,true);
  end if;
  if p_revision is null then
    if not exists(select 1 from public.usuarios where id=p_actor and rol='administrador') then
      raise exception using errcode='42501',message='Solo Admin puede editar.';
    end if;
    select * into strict s from public.solicitudes_servicio where id=p_id for update;
    if s.finanzas_version=1 then
      raise exception using errcode='22023',message='Falta la revisión financiera.';
    end if;
    if p_finanzas ? 'requiere_fe' then
      if jsonb_typeof(p_finanzas->'requiere_fe') is distinct from 'boolean' then
        raise exception using errcode='22023',message='Requiere FE debe ser Sí o No.';
      end if;
      if to_jsonb(s.requiere_fe) is distinct from nullif(p_finanzas->'requiere_fe_anterior','null'::jsonb)
         and s.requiere_fe is distinct from (p_finanzas->>'requiere_fe')::boolean then
        raise exception using errcode='PT409',message='Requiere FE cambió. Vuelve a abrir la solicitud.';
      end if;
    end if;
    n:=jsonb_populate_record(s,p_datos);
    update public.solicitudes_servicio set fecha=n.fecha,hora=n.hora,servicio_id=n.servicio_id,
      servicio_nombre=n.servicio_nombre,ciudad_id=n.ciudad_id,descripcion=n.descripcion,
      ubicacion=n.ubicacion,direccion_usuario_id=n.direccion_usuario_id,latitud=n.latitud,
      longitud=n.longitud,informacion_adicional=n.informacion_adicional,
      precio_base=case when p_tipo is null then n.precio_base else s.precio_base end,
      precio_adicionales=case when p_tipo is null then n.precio_adicionales else s.precio_adicionales end
    where id=p_id;
    if p_finanzas ? 'requiere_fe' and s.requiere_fe is distinct from (p_finanzas->>'requiere_fe')::boolean then
      perform set_config('hulp_facturacion.editar_fe',p_id::text,true);
      update public.solicitudes_servicio set requiere_fe=(p_finanzas->>'requiere_fe')::boolean where id=p_id;
      perform set_config('hulp_facturacion.editar_fe','',true);
    end if;
    v_res:='{}'::jsonb;
  else
    v_res:=public.solicitud_editar_v1(p_actor,p_id,p_revision,p_datos-'profesional_id',p_finanzas,p_items);
  end if;
  perform set_config('hulp_sprint4.cambio',v_previo,true);
  if p_tipo is null then return v_res; end if;
  return v_res || public.solicitud_asignar_sprint4(p_actor,p_id,p_tipo,p_profesional,p_publicacion);
end $function$;
