-- Una Directa vigente conserva visibilidad para su destinatario aunque no pueda aceptarla.
create function hulp_ofertas.oferta_visible(p_publicacion uuid,p_actor uuid)
returns boolean
language sql stable security definer set search_path to ''
as $$
  select case when exists (
    select 1 from hulp_ofertas.publicaciones p where p.id=p_publicacion and p.tipo='directa')
    then hulp_ofertas.oferta_disponible_sin_horario(p_publicacion,p_actor)
    else hulp_ofertas.esta_disponible(p_publicacion,p_actor)
  end
$$;

revoke all on function hulp_ofertas.oferta_visible(uuid,uuid) from public, anon, authenticated;
grant execute on function hulp_ofertas.oferta_visible(uuid,uuid) to service_role;

create function public.solicitud_directa_cruces_talento_v1()
returns table (solicitud_id uuid)
language sql stable security definer set search_path to ''
as $$
  select s.id
  from public.solicitudes_servicio s
  join public.usuarios u on u.id=(select auth.uid()) and u.rol='proveedor'
  where s.estado='entrantes' and s.tipo_asignacion='directa' and s.profesional_id=u.id
    and hulp_ofertas.oferta_disponible_sin_horario(s.publicacion_id,u.id)
    and not hulp_ofertas.esta_disponible(s.publicacion_id,u.id)
$$;

revoke all on function public.solicitud_directa_cruces_talento_v1() from public, anon, authenticated;
grant execute on function public.solicitud_directa_cruces_talento_v1() to authenticated;

CREATE OR REPLACE FUNCTION public.puede_leer_solicitud_sprint4(p_solicitud uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists(
    select 1 from public.solicitudes_servicio s
    join public.usuarios u on u.id=(select auth.uid())
    where s.id=p_solicitud and (
      u.rol='administrador' or (s.tipo_asignacion is distinct from 'sin_asignar' and (
        u.id=s.usuario_id or (u.rol='proveedor' and (
          (s.estado<>'entrantes' and s.profesional_id=u.id)
          or hulp_ofertas.oferta_visible(s.publicacion_id,u.id)
        ))
      ))
    )
  )
$function$;

CREATE OR REPLACE FUNCTION hulp_ofertas.procesar_avisos()
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_app_id text;
  v_api_key text;
  v_aviso record;
begin
  -- pg_net guarda la respuesta por separado. Confirmar solo con un ID de
  -- OneSignal; el UUID del aviso se reutiliza en todos los reintentos.
  update hulp_ofertas.avisos a
  set codigo_http = case when r.status_code between 200 and 299
        and not (coalesce(hulp_ofertas.leer_respuesta_push(r.content), '{}'::jsonb) ? 'id')
      then null else r.status_code end,
      referencia_push = case when r.status_code between 200 and 299
        then nullif(hulp_ofertas.leer_respuesta_push(r.content) ->> 'id', '') end,
      peticion_id = null
  from net._http_response r
  where a.estado = 'pendiente' and r.id = a.peticion_id;

  update hulp_ofertas.avisos
  set estado = 'enviado', enviado_en = now()
  where estado = 'pendiente' and referencia_push is not null;

  update hulp_ofertas.avisos a
  set estado = 'omitido', peticion_id = null
  from hulp_ofertas.publicaciones p, public.solicitudes_servicio s
  where a.publicacion_id = p.id and p.solicitud_id = s.id
    and a.estado = 'pendiente' and a.peticion_id is null
    and (not hulp_ofertas.oferta_disponible_sin_horario(p.id,a.proveedor_id)
      or p.creada_en < now() - interval '29 days'
      or (a.codigo_http between 200 and 299)
      or not exists (
        select 1 from hulp_ofertas.proveedores_elegibles(
          s.ciudad_id, s.servicio_id, a.proveedor_id
        )
      ));

  select decrypted_secret into v_app_id from vault.decrypted_secrets
  where name = 'hulp_talento_onesignal_app_id';
  select decrypted_secret into v_api_key from vault.decrypted_secrets
  where name = 'hulp_talento_onesignal_api_key';
  if nullif(v_app_id, '') is null or nullif(v_api_key, '') is null then return; end if;

  for v_aviso in
    select a.id, a.proveedor_id, p.solicitud_id, a.intentos
    from hulp_ofertas.avisos a
    join hulp_ofertas.publicaciones p on p.id = a.publicacion_id
    join public.solicitudes_servicio s on s.id = p.solicitud_id
    where a.estado = 'pendiente' and a.intento_en <= now()
      and p.creada_en >= now() - interval '29 days'
      and hulp_ofertas.oferta_visible(p.id,a.proveedor_id)
      and exists (
        select 1 from hulp_ofertas.proveedores_elegibles(
          s.ciudad_id, s.servicio_id, a.proveedor_id
        )
      )
    order by a.intento_en, a.id limit 100
    for update of a skip locked
  loop
    update hulp_ofertas.avisos
    set peticion_id = net.http_post(
      url := 'https://api.onesignal.com/notifications',
      headers := jsonb_build_object(
        'Authorization', 'Key ' || v_api_key, 'Content-Type', 'application/json'
      ),
      body := jsonb_build_object(
        'app_id', v_app_id, 'target_channel', 'push', 'idempotency_key', v_aviso.id,
        'filters', jsonb_build_array(
          jsonb_build_object('field', 'tag', 'key', 'user_id_supabase',
            'relation', '=', 'value', v_aviso.proveedor_id),
          jsonb_build_object('field', 'tag', 'key', 'notifications_enabled',
            'relation', '=', 'value', 'true')
        ),
        'headings', jsonb_build_object('en', 'Nueva solicitud', 'es', 'Nueva solicitud'),
        'contents', jsonb_build_object('en', 'Tienes un servicio disponible en Entrantes.',
          'es', 'Tienes un servicio disponible en Entrantes.'),
        'data', jsonb_build_object('solicitud_id', v_aviso.solicitud_id)
      ),
      timeout_milliseconds := 10000
    ), intentos = intentos + 1,
    intento_en = now() + make_interval(mins => (2 ^ least(v_aviso.intentos, 8))::integer),
    codigo_http = null
    where id = v_aviso.id;
  end loop;
end;
$function$;

create or replace view public.solicitudes_talento_v1 as
 SELECT s.id,
    s.usuario_id,
    s.servicio_id,
    s.servicio_nombre,
    s.descripcion,
    s.informacion_adicional,
    s.ubicacion,
    s.fecha,
    s.hora,
    s.precio,
    s.estado,
    s.estado_pago,
    s.profesional_id,
    s.creado_en,
    s.fecha_cancelacion,
    s.fecha_reagendamiento,
    s.fecha_pago,
    s.fecha_aceptacion,
    s.solicitud_original_id,
    s.ticket,
    s.precio_base,
    s.tipo,
    s.precio_adicionales,
    s.ciudad_id,
    s.latitud,
    s.longitud,
    s.direccion_usuario_id,
    s.motivo_precio_pagado,
    s.adelanto_proveedor,
    s.adelanto_motivo,
    s.aplica_wompi,
    s.aplica_ajuste_iva,
    s.requiere_fe,
    s.notas_cliente,
    s.materiales_total,
    s.pago_proveedor,
    s.saldo_transferir,
    s.comision_base,
    s.ajuste_iva_valor,
    s.comision_hulp_iva,
    s.comision_neta_hulp,
    s.iva_valor,
    s.comision_efectiva,
    s.wompi_valor,
    s.total_cliente,
    s.finanzas_version,
    s.finanzas_revision,
    s.finanzas_calculadas_en,
    s.tipo_asignacion,
    s.publicacion_id,
    s.revision_asignacion,
    s.perfil_enviado_en,
    s.proveedor_cancelacion,
    s.cancelacion_proveedor_en,
    s.perfil_pendiente,
    s.asignacion_chat_id,
    s.forma_pago
   FROM solicitudes_servicio s
  WHERE (((s.estado <> 'entrantes'::text) AND (s.profesional_id = ( SELECT hulp_ofertas.actor_del_proxy() AS actor_del_proxy))) OR hulp_ofertas.oferta_visible(s.publicacion_id, ( SELECT hulp_ofertas.actor_del_proxy() AS actor_del_proxy)));
