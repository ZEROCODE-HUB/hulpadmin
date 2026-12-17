-- La interfaz y el cobro comparten el mismo orden para los registros existentes.
create function public.metodo_pago_predeterminado_v1(p_cliente uuid default auth.uid())
returns table (id uuid, tipo text, fuente text)
language sql stable set search_path = ''
as $$
  select elegido.id, elegido.tipo,
    case when current_user in ('postgres', 'service_role') then elegido.fuente end
  from (
    select 0 as prioridad, m.creado_en as registrado_en, m.id,
      upper(btrim(m.tipo)) as tipo, m.payment_source_id::text as fuente,
      lower(btrim(m.estado)) in ('activo', 'active', 'approved', 'available') as activo
    from public.metodos_pago m
    where m.usuario_id = p_cliente and m.es_predeterminado is true
    union all
    select 1, t.creada_en, t.id, 'CARD', t.payment_source_id, t.activa
    from public.tarjetas_guardadas t
    where t.usuario_id = p_cliente and t.predeterminada is true
    order by prioridad, registrado_en desc nulls last, id
    limit 1
  ) elegido
  where (current_user in ('postgres', 'service_role') or p_cliente = (select auth.uid()))
    and elegido.activo and elegido.fuente ~ '^[1-9][0-9]*$'
$$;
revoke all on function public.metodo_pago_predeterminado_v1(uuid) from public, anon, authenticated;
grant execute on function public.metodo_pago_predeterminado_v1(uuid) to authenticated, service_role;

create or replace function public.solicitud_metodo_predeterminado_v1(p_cliente uuid)
returns text
language sql stable set search_path = ''
as $$
  select m.fuente from public.metodo_pago_predeterminado_v1(p_cliente) m
$$;

create function public.establecer_metodo_pago_predeterminado(p_id uuid, p_tipo text)
returns void
language plpgsql set search_path = ''
as $$
declare
  v_cliente uuid := auth.uid();
  v_es_tarjeta boolean := p_tipo = 'CARD';
begin
  if v_cliente is null then
    raise exception 'Inicia sesión para cambiar el método de pago' using errcode = '42501';
  end if;
  if p_tipo is null or p_tipo not in ('CARD', 'NEQUI', 'DAVIPLATA', 'BANCOLOMBIA_TRANSFER') then
    raise exception 'Método de pago no válido' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_cliente::text, 14570));
  if v_es_tarjeta then
    perform 1 from public.tarjetas_guardadas t
    where t.id = p_id and t.usuario_id = v_cliente and t.activa
      and t.payment_source_id ~ '^[1-9][0-9]*$'
    for update;
  else
    perform 1 from public.metodos_pago m
    where m.id = p_id and m.usuario_id = v_cliente and upper(btrim(m.tipo)) = p_tipo
      and lower(btrim(m.estado)) in ('activo', 'active', 'approved', 'available')
      and m.payment_source_id > 0
    for update;
  end if;
  if not found then
    raise exception 'El método de pago ya no está disponible' using errcode = 'PT409';
  end if;

  update public.tarjetas_guardadas t
    set predeterminada = (v_es_tarjeta and t.id = p_id)
    where t.usuario_id = v_cliente
      and t.predeterminada is distinct from (v_es_tarjeta and t.id = p_id);
  update public.metodos_pago m
    set es_predeterminado = (not v_es_tarjeta and m.id = p_id)
    where m.usuario_id = v_cliente
      and m.es_predeterminado is distinct from (not v_es_tarjeta and m.id = p_id);
end;
$$;
revoke all on function public.establecer_metodo_pago_predeterminado(uuid, text) from public, anon, authenticated;
grant execute on function public.establecer_metodo_pago_predeterminado(uuid, text) to authenticated;
