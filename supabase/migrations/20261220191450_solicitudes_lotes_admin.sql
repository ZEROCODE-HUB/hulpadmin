create table public.solicitud_lotes_admin (
  actor_id uuid not null,
  clave uuid not null,
  creada_en timestamptz not null default now(),
  contenido_sha256 bytea not null,
  resultado jsonb not null,
  primary key (actor_id, clave)
);

alter table public.solicitud_lotes_admin enable row level security;
revoke all on public.solicitud_lotes_admin from public, anon, authenticated;
grant select, insert on public.solicitud_lotes_admin to service_role;

create function public.solicitud_lote_admin_v1(
  p_actor uuid,
  p_clave uuid,
  p_comunes jsonb default null,
  p_tipo text default null,
  p_ocurrencias jsonb default null,
  p_descartar boolean default false
) returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  comunes public.solicitudes_servicio;
  previo public.solicitud_lotes_admin;
  huella bytea;
  fila jsonb;
  entradas jsonb;
  items jsonb;
  fecha date;
  hora time;
  servicio uuid;
  clave_fila uuid;
  fechas date[] := '{}';
  claves uuid[] := '{}';
  datos jsonb;
  alta jsonb;
  resultado jsonb := '[]';
  hoy date := (statement_timestamp() at time zone 'America/Bogota')::date;
begin
  if not exists (select 1 from public.usuarios where id = p_actor and rol = 'administrador') then
    raise exception using errcode = '42501', message = 'Sin permiso para crear solicitudes en lote.';
  end if;
  if p_clave is null then
    raise exception using errcode = 'PT422', message = 'Se requiere la clave de envío.';
  end if;

  -- Serializa tanto los envíos como la recuperación de esta misma operación.
  perform pg_advisory_xact_lock(hashtextextended(p_actor::text || ':' || p_clave::text, 0));
  select * into previo from public.solicitud_lotes_admin
    where actor_id = p_actor and clave = p_clave;
  if p_ocurrencias is null and p_comunes is null and p_tipo is null then
    if p_descartar and previo.clave is null then
      -- Deja la clave cerrada aun si el primer POST llega posteriormente.
      insert into public.solicitud_lotes_admin(actor_id, clave, contenido_sha256, resultado)
        values (p_actor, p_clave, ''::bytea, '[]');
      return '[]'::jsonb;
    end if;
    return previo.resultado;
  end if;
  huella := sha256(convert_to(jsonb_build_array(p_comunes, p_tipo, p_ocurrencias)::text, 'UTF8'));
  if previo.clave is not null then
    if previo.contenido_sha256 <> huella then
      raise exception using errcode = 'PT409', message = 'La clave ya corresponde a otro envío.';
    end if;
    return previo.resultado;
  end if;

  if jsonb_typeof(p_ocurrencias) is distinct from 'array' then
    raise exception using errcode = 'PT422', message = 'Se requiere la lista de fechas.';
  end if;
  if jsonb_array_length(p_ocurrencias) not between 2 and 20 then
    raise exception using errcode = 'PT422', message = 'Selecciona entre 2 y 20 fechas.';
  end if;
  if jsonb_typeof(p_comunes) is distinct from 'object' or p_tipo is null
      or p_tipo not in ('abierta', 'directa', 'sin_asignar') then
    raise exception using errcode = 'PT422', message = 'Revisa los datos comunes y la asignación.';
  end if;
  if exists (select 1 from jsonb_object_keys(p_comunes) k where k not in
      ('usuario_id', 'ciudad_id', 'direccion_usuario_id', 'ubicacion', 'latitud',
       'longitud', 'descripcion', 'informacion_adicional', 'profesional_id')) then
    raise exception using errcode = 'PT422', message = 'Campo común no permitido.';
  end if;

  comunes := jsonb_populate_record(null::public.solicitudes_servicio, p_comunes);
  perform 1 from public.usuarios where id = comunes.usuario_id and rol = 'usuario' for share;
  if not found then
    raise exception using errcode = 'PT422', message = 'Selecciona un cliente válido.';
  end if;
  perform 1 from public.ciudades where id = comunes.ciudad_id and activo is true for share;
  if not found then
    raise exception using errcode = 'PT422', message = 'Selecciona una ciudad activa.';
  end if;
  if nullif(btrim(comunes.ubicacion), '') is null then
    raise exception using errcode = 'PT422', message = 'Indica la dirección del servicio.';
  end if;
  if comunes.direccion_usuario_id is not null then
    perform 1 from public.direcciones_usuario
      where id = comunes.direccion_usuario_id and usuario_id = comunes.usuario_id
        and ciudad_id = comunes.ciudad_id and activo is true for share;
    if not found then
      raise exception using errcode = 'PT422', message = 'La dirección guardada debe pertenecer al cliente y a la ciudad.';
    end if;
  end if;
  if (comunes.profesional_id is not null) <> (p_tipo = 'directa') then
    raise exception using errcode = 'PT422', message = 'Revisa la proveedora de la asignación directa.';
  end if;
  if p_tipo = 'directa' then
    perform 1 from public.usuarios
      where id = comunes.profesional_id and rol = 'proveedor' and disponibilidad is true for share;
    if not found then
      raise exception using errcode = 'PT422', message = 'La proveedora seleccionada ya no está disponible.';
    end if;
  end if;

  for fila in select value from jsonb_array_elements(p_ocurrencias) loop
    begin
      if jsonb_typeof(fila) is distinct from 'object' or exists (
        select 1 from jsonb_object_keys(fila) k where k not in
          ('clave', 'fecha', 'hora', 'servicio_id', 'entradas', 'items')
      ) then
        raise exception 'Formato de solicitud no válido.';
      end if;
      if coalesce(fila->>'fecha', '') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
          or coalesce(fila->>'hora', '') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then
        raise exception 'Revisa la fecha y la hora.';
      end if;
      fecha := (fila->>'fecha')::date;
      hora := (fila->>'hora')::time;
      clave_fila := (fila->>'clave')::uuid;
      servicio := (fila->>'servicio_id')::uuid;
      if clave_fila is null or clave_fila = any(claves) then
        raise exception 'Cada solicitud requiere una clave distinta.';
      end if;
      if fecha = any(fechas) then
        raise exception 'La fecha está repetida.';
      end if;
      if fecha < hoy or (p_tipo <> 'sin_asignar'
          and hulp_ofertas.hora_servicio(fecha, hora) <= clock_timestamp()) then
        raise exception 'Selecciona un horario disponible a partir de hoy.';
      end if;
      perform 1 from public.servicios where id = servicio and estado = 'activo' for share;
      if not found then
        raise exception 'Selecciona un servicio activo.';
      end if;
      if p_tipo = 'directa' and not exists (
        select 1 from hulp_ofertas.proveedores_elegibles(
          comunes.ciudad_id, servicio, comunes.profesional_id)
      ) then
        raise exception 'La proveedora no cumple los criterios de asignación para este servicio.';
      end if;

      entradas := fila->'entradas';
      items := fila->'items';
      if jsonb_typeof(entradas) is distinct from 'object'
          or jsonb_typeof(items) is distinct from 'array' then
        raise exception 'Revisa el desglose financiero.';
      end if;
      if exists (select 1 from jsonb_object_keys(entradas) k where k not in
          ('precio_base', 'precio', 'motivo_precio_pagado', 'adelanto_proveedor',
           'adelanto_motivo', 'aplica_wompi', 'aplica_ajuste_iva', 'requiere_fe'))
          or jsonb_typeof(entradas->'precio_base') is distinct from 'number'
          or jsonb_typeof(entradas->'precio') is distinct from 'number' then
        raise exception 'Revisa los campos del desglose financiero.';
      end if;
      if (entradas->>'precio_base')::numeric <> (entradas->>'precio')::numeric
          and nullif(btrim(entradas->>'motivo_precio_pagado'), '') is null then
        raise exception 'Indica el motivo del cambio de precio.';
      end if;
      if (entradas->>'adelanto_proveedor')::numeric > 0
          and nullif(btrim(entradas->>'adelanto_motivo'), '') is null then
        raise exception 'Indica el motivo del adelanto.';
      end if;
      -- El alta vigente conserva la validación definitiva de ítems y escritura.
      perform public.solicitud_finanzas_previsualizar_v1(entradas, items);
      fechas := array_append(fechas, fecha);
      claves := array_append(claves, clave_fila);
    exception when data_exception or raise_exception then
      raise exception using errcode = 'PT422', message = sqlerrm,
        detail = jsonb_build_object('fecha', fila->>'fecha')::text;
    end;
  end loop;

  for fila in select value from jsonb_array_elements(p_ocurrencias) loop
    datos := p_comunes || jsonb_build_object(
      'fecha', fila->'fecha', 'hora', fila->'hora', 'servicio_id', fila->'servicio_id');
    begin
      alta := public.solicitud_crear_sprint4(p_actor, datos, fila->'entradas', fila->'items', p_tipo);
    exception when unique_violation then
      raise exception using errcode = '40001', message = 'Conflicto al emitir el ticket. Reintenta el envío.';
    when check_violation or foreign_key_violation or not_null_violation
      or data_exception or raise_exception or sqlstate 'PT409' or sqlstate 'PT422' then
      raise exception using errcode = 'PT422', message = sqlerrm,
        detail = jsonb_build_object('fecha', fila->>'fecha')::text;
    end;
    resultado := resultado || jsonb_build_array(jsonb_build_object(
      'clave', fila->'clave', 'fecha', fila->'fecha',
      'solicitud_id', alta->'solicitud_id', 'ticket', alta->'ticket'));
  end loop;

  insert into public.solicitud_lotes_admin(actor_id, clave, contenido_sha256, resultado)
    values (p_actor, p_clave, huella, resultado);
  return resultado;
end;
$$;

revoke all on function public.solicitud_lote_admin_v1(uuid, uuid, jsonb, text, jsonb, boolean)
  from public, anon, authenticated;
grant execute on function public.solicitud_lote_admin_v1(uuid, uuid, jsonb, text, jsonb, boolean)
  to service_role;
