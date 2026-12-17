begin;
set local hulp.target_ref = 'ptafsiwlhxomgqmdmidf';
do $$ begin
  if current_setting('hulp.target_ref', true) is distinct from 'ptafsiwlhxomgqmdmidf' then
    raise exception 'Solo Hulp/test';
  end if;
end $$;

create table public.solicitud_pagos_qr_anulaciones (
  id uuid primary key default gen_random_uuid(),
  solicitud_id uuid not null references public.solicitudes_servicio(id) on delete restrict,
  transaccion_id uuid not null,
  actor_id uuid references public.usuarios(id) on delete set null,
  motivo text not null check (length(btrim(motivo)) between 3 and 500),
  transaccion_original jsonb not null check (jsonb_typeof(transaccion_original) = 'object'),
  estado_solicitud_previo text,
  estado_pago_previo text not null,
  estado_pago_resultado text,
  revision_financiera_previa bigint,
  revision_financiera_resultado bigint,
  finanzas_restauradas boolean not null default false,
  creado_en timestamptz not null default now()
);

alter table public.solicitud_pagos_qr_anulaciones enable row level security;
revoke all on public.solicitud_pagos_qr_anulaciones from public, anon, authenticated, service_role;
grant select, insert on public.solicitud_pagos_qr_anulaciones to service_role;

comment on table public.solicitud_pagos_qr_anulaciones is
  'Auditoría inmutable de correcciones administrativas de pagos QR ingresados por error.';

-- Expone el origen QR en la vista para habilitar la corrección solo en esas filas.
do $vista$
declare
  vista regclass := 'public.vw_solicitudes_servicios_completa'::regclass;
  definicion text := rtrim(pg_get_viewdef(vista, true), E';\n\r ');
  opciones text;
  patron text := $patron$([a-z_0-9]+)\.forma_pago AS solicitud_forma_pago$patron$;
begin
  if (select count(*) from regexp_matches(definicion, patron, 'gi')) <> 1 then
    raise exception 'No se encontró una única forma de pago en la vista de solicitudes';
  end if;

  select array_to_string(c.reloptions, ', ') into opciones
  from pg_class c where c.oid = vista;

  definicion := regexp_replace(definicion, patron,
    $reemplazo$\&, EXISTS (
      SELECT 1 FROM public.transacciones t
      WHERE t.solicitud_id = \1.id
        AND upper(t.proveedor_pago) = 'QR'
        AND upper(t.metodo_pago) = 'QR'
    ) AS pago_qr_registrado$reemplazo$, 'i');

  execute format('create or replace view public.vw_solicitudes_servicios_completa %s as %s',
    coalesce('with (' || opciones || ')', ''), definicion);
end;
$vista$;

-- Centraliza también el alta QR legacy en el backend para hacerla atómica con su corrección.
create or replace function public.solicitud_pago_qr_v1(p_actor uuid, p_id uuid)
returns jsonb language plpgsql set search_path = '' as $$
declare
  s public.solicitudes_servicio;
  t public.transacciones;
  entradas jsonb;
  items jsonb;
  importe jsonb;
  monto numeric;
  transaccion_existente boolean;
begin
  if not exists (
    select 1 from public.usuarios where id = p_actor and rol = 'administrador'
  ) then
    raise exception 'Solo Admin confirma pago directo' using errcode = '42501';
  end if;

  select * into s from public.solicitudes_servicio where id = p_id for update;
  if not found then raise exception 'Solicitud inexistente'; end if;

  if s.estado_pago = 'pagado' then
    return jsonb_build_object('existente', true, 'estado_pago', 'pagado');
  end if;
  if coalesce(nullif(lower(btrim(s.estado_pago)), ''), 'pendiente') <> 'pendiente' then
    raise exception 'El estado del pago cambió. Recarga la solicitud.' using errcode = '40001';
  end if;

  if s.finanzas_version is distinct from 1 then
    monto := coalesce(s.precio_base, s.precio, 0) + coalesce(s.precio_adicionales, 0);
    if monto <= 0 then raise exception 'El importe de la solicitud no es válido'; end if;

    select * into t from public.transacciones where id = s.id;
    transaccion_existente := found;
    if transaccion_existente and (
      t.solicitud_id is distinct from s.id
      or t.proveedor_pago is distinct from 'QR'
      or t.metodo_pago is distinct from 'QR'
    ) then
      raise exception 'La solicitud ya tiene una transacción con otra forma de pago';
    end if;

    insert into public.transacciones(
      id, solicitud_id, usuario_id, numero_transaccion, monto, moneda,
      proveedor_pago, metodo_pago, fecha_pago, fecha_registro
    ) values (
      s.id, s.id, s.usuario_id, null, monto, 'COP', 'QR', 'QR', now(), now()
    ) on conflict (id) do nothing;

    update public.solicitudes_servicio
    set estado_pago = 'pagado', fecha_pago = now()
    where id = s.id;
    return jsonb_build_object('transaccion_id', s.id, 'existente', transaccion_existente,
      'estado_pago', 'pagado');
  end if;

  if exists (
    select 1 from public.intentos_cobro
    where solicitud_id = p_id and resultado = 'pendiente'
      and detalle ? 'finanzas_revision'
  ) then
    raise exception 'Consultar el cobro pendiente antes de confirmar otro pago';
  end if;

  if s.aplica_wompi then
    select coalesce(jsonb_agg(jsonb_build_object(
      'tipo_item', tipo_item, 'descripcion', descripcion, 'cantidad', cantidad,
      'precio_unitario', precio_unitario, 'recibo_item_id', recibo_item_id
    ) order by orden, id), '[]'::jsonb)
    into items from public.solicitud_items where solicitud_id = p_id;

    entradas := jsonb_build_object(
      'precio_base', s.precio_base,
      'precio', s.precio,
      'motivo_precio_pagado', s.motivo_precio_pagado,
      'adelanto_proveedor', s.adelanto_proveedor,
      'adelanto_concepto', s.adelanto_concepto,
      'adelanto_motivo', s.adelanto_motivo,
      'aplica_wompi', false,
      'aplica_ajuste_iva', s.aplica_ajuste_iva,
      'requiere_fe', s.requiere_fe
    );
    perform hulp_finanzas.guardar_v1(
      p_id, s.finanzas_revision, p_actor, entradas, items, 'Pago directo sin recargo'
    );
    select * into s from public.solicitudes_servicio where id = p_id;
  end if;

  importe := public.solicitud_importe_cobro(p_actor, p_id, s.finanzas_revision);
  return public.solicitud_pago_confirmar_v1(
    p_actor, p_id, s.finanzas_revision, p_id, null,
    (importe->>'monto')::numeric, 'QR', 'QR'
  );
end;
$$;

create function public.solicitud_pago_qr_anular_v1(
  p_actor uuid, p_id uuid, p_motivo text
) returns jsonb language plpgsql set search_path = '' as $$
declare
  s public.solicitudes_servicio;
  t public.transacciones;
  auditoria_id uuid;
  transaccion_original jsonb;
  estado_solicitud_previo text;
  estado_pago_previo text;
  revision_financiera_previa bigint;
  motivo text := nullif(btrim(p_motivo), '');
  cantidad_qr integer;
  hay_otros_pagos boolean;
  restaurar_wompi boolean := false;
  ultimo_evento_qr text;
  entradas jsonb;
  items jsonb;
  revision_resultado bigint;
  total_cliente numeric;
  total_pagado numeric;
  fecha_pago_resultado timestamptz;
  v_estado_pago_resultado text;
begin
  if not exists (
    select 1 from public.usuarios where id = p_actor and rol = 'administrador'
  ) then
    raise exception 'Solo Admin puede corregir un pago' using errcode = '42501';
  end if;
  if motivo is null or length(motivo) < 3 or length(motivo) > 500 then
    raise exception 'Indica un motivo de 3 a 500 caracteres' using errcode = '22023';
  end if;

  select * into s from public.solicitudes_servicio where id = p_id for update;
  if not found then raise exception 'Solicitud inexistente'; end if;
  if lower(btrim(coalesce(s.estado, ''))) in ('finalizadas', 'finalizado') then
    raise exception 'El servicio ya está finalizado; no se puede corregir este pago'
      using errcode = 'PT409';
  end if;
  if s.estado_pago is distinct from 'pagado' then
    raise exception 'La solicitud ya no aparece como pagada' using errcode = 'PT409';
  end if;
  estado_solicitud_previo := s.estado;
  estado_pago_previo := s.estado_pago;
  revision_financiera_previa := s.finanzas_revision;

  select count(*) into cantidad_qr
  from public.transacciones
  where solicitud_id = p_id
    and upper(proveedor_pago) = 'QR'
    and upper(metodo_pago) = 'QR';
  if cantidad_qr <> 1 then
    raise exception 'No se encontró un único pago QR corregible' using errcode = 'PT409';
  end if;

  select * into t from public.transacciones
  where solicitud_id = p_id
    and upper(proveedor_pago) = 'QR'
    and upper(metodo_pago) = 'QR'
  for update;
  if t.recibo_id is not null then
    raise exception 'El pago está asociado a un recibo y requiere revisión financiera'
      using errcode = 'PT409';
  end if;
  transaccion_original := to_jsonb(t);

  select exists (
    select 1 from public.transacciones where solicitud_id = p_id and id <> t.id
  ) into hay_otros_pagos;

  if s.finanzas_version = 1 then
    select h.motivo into ultimo_evento_qr
    from public.solicitud_finanzas_historial h
    where h.solicitud_id = p_id
      and h.motivo in ('Pago directo sin recargo', 'Corrección de pago QR')
    order by h.revision desc
    limit 1;
    restaurar_wompi := ultimo_evento_qr = 'Pago directo sin recargo'
      and s.aplica_wompi is false;
    if restaurar_wompi and hay_otros_pagos then
      raise exception 'La solicitud tiene otros pagos y requiere conciliación financiera'
        using errcode = 'PT409';
    end if;
  end if;

  delete from public.transacciones where id = t.id;
  if not found then raise exception 'No se pudo retirar el registro QR'; end if;

  update public.solicitudes_servicio
  set estado_pago = 'pendiente', fecha_pago = null
  where id = p_id;

  if restaurar_wompi then
    entradas := jsonb_build_object(
      'precio_base', s.precio_base,
      'precio', s.precio,
      'motivo_precio_pagado', s.motivo_precio_pagado,
      'adelanto_proveedor', s.adelanto_proveedor,
      'adelanto_concepto', s.adelanto_concepto,
      'adelanto_motivo', s.adelanto_motivo,
      'aplica_wompi', true,
      'aplica_ajuste_iva', s.aplica_ajuste_iva,
      'requiere_fe', s.requiere_fe
    );
    select coalesce(jsonb_agg(jsonb_build_object(
      'tipo_item', tipo_item, 'descripcion', descripcion, 'cantidad', cantidad,
      'precio_unitario', precio_unitario, 'recibo_item_id', recibo_item_id
    ) order by orden, id), '[]'::jsonb)
    into items from public.solicitud_items where solicitud_id = p_id;

    perform hulp_finanzas.guardar_v1(
      p_id, s.finanzas_revision, p_actor, entradas, items, 'Corrección de pago QR'
    );
  end if;

  select coalesce(sum(monto), 0), max(fecha_pago)
  into total_pagado, fecha_pago_resultado
  from public.transacciones where solicitud_id = p_id;

  select * into s from public.solicitudes_servicio where id = p_id;
  revision_resultado := s.finanzas_revision;
  total_cliente := case
    when s.finanzas_version = 1 then s.total_cliente
    else coalesce(s.precio_base, s.precio, 0) + coalesce(s.precio_adicionales, 0)
  end;

  if total_cliente > 0 and total_pagado >= total_cliente then
    v_estado_pago_resultado := 'pagado';
    update public.solicitudes_servicio
    set estado_pago = v_estado_pago_resultado,
        fecha_pago = coalesce(fecha_pago_resultado, now())
    where id = p_id;
  else
    v_estado_pago_resultado := 'pendiente';
    update public.solicitudes_servicio
    set estado_pago = v_estado_pago_resultado, fecha_pago = null
    where id = p_id;
  end if;

  insert into public.solicitud_pagos_qr_anulaciones(
    solicitud_id, transaccion_id, actor_id, motivo, transaccion_original,
    estado_solicitud_previo, estado_pago_previo, estado_pago_resultado,
    revision_financiera_previa, revision_financiera_resultado, finanzas_restauradas
  ) values (
    p_id, t.id, p_actor, motivo, transaccion_original,
    estado_solicitud_previo, estado_pago_previo, v_estado_pago_resultado,
    revision_financiera_previa, revision_resultado, restaurar_wompi
  ) returning id into auditoria_id;

  return jsonb_build_object(
    'anulacion_id', auditoria_id,
    'estado_pago', v_estado_pago_resultado,
    'finanzas_restauradas', restaurar_wompi,
    'revision_financiera', revision_resultado
  );
end;
$$;

revoke all on function public.solicitud_pago_qr_v1(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.solicitud_pago_qr_v1(uuid, uuid) to service_role;
revoke all on function public.solicitud_pago_qr_anular_v1(uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function public.solicitud_pago_qr_anular_v1(uuid, uuid, text)
  to service_role;

notify pgrst, 'reload schema';
commit;
