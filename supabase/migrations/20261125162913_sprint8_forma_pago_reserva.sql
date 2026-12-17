alter table public.solicitudes_servicio
  add column forma_pago text
    constraint solicitudes_forma_pago_check check (forma_pago in ('app','directo'));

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
  if s.forma_pago='app' and not exists(
    select 1 from public.tarjetas_guardadas t
    where t.usuario_id=p_actor and t.activa is true and t.payment_source_id ~ '^[1-9][0-9]*$'
  ) then
   raise exception 'Agrega una tarjeta activa para pagar por el app' using errcode='PT409';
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

CREATE OR REPLACE FUNCTION public.solicitud_cobro_preparar_v1(p_actor uuid, p_id uuid, p_recibo uuid, p_tarjeta boolean, p_revision bigint, p_centavos bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare s public.solicitudes_servicio; entradas jsonb; items jsonb; r jsonb; intento uuid:=gen_random_uuid(); rol_actor text;
begin
 perform public.solicitud_finanzas_leer(p_actor,p_id);
 select * into s from public.solicitudes_servicio where id=p_id for update;
 if s.forma_pago='directo' then
  raise exception 'Esta solicitud es de Pago directo' using errcode='PT409';
 end if;
 if s.forma_pago='app' and (
  s.estado is distinct from 'finalizadas' or p_tarjeta is distinct from true or s.estado_pago='pagado'
 ) then
  raise exception 'Esta solicitud no tiene un cobro de tarjeta disponible' using errcode='PT409';
 end if;
 if s.finanzas_version is distinct from 1 then raise exception 'Solo versión 1'; end if;
 if p_revision is not null and p_revision<>s.finanzas_revision then raise exception 'La solicitud cambió. Confirma el importe nuevamente' using errcode='40001'; end if;
 if exists(select 1 from public.intentos_cobro where solicitud_id=p_id and resultado='pendiente'
  and detalle ? 'finanzas_revision') then raise exception 'Ya hay un cobro pendiente; consulta su estado'; end if;
 if p_recibo is not null then
  if s.usuario_id<>p_actor and not exists(select 1 from public.usuarios where id=p_actor and rol='administrador') then
   raise exception 'Solo el cliente o Admin acepta el recibo';
  end if;
  if exists(select 1 from public.transacciones where recibo_id=p_recibo) then raise exception 'Recibo ya pagado'; end if;
  update public.recibos set estado='aceptado',respondido_en=now()
   where id=p_recibo and solicitud_id=p_id and estado in ('pendiente','aceptado');
  if not found then raise exception 'Recibo no disponible'; end if;
  select * into s from public.solicitudes_servicio where id=p_id;
 end if;
 if s.aplica_wompi is distinct from p_tarjeta then
  select coalesce(jsonb_agg(jsonb_build_object('tipo_item',tipo_item,'descripcion',descripcion,
   'cantidad',cantidad,'precio_unitario',precio_unitario,'recibo_item_id',recibo_item_id) order by orden,id),'[]')
  into items from public.solicitud_items where solicitud_id=p_id;
  entradas:=jsonb_build_object('precio_base',s.precio_base,'precio',s.precio,
   'motivo_precio_pagado',s.motivo_precio_pagado,'adelanto_proveedor',s.adelanto_proveedor,
   'adelanto_motivo',s.adelanto_motivo,
   'aplica_wompi',p_tarjeta,'aplica_ajuste_iva',s.aplica_ajuste_iva,'requiere_fe',s.requiere_fe);
  perform hulp_finanzas.guardar_v1(p_id,s.finanzas_revision,null,entradas,items,'Método verificado de cobro');
  select * into s from public.solicitudes_servicio where id=p_id;
 end if;
 if p_recibo is null then
  r:=public.solicitud_importe_cobro(p_actor,p_id,s.finanzas_revision);
 else
  r:=public.solicitud_recibo_importe_cobro_v1(p_actor,p_id,s.finanzas_revision,p_recibo);
 end if;
 if p_centavos is not null and p_centavos<>(r->>'centavos')::numeric::bigint then raise exception 'El importe cambió. Confirma el pago nuevamente' using errcode='40001'; end if;
 if (r->>'centavos')::numeric<150000 then raise exception 'El monto mínimo de pago es $1.500 COP.'; end if;
 select rol into rol_actor from public.usuarios where id=p_actor;
 insert into public.intentos_cobro(id,solicitud_id,recibo_id,ticket,usuario_id,rol_solicitante,
  metodo,monto_centavos,resultado,detalle)
 values(intento,p_id,p_recibo,s.ticket,p_actor,rol_actor,case when p_tarjeta then 'CARD' else 'OTRO' end,
  (r->>'centavos')::numeric::bigint,'pendiente',jsonb_build_object('finanzas_revision',s.finanzas_revision));
 return r || jsonb_build_object('intento_id',intento);
end $function$;
