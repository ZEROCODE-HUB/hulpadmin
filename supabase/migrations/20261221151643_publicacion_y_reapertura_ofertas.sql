-- Tanto la ventana de publicación como el corte de Directa usan días civiles de Bogotá.
alter table hulp_ofertas.publicaciones add column programada_para timestamptz;
create index publicaciones_programadas_por_fecha
  on hulp_ofertas.publicaciones(programada_para)
  where programada_para is not null and cerrada_en is null;

alter table public.solicitud_estado_eventos
  drop constraint solicitud_estado_eventos_transicion_valida,
  add constraint solicitud_estado_eventos_transicion_valida check (
    (accion = 'aceptar' and estado_anterior = 'entrantes' and estado_nuevo = 'aceptadas')
    or (accion = 'en_camino' and estado_anterior in ('aceptadas','iniciadas') and estado_nuevo = 'en camino')
    or (accion = 'empece' and estado_anterior = 'en camino' and estado_nuevo = 'en proceso')
    or (accion = 'termine' and estado_anterior = 'en proceso' and estado_nuevo = 'finalizadas')
    or (accion = 'finalizar_admin' and estado_anterior in (
      'entrantes','aceptadas','iniciadas','en camino','en proceso','cancelada','canceladas')
      and estado_nuevo = 'finalizadas')
    or (accion in ('publicar_oferta','programar_oferta','rechazar_oferta','vencer_oferta',
      'reabrir_medianoche','reabrir_corte_directa') and estado_anterior = 'entrantes' and estado_nuevo = 'entrantes')
    or (accion in ('cancelar_proveedor','reemplazar_proveedor')
      and estado_anterior in ('entrantes','aceptadas','iniciadas','en camino','en proceso')
      and estado_nuevo = 'entrantes')
    or (accion = 'perfil_enviado' and estado_anterior = estado_nuevo
      and estado_anterior in ('aceptadas','iniciadas','en camino','en proceso'))
    or (accion = 'activar_admin' and estado_anterior in (
      'entrantes','aceptadas','iniciadas','cancelada','canceladas') and estado_nuevo = 'en camino')
    or (accion = 'iniciar_admin' and estado_anterior in (
      'entrantes','aceptadas','iniciadas','en camino','cancelada','canceladas') and estado_nuevo = 'en proceso')
    or (accion = 'corregir_hora_agenda' and estado_anterior = estado_nuevo)
  );

create function hulp_ofertas.reapertura_directa_en(p_fecha date, p_creada_en timestamptz)
returns timestamptz
language sql immutable strict set search_path to ''
as $function$
  select corte
  from (select ((p_fecha - 1) + time '18:00') at time zone 'America/Bogota' as corte) horario
  where p_creada_en < corte
$function$;

revoke all on function hulp_ofertas.reapertura_directa_en(date, timestamptz) from public, anon, authenticated;
grant execute on function hulp_ofertas.reapertura_directa_en(date, timestamptz) to service_role;

CREATE OR REPLACE FUNCTION hulp_ofertas.nueva_publicacion(p_s public.solicitudes_servicio, p_tipo text, p_motivo text, p_excluido uuid DEFAULT NULL::uuid, p_avisar boolean DEFAULT true, p_creada_en timestamp with time zone DEFAULT clock_timestamp())
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_id uuid:=gen_random_uuid();
  v_corte timestamptz:=hulp_ofertas.hora_servicio(p_s.fecha,p_s.hora);
  v_programada_para timestamptz;
begin
  if v_corte is null or v_corte<=clock_timestamp() then
    raise exception using errcode='PT409',message='Reprograma el servicio antes de publicar.';
  end if;
  if p_tipo='directa' and p_avisar and not exists (
    select 1 from hulp_ofertas.proveedores_elegibles(p_s.ciudad_id,p_s.servicio_id,p_s.profesional_id)
  ) then
    raise exception using errcode='22023',message='El proveedor no cumple los criterios de asignación.';
  end if;
  if p_tipo='abierta' and p_avisar and p_motivo not in ('rechazo','cancelacion') then
    v_programada_para := (p_s.fecha - 3)::timestamp at time zone 'America/Bogota';
    if v_programada_para <= clock_timestamp() then v_programada_para := null; end if;
  end if;
  insert into hulp_ofertas.publicaciones(
    id,solicitud_id,tipo,destinatario_id,excluido_id,motivo,vence_en,creada_en,programada_para
  )
  values(v_id,p_s.id,p_tipo,p_s.profesional_id,p_excluido,p_motivo,v_corte,p_creada_en,v_programada_para);
  if p_avisar and v_programada_para is null then
    insert into hulp_ofertas.avisos(publicacion_id,proveedor_id)
    select v_id,e.proveedor_id
    from hulp_ofertas.proveedores_elegibles(p_s.ciudad_id,p_s.servicio_id,
      case when p_tipo='directa' then p_s.profesional_id end) e
    where e.proveedor_id is distinct from p_excluido;
  end if;
  return v_id;
end $function$;

CREATE OR REPLACE FUNCTION hulp_ofertas.preparar_solicitud()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_tipo text;
begin
  if tg_op='INSERT' then
    v_tipo:=nullif(current_setting('hulp_sprint4.tipo_alta',true),'');
    new.tipo_asignacion:=coalesce(v_tipo,case when new.profesional_id is null then 'abierta' else 'directa' end);
  elsif new.profesional_id is distinct from old.profesional_id then
    new.asignacion_chat_id:=gen_random_uuid();
  end if;
  if new.estado='entrantes' and (tg_op='INSERT' or
    current_setting('hulp_sprint4.cambio',true) is distinct from new.id::text and
    (new.profesional_id,new.fecha,new.hora,new.servicio_id,new.ciudad_id)
      is distinct from (old.profesional_id,old.fecha,old.hora,old.servicio_id,old.ciudad_id)) then
    if tg_op='UPDATE' then
      if new.profesional_id is distinct from old.profesional_id then
        raise exception using errcode='PT409',message='Cambia el proveedor desde la operación de asignación.';
      end if;
      update hulp_ofertas.publicaciones set cerrada_en=clock_timestamp() where id=old.publicacion_id and cerrada_en is null;
    end if;
    if (new.tipo_asignacion='directa') is distinct from (new.profesional_id is not null) then
      raise exception using errcode='22023',message='El tipo de asignación no coincide con el proveedor.';
    end if;
    new.revision_asignacion:=case when new.fecha=(clock_timestamp() at time zone 'America/Bogota')::date
      then 'Servicio del día pendiente' end;
    if tg_op='UPDATE' and new.tipo_asignacion<>'sin_asignar' then
      new.publicacion_id:=hulp_ofertas.nueva_publicacion(new,new.tipo_asignacion,
        'edicion');
      if exists (select 1 from hulp_ofertas.publicaciones
          where id=new.publicacion_id and programada_para is not null) then
        new.revision_asignacion:='Publicación programada';
      end if;
    end if;
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION hulp_ofertas.publicar_alta_sprint4()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_id uuid; v_programada timestamptz;
begin
  if new.tipo_asignacion<>'sin_asignar' then
    v_id:=hulp_ofertas.nueva_publicacion(new,new.tipo_asignacion,'alta');
    select programada_para into v_programada from hulp_ofertas.publicaciones where id=v_id;
    update public.solicitudes_servicio
      set publicacion_id=v_id,
          revision_asignacion=case when v_programada is not null
            then 'Publicación programada' else new.revision_asignacion end
      where id=new.id;
    new.publicacion_id:=v_id;
    perform hulp_ofertas.registrar(new,
      case when v_programada is null then 'publicar_oferta' else 'programar_oferta' end,
      'entrantes',null,gen_random_uuid(),
      jsonb_strip_nulls(jsonb_build_object('tipo',new.tipo_asignacion,
        'proveedor_nuevo',new.profesional_id,'programada_para',v_programada)));
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION hulp_ofertas.esta_disponible(p_publicacion uuid, p_actor uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists(
    select 1 from hulp_ofertas.publicaciones p
    join public.solicitudes_servicio s on s.id=p.solicitud_id and s.publicacion_id=p.id
    where p.id=p_publicacion and p_actor is not null and p.cerrada_en is null and p.vence_en>statement_timestamp()
      and p.programada_para is null
      and (p.tipo<>'directa'
        or (hulp_ofertas.reapertura_directa_en(s.fecha,p.creada_en) <= statement_timestamp()) is not true)
      and s.estado='entrantes' and p.excluido_id is distinct from p_actor
      and (p.tipo='abierta' or p.destinatario_id=p_actor)
      and exists(select 1 from hulp_ofertas.proveedores_elegibles(s.ciudad_id,s.servicio_id,p_actor))
  )
$function$;

CREATE OR REPLACE FUNCTION hulp_ofertas.cambiar(p_s public.solicitudes_servicio, p_tipo text, p_profesional uuid, p_motivo text, p_excluido uuid DEFAULT NULL::uuid, p_cancelacion text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_id uuid; v_previo text:=coalesce(current_setting('hulp_sprint4.cambio',true),'');
begin
  update hulp_ofertas.publicaciones set cerrada_en=clock_timestamp()
  where id=p_s.publicacion_id and cerrada_en is null;
  p_s.profesional_id:=p_profesional;
  if p_tipo<>'sin_asignar' and p_motivo<>'cancelacion_vencida' then
    v_id:=hulp_ofertas.nueva_publicacion(p_s,p_tipo,p_motivo,p_excluido);
  end if;
  perform set_config('hulp_sprint4.cambio',p_s.id::text,true);
  update public.solicitudes_servicio set tipo_asignacion=p_tipo,publicacion_id=v_id,
    profesional_id=p_profesional,estado='entrantes',fecha_aceptacion=null,perfil_enviado_en=null,
    asignacion_chat_id=gen_random_uuid(),
    perfil_pendiente=perfil_pendiente or p_motivo in ('reemplazo','cancelacion','cancelacion_vencida'),
    revision_asignacion=case
      when p_motivo='corte_directa' then 'Oferta abierta por falta de respuesta'
      when exists (select 1 from hulp_ofertas.publicaciones
                   where id=v_id and programada_para is not null) then 'Publicación programada'
      when p_motivo='medianoche' then 'Servicio del día pendiente'
      when p_cancelacion is not null then 'Canceló el proveedor'
      when fecha=(clock_timestamp() at time zone 'America/Bogota')::date then 'Servicio del día pendiente' end,
    proveedor_cancelacion=coalesce(p_cancelacion,proveedor_cancelacion),
    cancelacion_proveedor_en=case when p_cancelacion is not null then clock_timestamp() else cancelacion_proveedor_en end
  where id=p_s.id;
  perform set_config('hulp_sprint4.cambio',v_previo,true);
  return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.solicitud_asignar_sprint4(p_actor uuid, p_id uuid, p_tipo text, p_profesional uuid, p_publicacion uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare s public.solicitudes_servicio; v_id uuid; v_motivo text; v_programada timestamptz;
begin
  if not exists(select 1 from public.usuarios where id=p_actor and rol='administrador') then
    raise exception using errcode='42501',message='Solo Admin puede cambiar la asignación.';
  end if;
  select * into s from public.solicitudes_servicio where id=p_id for update;
  if not found or s.estado not in ('entrantes','aceptadas','iniciadas','en camino','en proceso')
    or s.publicacion_id is distinct from p_publicacion then
    raise exception using errcode='PT409',message='Actualiza la solicitud antes de guardar.';
  end if;
  if p_tipo is null or p_tipo not in ('abierta','directa','sin_asignar')
    or (p_tipo='directa') is distinct from (p_profesional is not null)
    or (s.estado<>'entrantes' and (p_tipo<>'directa' or p_profesional=s.profesional_id)) then
    raise exception using errcode='22023',message='Selecciona un tipo de asignación y un proveedor válidos.';
  end if;
  v_motivo:=case when s.estado<>'entrantes' then 'reemplazo' else 'asignacion_admin' end;
  v_id:=hulp_ofertas.cambiar(s,p_tipo,p_profesional,v_motivo);
  select programada_para into v_programada from hulp_ofertas.publicaciones where id=v_id;
  perform hulp_ofertas.registrar(s,case
    when v_motivo='reemplazo' then 'reemplazar_proveedor'
    when v_programada is not null then 'programar_oferta'
    else 'publicar_oferta' end,
    'entrantes',p_actor,gen_random_uuid(),jsonb_build_object('proveedor_anterior',s.profesional_id,
      'proveedor_nuevo',p_profesional,'publicacion_nueva',v_id,'tipo',p_tipo)
      || jsonb_strip_nulls(jsonb_build_object('programada_para',v_programada)));
  return jsonb_build_object('publicacion_id',v_id,'profesional_anterior',s.profesional_id);
end $function$;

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
  v_previo text:=coalesce(current_setting('hulp_sprint4.aceptar',true),'');
begin
  if p_accion not in ('aceptar','rechazar','cancelar_proveedor') then
    return public.solicitud_transicion_v1(p_actor,p_id,p_accion,p_idempotencia);
  end if;
  select nullif(trim(concat_ws(' ',nombres,apellidos)),'') into v_nombre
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
        then 'cancelacion' else 'cancelacion_vencida' end,p_actor,v_nombre);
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
    perform hulp_ofertas.registrar(s,'rechazar_oferta','entrantes',p_actor,p_idempotencia);
    perform hulp_ofertas.cambiar(s,'abierta',null,'rechazo',p_actor);
    return jsonb_build_object('repetido',false,'estado_actual','entrantes');
  end if;
  if not hulp_ofertas.esta_disponible(p_publicacion,p_actor) then
    raise exception using errcode='42501',message='La oferta ya no está disponible para este proveedor.';
  end if;
  perform set_config('hulp_sprint4.aceptar',p_id::text,true);
  v_resultado:=public.solicitud_transicion_v1(p_actor,p_id,'aceptar',p_idempotencia);
  perform set_config('hulp_sprint4.aceptar',v_previo,true);
  update hulp_ofertas.publicaciones set cerrada_en=clock_timestamp() where id=p_publicacion;
  update public.solicitudes_servicio set revision_asignacion=null where id=p_id;
  return v_resultado;
end $function$;

-- El cron actual sigue ejecutando este procesador y el de marcadores cada minuto.
create or replace function hulp_ofertas.procesar_vencimientos()
returns void
language plpgsql
set search_path to ''
as $function$
declare
  s public.solicitudes_servicio;
  p hulp_ofertas.publicaciones;
  v_ahora timestamptz := clock_timestamp();
  v_hoy date := (v_ahora at time zone 'America/Bogota')::date;
  v_publicacion uuid;
begin
  for s in
    select ss.*
    from public.solicitudes_servicio ss
    join hulp_ofertas.publicaciones pp on pp.id=ss.publicacion_id and pp.cerrada_en is null
    where ss.estado='entrantes' and (
      pp.vence_en<=v_ahora
      or pp.programada_para<=v_ahora
      or (pp.tipo='directa' and ss.fecha<=v_hoy+1
        and hulp_ofertas.reapertura_directa_en(ss.fecha,pp.creada_en)<=v_ahora)
      or (ss.fecha<=v_hoy and ss.revision_asignacion is null)
    )
    order by pp.vence_en for update of ss skip locked
  loop
    select * into p from hulp_ofertas.publicaciones where id=s.publicacion_id;
    if not found or p.cerrada_en is not null then continue; end if;
    if p.vence_en<=clock_timestamp() then
      perform hulp_ofertas.registrar(s,'vencer_oferta','entrantes',null,gen_random_uuid());
      update hulp_ofertas.publicaciones set cerrada_en=clock_timestamp() where id=p.id;
      update public.solicitudes_servicio set revision_asignacion='Venció sin aceptación' where id=s.id;
    elsif p.programada_para<=v_ahora then
      -- La nueva publicación tiene reloj de avisos propio y cambia el ID visible en Realtime.
      v_publicacion:=hulp_ofertas.cambiar(s,'abierta',null,'publicacion_programada',p.excluido_id);
      s.publicacion_id:=v_publicacion;
      perform hulp_ofertas.registrar(s,'publicar_oferta','entrantes',null,gen_random_uuid(),
        jsonb_build_object('tipo','abierta','programada_para',p.programada_para));
    elsif p.tipo='directa' and hulp_ofertas.reapertura_directa_en(s.fecha,p.creada_en)<=v_ahora then
      perform hulp_ofertas.registrar(s,'reabrir_corte_directa','entrantes',null,gen_random_uuid(),
        jsonb_build_object('corte',hulp_ofertas.reapertura_directa_en(s.fecha,p.creada_en)));
      perform hulp_ofertas.cambiar(s,'abierta',null,'corte_directa');
    elsif s.revision_asignacion is null then
      update public.solicitudes_servicio set revision_asignacion='Servicio del día pendiente' where id=s.id;
    end if;
  end loop;
end
$function$;

CREATE OR REPLACE FUNCTION hulp_ofertas.agenda_inicio_ciclo(p_s public.solicitudes_servicio)
 RETURNS timestamp with time zone
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select greatest(
    '-infinity'::timestamptz,
    (select p.creada_en from hulp_ofertas.publicaciones p where p.id = p_s.publicacion_id),
    (select max(e.ocurrido_en)
       from public.solicitud_estado_eventos e
       where e.solicitud_id = p_s.id
         and e.accion in ('cancelar_proveedor', 'reemplazar_proveedor', 'reabrir_medianoche', 'reabrir_corte_directa', 'vencer_oferta')),
    case when p_s.estado not in ('cancelada', 'canceladas') then p_s.fecha_cancelacion end
  );
$function$;

CREATE OR REPLACE FUNCTION hulp_ofertas.agenda_ciclos(p_s public.solicitudes_servicio)
 RETURNS TABLE(ciclo text, publicacion_id uuid, proveedor_id uuid, inicio_ciclo timestamp with time zone, fin_ciclo timestamp with time zone, vigente boolean)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with limites as (
    select e.ocurrido_en as instante
    from public.solicitud_estado_eventos e
    where e.solicitud_id = p_s.id
      and e.accion in ('cancelar_proveedor', 'reemplazar_proveedor', 'reabrir_medianoche', 'reabrir_corte_directa', 'vencer_oferta')
    union
    select p_s.fecha_cancelacion where p_s.fecha_cancelacion is not null
  ),
  actual as (
    select p_s.publicacion_id as publicacion, p_s.profesional_id as proveedor,
           hulp_ofertas.agenda_inicio_ciclo(p_s) as desde,
           'infinity'::timestamptz as hasta, true as activo
  ),
  anteriores as (
    select distinct e.publicacion_id, e.actor_id,
      greatest('-infinity'::timestamptz, p.creada_en,
        (select max(l.instante) from limites l where l.instante <= e.ocurrido_en)),
      coalesce((select min(l.instante) from limites l where l.instante > e.ocurrido_en),
        'infinity'::timestamptz), false
    from public.solicitud_estado_eventos e
    left join hulp_ofertas.publicaciones p on p.id = e.publicacion_id
    cross join actual a
    where e.solicitud_id = p_s.id and e.actor_id is not null
      and e.accion in ('aceptar', 'en_camino', 'empece', 'termine')
      and (e.publicacion_id is distinct from a.publicacion or e.actor_id is distinct from a.proveedor
        or e.ocurrido_en < a.desde)
  )
  select hulp_ofertas.agenda_clave_ciclo(a.publicacion, a.proveedor, a.desde),
         a.publicacion, a.proveedor, a.desde, a.hasta, a.activo
  from (select * from actual union all select * from anteriores) a;
$function$;
