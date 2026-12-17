create function public.desvincular_nequi(p_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_cliente uuid := auth.uid();
  v_estado text;
  v_telefono text;
begin
  if v_cliente is null then
    raise exception 'Inicia sesión para desvincular Nequi' using errcode = '42501';
  end if;

  -- Serializa la desvinculación con el cambio de método predeterminado.
  perform pg_advisory_xact_lock(hashtextextended(v_cliente::text, 14570));
  select lower(btrim(m.estado)), right(regexp_replace(m.numero_telefono, '[^0-9]', '', 'g'), 10)
    into v_estado, v_telefono
  from public.metodos_pago m
  where m.id = p_id and m.usuario_id = v_cliente and m.tipo = 'NEQUI'
  for update;

  if v_estado = 'desvinculado' then
    return;
  end if;
  if v_estado is null or v_estado not in ('activo', 'active', 'approved', 'available') then
    raise exception 'La cuenta Nequi ya no está disponible' using errcode = 'PT409';
  end if;

  -- Un mismo número puede tener más de una fuente de pago activa.
  update public.metodos_pago m
  set estado = 'Desvinculado', es_predeterminado = false, actualizado_en = now()
  where m.usuario_id = v_cliente and m.tipo = 'NEQUI'
    and lower(btrim(m.estado)) in ('activo', 'active', 'approved', 'available')
    and (m.id = p_id or (
      length(v_telefono) = 10
      and right(regexp_replace(m.numero_telefono, '[^0-9]', '', 'g'), 10) = v_telefono
    ));
end;
$$;

revoke all on function public.desvincular_nequi(uuid) from public, anon, authenticated;
grant execute on function public.desvincular_nequi(uuid) to authenticated;
