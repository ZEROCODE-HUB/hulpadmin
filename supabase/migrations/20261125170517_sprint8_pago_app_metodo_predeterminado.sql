-- Métodos guardados predeterminados tienen la prioridad del flujo anterior.
create function public.solicitud_metodo_predeterminado_v1(p_cliente uuid)
returns text
language sql stable set search_path = ''
as $$
  select case when elegido.activo and elegido.fuente ~ '^[1-9][0-9]*$' then elegido.fuente end
  from (
    select 0 as prioridad, m.id, m.creado_en as registrado_en,
      m.payment_source_id::text as fuente,
      lower(btrim(m.estado)) in ('activo', 'active', 'approved', 'available') as activo
    from public.metodos_pago m
    where m.usuario_id = p_cliente and m.es_predeterminado is true
    union all
    select 1, t.id, t.creada_en, t.payment_source_id, t.activa
    from public.tarjetas_guardadas t
    where t.usuario_id = p_cliente and t.predeterminada is true
  ) elegido
  order by elegido.prioridad, elegido.registrado_en desc nulls last, elegido.id
  limit 1
$$;

revoke all on function public.solicitud_metodo_predeterminado_v1(uuid)
  from public, anon, authenticated;
grant execute on function public.solicitud_metodo_predeterminado_v1(uuid) to service_role;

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
   'adelanto_proveedor',0,'aplica_ajuste_iva',false,'requiere_fe',false);
  p_items:='[]'::jsonb;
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
