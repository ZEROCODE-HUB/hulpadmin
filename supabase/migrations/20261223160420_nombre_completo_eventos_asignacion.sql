CREATE OR REPLACE FUNCTION public.solicitud_transicion_sprint4(p_actor uuid, p_id uuid, p_accion text, p_idempotencia uuid, p_publicacion uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  s public.solicitudes_servicio;
  p hulp_ofertas.publicaciones;
  e public.solicitud_estado_eventos;
  v_resultado jsonb;
  v_nombre text;
  v_minutos integer;
  v_previo text:=coalesce(current_setting('hulp_sprint4.aceptar',true),'');
begin
  if p_accion not in ('aceptar','rechazar','cancelar_proveedor') then
    return public.solicitud_transicion_v1(p_actor,p_id,p_accion,p_idempotencia);
  end if;
  select coalesce(nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', nombres, apellidos))) into v_nombre
  from public.usuarios where id=p_actor and rol='proveedor';
  if not found or p_idempotencia is null then
    raise exception using errcode='42501',message='La acción requiere un perfil de proveedor.';
  end if;
  select * into s from public.solicitudes_servicio where id=p_id for update;
  if not found then raise exception using errcode='PT404',message='La solicitud no existe.'; end if;
  select * into e from public.solicitud_estado_eventos
  where solicitud_id=p_id and actor_id=p_actor and idempotencia_id=p_idempotencia;
  if found then
    if e.accion<>(case when p_accion='rechazar' then 'rechazar_oferta' else p_accion end)
      or e.publicacion_id is distinct from p_publicacion then
      raise exception using errcode='PT409',message='El identificador corresponde a otra oferta.';
    end if;
    return jsonb_build_object('repetido',true,'estado_actual',s.estado);
  end if;
  if s.publicacion_id is distinct from p_publicacion then
    raise exception using errcode='PT409',message='La oferta cambió. Actualiza Entrantes.';
  end if;
  if p_accion='cancelar_proveedor' then
    if s.profesional_id is distinct from p_actor
      or s.estado not in ('aceptadas','iniciadas','en camino','en proceso') then
      raise exception using errcode='PT409',message='La asignación ya no se puede cancelar.';
    end if;
    v_nombre:=coalesce(v_nombre,'Proveedor');
    perform hulp_ofertas.registrar(s,'cancelar_proveedor','entrantes',p_actor,p_idempotencia,
      jsonb_build_object('nombre',v_nombre));
    perform hulp_ofertas.cambiar(s,'abierta',null,
      case when hulp_ofertas.hora_servicio(s.fecha,s.hora)>clock_timestamp()
        then 'cancelacion' else 'cancelacion_vencida' end,null,v_nombre);
    return jsonb_build_object('repetido',false,'estado_actual','entrantes');
  end if;
  if s.estado<>'entrantes' then
    if p_accion='aceptar' and s.fecha_aceptacion is not null and s.profesional_id<>p_actor then
      raise exception using errcode='PT409',message='Este servicio ya fue tomado';
    end if;
    raise exception using errcode='PT409',message='La solicitud ya no está pendiente.';
  end if;
  if hulp_ofertas.hora_servicio(s.fecha,s.hora)<=clock_timestamp() then
    raise exception using errcode='PT409',message='La oferta venció';
  end if;
  select * into p from hulp_ofertas.publicaciones where id=p_publicacion and solicitud_id=p_id;
  if not found or p.cerrada_en is not null or p.vence_en<=clock_timestamp() then
    raise exception using errcode='PT409',message='La oferta ya no está disponible.';
  end if;
  if p.programada_para is not null or (p.tipo='directa'
    and hulp_ofertas.reapertura_directa_en(s.fecha,p.creada_en)<=clock_timestamp()) then
    raise exception using errcode='PT409',message='La oferta ya no está disponible. Actualiza Entrantes.';
  end if;
  if p_accion='rechazar' then
    if p.tipo<>'directa' or p.destinatario_id is distinct from p_actor then
      raise exception using errcode='42501',message='Solo el destinatario puede rechazar la oferta directa.';
    end if;
    perform hulp_ofertas.registrar(s,'rechazar_oferta','entrantes',p_actor,p_idempotencia,
      jsonb_build_object('nombre',coalesce(v_nombre,'Proveedor')));
    perform hulp_ofertas.cambiar(s,'abierta',null,'rechazo',p_actor);
    return jsonb_build_object('repetido',false,'estado_actual','entrantes');
  end if;
  perform hulp_ofertas.bloquear_agenda(p_actor);
  if p.vence_en<=clock_timestamp() or (p.tipo='directa'
    and hulp_ofertas.reapertura_directa_en(s.fecha,p.creada_en)<=clock_timestamp()) then
    raise exception using errcode='PT409',message='La oferta ya no está disponible. Actualiza Entrantes.';
  end if;
  if not hulp_ofertas.oferta_disponible_sin_horario(p_publicacion,p_actor) then
    raise exception using errcode='42501',message='La oferta ya no está disponible para este proveedor.';
  end if;
  select minutos into v_minutos from hulp_ofertas.duraciones_solicitud where solicitud_id=s.id;
  if exists(select 1 from hulp_ofertas.cruce_horario(
      p_actor,s.id,s.fecha,s.hora,v_minutos,p_publicacion,clock_timestamp())) then
    raise exception using errcode='PT409',message='Este horario se cruza con otro servicio o una asignación directa pendiente.';
  end if;
  perform set_config('hulp_sprint4.aceptar',p_id::text,true);
  v_resultado:=public.solicitud_transicion_v1(p_actor,p_id,'aceptar',p_idempotencia);
  perform set_config('hulp_sprint4.aceptar',v_previo,true);
  update hulp_ofertas.publicaciones set cerrada_en=clock_timestamp() where id=p_publicacion;
  update public.solicitudes_servicio set revision_asignacion=null where id=p_id;
  
    return v_resultado || jsonb_build_object('confirmada', exists (
      select 1 from hulp_ofertas.confirmaciones_reserva where solicitud_id = p_id
    ));
  
end $function$;
