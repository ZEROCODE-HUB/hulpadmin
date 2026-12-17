begin;
set local hulp.target_ref = 'ptafsiwlhxomgqmdmidf';
do $$ begin
  if current_setting('hulp.target_ref', true) is distinct from 'ptafsiwlhxomgqmdmidf' then
    raise exception 'Solo Hulp/test';
  end if;
end $$;

create or replace function public.solicitud_pago_qr_anular_v1(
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
    restaurar_wompi := coalesce(
      ultimo_evento_qr = 'Pago directo sin recargo', false
    ) and s.aplica_wompi is false;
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

notify pgrst, 'reload schema';
commit;
