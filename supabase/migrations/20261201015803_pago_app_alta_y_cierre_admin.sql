begin;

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
 if admin then
  s.forma_pago:='app';
 elsif s.forma_pago is not null then
  if s.forma_pago not in ('app','directo') then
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

create or replace function hulp_finanzas.proteger_forma_pago_reserva()
returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if new.forma_pago is not null and current_user not in ('postgres', 'service_role') then
      raise exception 'Elige la forma de pago desde la operación de reserva' using errcode = '42501';
    end if;
  elsif new.forma_pago is distinct from old.forma_pago and (
    current_user in ('postgres', 'service_role')
    and coalesce(current_setting('hulp_finanzas.cambio_pago_admin_id', true), '') = old.id::text
    and old.tipo = 'app' and old.forma_pago = 'directo'
    and old.estado_pago = 'pendiente' and new.forma_pago = 'app'
    and old.estado = 'finalizadas' and new.estado = 'finalizadas'
  ) is not true then
    raise exception 'La forma de pago se elige al agendar' using errcode = '42501';
  end if;
  return new;
end;
$$;

create or replace function public.solicitud_finalizar_cambio_pago_admin_v1(
  p_actor uuid, p_id uuid, p_profesional_id uuid, p_revision bigint, p_centavos bigint
) returns boolean language plpgsql set search_path = '' as $$
declare
  s public.solicitudes_servicio;
  cotizacion jsonb;
  cambio_previo text := coalesce(current_setting('hulp_finanzas.cambio_pago_admin_id', true), '');
begin
  if not exists (select 1 from public.usuarios where id = p_actor and rol = 'administrador') then
    raise exception using errcode = '42501', message = 'La acción requiere un perfil de administrador.';
  end if;

  select * into s from public.solicitudes_servicio where id = p_id for update;
  if not found then
    raise exception using errcode = 'PT404', message = 'La solicitud no existe.';
  end if;
  if s.estado = 'finalizadas' then
    return false;
  end if;
  if s.tipo is distinct from 'app' or s.forma_pago is distinct from 'directo'
     or s.estado_pago is distinct from 'pendiente' or s.finanzas_version is distinct from 1 then
    raise exception using errcode = 'PT409', message = 'La solicitud ya no admite el cambio a Pago por la app.';
  end if;
  if exists (select 1 from public.intentos_cobro where solicitud_id = p_id and resultado = 'pendiente') then
    raise exception using errcode = 'PT409', message = 'Consulta el cobro pendiente antes de iniciar otro.';
  end if;
  if public.solicitud_metodo_predeterminado_v1(s.usuario_id) is null then
    raise exception using errcode = 'PT409', message = 'El cliente no tiene un método predeterminado disponible.';
  end if;

  cotizacion := public.solicitud_cobro_cotizar_v1(p_actor, p_id, null, true);
  if p_revision is null or p_revision is distinct from (cotizacion->>'revision')::bigint
     or p_centavos is distinct from round((cotizacion->>'monto')::numeric * 100)::bigint
     or (cotizacion->>'pagado')::boolean is true then
    raise exception using errcode = 'PT409', message = 'El resumen de pago cambió. Revísalo antes de finalizar.';
  end if;
  if p_centavos is null or p_centavos < 150000 then
    raise exception using errcode = 'PT422', message = 'El monto mínimo de pago es $1.500 COP.';
  end if;

  if not public.solicitud_finalizar_admin_v1(p_actor, p_id, p_profesional_id) then
    return false;
  end if;
  perform set_config('hulp_finanzas.cambio_pago_admin_id', p_id::text, true);
  update public.solicitudes_servicio set forma_pago = 'app' where id = p_id;
  perform set_config('hulp_finanzas.cambio_pago_admin_id', cambio_previo, true);
  return true;
end;
$$;

revoke all on function public.solicitud_finalizar_cambio_pago_admin_v1(uuid, uuid, uuid, bigint, bigint)
  from public, anon, authenticated;
grant execute on function public.solicitud_finalizar_cambio_pago_admin_v1(uuid, uuid, uuid, bigint, bigint)
  to service_role;

commit;
