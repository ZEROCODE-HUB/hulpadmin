-- La duración se guarda por solicitud para que cambiar el catálogo no altere la agenda.
create table hulp_ofertas.duraciones_solicitud (
  solicitud_id uuid primary key references public.solicitudes_servicio(id) on delete cascade,
  minutos integer check (minutos > 0)
);
alter table hulp_ofertas.duraciones_solicitud enable row level security;

create function hulp_ofertas.minutos_catalogo(p_servicio uuid)
returns integer
language plpgsql stable set search_path to ''
as $$
declare
  s public.servicios;
  valor text;
  partes text[];
  desde_tiempo numeric;
  desde_nombre numeric;
begin
  select * into s from public.servicios where id=p_servicio;
  valor := replace(lower(trim(s.tiempo)), ',', '.');
  partes := regexp_match(valor, '^([0-9]{1,3}):([0-5][0-9])$');
  if partes is not null then
    desde_tiempo := partes[1]::numeric * 60 + partes[2]::numeric;
  else
    partes := regexp_match(valor, '^([0-9]{1,3}(?:[.][0-9]{1,3})?|[.][0-9]{1,3})\s*(h|hrs?|horas?|minutos?|mins?)?$');
    if partes is not null then
      desde_tiempo := partes[1]::numeric *
        case when coalesce(partes[2], '') like 'min%' then 1 else 60 end;
    end if;
  end if;
  partes := regexp_match(lower(trim(s.nombre)), '(?:^|[^0-9])([0-9]{1,3})\s*(h|hrs?|horas?|minutos?|mins?)$');
  if partes is not null then
    desde_nombre := partes[1]::numeric * case when partes[2] like 'min%' then 1 else 60 end;
  end if;
  if desde_tiempo is not null and desde_nombre is not null and desde_tiempo <> desde_nombre then
    return null;
  end if;
  desde_tiempo := coalesce(desde_tiempo, desde_nombre);
  return case when desde_tiempo > 0 then ceil(desde_tiempo)::integer end;
end;
$$;

insert into hulp_ofertas.duraciones_solicitud(solicitud_id,minutos)
select s.id,hulp_ofertas.minutos_catalogo(s.servicio_id)
from public.solicitudes_servicio s
where s.estado in ('entrantes','aceptadas','iniciadas','en camino','en proceso');

create index solicitudes_reservas_por_profesional
  on public.solicitudes_servicio(profesional_id)
  where estado in ('entrantes','aceptadas','iniciadas','en camino','en proceso');

-- Una duración desconocida reserva el día civil de la cita para no deducir una jornada.
create function hulp_ofertas.franja_servicio(p_fecha date,p_hora time,p_minutos integer)
returns tstzrange
language sql immutable set search_path to ''
as $$
  select case when p_fecha is null or p_hora is null then null
    when p_minutos is null then
      tstzrange(hulp_ofertas.hora_servicio(p_fecha,time '00:00'),
        hulp_ofertas.hora_servicio(p_fecha+1,time '00:00'),'[)')
    else tstzrange(hulp_ofertas.hora_servicio(p_fecha,p_hora),
      hulp_ofertas.hora_servicio(p_fecha,p_hora)+make_interval(mins=>p_minutos),'[)')
    end
$$;

create function hulp_ofertas.bloquear_agenda(p_profesional uuid)
returns void
language sql volatile strict set search_path to ''
as $$
  select pg_advisory_xact_lock(hashtextextended('hulp.agenda:'||p_profesional::text,0))
$$;

create function hulp_ofertas.cruce_horario(
  p_profesional uuid,p_solicitud uuid,p_fecha date,p_hora time,p_minutos integer,
  p_publicacion uuid,p_ahora timestamptz,p_solo_aceptadas boolean default false
)
returns table (inicio timestamptz,fin timestamptz,duracion_desconocida boolean)
language sql stable set search_path to ''
as $$
  select lower(f.rango),upper(f.rango),d.minutos is null
  from public.solicitudes_servicio s
  left join hulp_ofertas.duraciones_solicitud d on d.solicitud_id=s.id
  left join hulp_ofertas.publicaciones p on p.id=s.publicacion_id
  left join hulp_ofertas.publicaciones actual on actual.id=p_publicacion
  cross join lateral (select hulp_ofertas.franja_servicio(s.fecha,s.hora,d.minutos) rango) f
  where s.profesional_id=p_profesional and s.id is distinct from p_solicitud
    and f.rango && hulp_ofertas.franja_servicio(p_fecha,p_hora,p_minutos)
    and (
      s.estado in ('aceptadas','iniciadas','en camino','en proceso')
      or (not p_solo_aceptadas and s.estado='entrantes' and p.tipo='directa'
        and p.destinatario_id=p_profesional and p.cerrada_en is null and p.vence_en>p_ahora
        and (hulp_ofertas.reapertura_directa_en(s.fecha,p.creada_en)<=p_ahora) is not true
        and (actual.tipo is distinct from 'directa' or (p.creada_en,p.id)<(actual.creada_en,actual.id)))
    )
  order by (s.estado<>'entrantes') desc, lower(f.rango),s.id
  limit 1
$$;

create function hulp_ofertas.guardar_duracion_solicitud()
returns trigger
language plpgsql security definer set search_path to ''
as $$
declare
  minutos_duracion integer;
begin
  if tg_op='INSERT' or new.servicio_id is distinct from old.servicio_id then
    insert into hulp_ofertas.duraciones_solicitud(solicitud_id,minutos)
    values(new.id,hulp_ofertas.minutos_catalogo(new.servicio_id))
    on conflict (solicitud_id) do update set minutos=excluded.minutos;
  end if;

  if tg_op='UPDATE' and new.profesional_id is not null
    and new.estado in ('aceptadas','iniciadas','en camino','en proceso')
    and (new.fecha,new.hora,new.servicio_id) is distinct from (old.fecha,old.hora,old.servicio_id)
    and current_setting('hulp_sprint4.cambio',true) is distinct from new.id::text
  then
    perform hulp_ofertas.bloquear_agenda(new.profesional_id);
    select minutos into minutos_duracion from hulp_ofertas.duraciones_solicitud where solicitud_id=new.id;
    if exists(select 1 from hulp_ofertas.cruce_horario(new.profesional_id,new.id,
        new.fecha,new.hora,minutos_duracion,null,clock_timestamp(),true)) then
      raise exception using errcode='PT409', message='El cambio de horario se cruza con otro servicio aceptado.';
    end if;
  end if;
  return new;
end;
$$;

create trigger aa_sprint8_duracion
after insert or update of servicio_id,fecha,hora on public.solicitudes_servicio
for each row execute function hulp_ofertas.guardar_duracion_solicitud();

revoke all on function hulp_ofertas.minutos_catalogo(uuid),
  hulp_ofertas.franja_servicio(date,time,integer), hulp_ofertas.bloquear_agenda(uuid),
  hulp_ofertas.cruce_horario(uuid,uuid,date,time,integer,uuid,timestamptz,boolean),
  hulp_ofertas.guardar_duracion_solicitud() from public, anon, authenticated;
grant execute on function hulp_ofertas.minutos_catalogo(uuid),
  hulp_ofertas.franja_servicio(date,time,integer), hulp_ofertas.bloquear_agenda(uuid),
  hulp_ofertas.cruce_horario(uuid,uuid,date,time,integer,uuid,timestamptz,boolean) to service_role;
grant select on hulp_ofertas.duraciones_solicitud to service_role;

CREATE FUNCTION hulp_ofertas.oferta_disponible_sin_horario(p_publicacion uuid, p_actor uuid)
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

revoke all on function hulp_ofertas.oferta_disponible_sin_horario(uuid,uuid) from public, anon, authenticated;
grant execute on function hulp_ofertas.oferta_disponible_sin_horario(uuid,uuid) to service_role;

create or replace function hulp_ofertas.esta_disponible(p_publicacion uuid,p_actor uuid)
returns boolean
language sql stable security definer set search_path to ''
as $$
  select hulp_ofertas.oferta_disponible_sin_horario(p_publicacion,p_actor)
    and not exists (
      select 1 from hulp_ofertas.publicaciones p
      join public.solicitudes_servicio s on s.id=p.solicitud_id
      left join hulp_ofertas.duraciones_solicitud d on d.solicitud_id=s.id
      cross join lateral hulp_ofertas.cruce_horario(
        p_actor,s.id,s.fecha,s.hora,d.minutos,p.id,statement_timestamp()) conflicto
      where p.id=p_publicacion
    )
$$;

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
  if p_tipo='directa' and p_avisar then
    perform hulp_ofertas.bloquear_agenda(p_s.profesional_id);
  end if;
  if p_tipo='abierta' and p_avisar and p_motivo<>'rechazo' then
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
    or (s.estado<>'entrantes' and not (
      (p_tipo='directa' and p_profesional is distinct from s.profesional_id)
      or (p_tipo='abierta' and s.estado in ('aceptadas','iniciadas'))
    )) then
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
  v_minutos integer;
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
  return v_resultado;
end $function$;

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
      and hulp_ofertas.esta_disponible(p.id,a.proveedor_id)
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

create function public.solicitud_cruces_admin_v1(
  p_profesional uuid,p_solicitud uuid,p_ocurrencias jsonb
)
returns table (inicio timestamptz,fin timestamptz,duracion_desconocida boolean)
language plpgsql stable security definer set search_path to ''
as $$
begin
  if not exists(select 1 from public.usuarios where id=auth.uid() and rol='administrador') then
    raise exception using errcode='42501',message='Solo Admin puede consultar cruces.';
  end if;
  if jsonb_typeof(p_ocurrencias) is distinct from 'array' or jsonb_array_length(p_ocurrencias) > 20 then
    raise exception using errcode='22023',message='Fechas de la consulta inválidas.';
  end if;
  return query
    select distinct cruce.inicio,cruce.fin,cruce.duracion_desconocida
    from jsonb_to_recordset(p_ocurrencias) as f(fecha date,hora time,servicio_id uuid)
    left join public.solicitudes_servicio s on s.id=p_solicitud and s.servicio_id=f.servicio_id
    left join hulp_ofertas.duraciones_solicitud d on d.solicitud_id=s.id
    cross join lateral hulp_ofertas.cruce_horario(p_profesional,p_solicitud,f.fecha,f.hora,
      case when d.solicitud_id is not null then d.minutos else hulp_ofertas.minutos_catalogo(f.servicio_id) end,
      null,statement_timestamp()) cruce
    order by cruce.inicio,cruce.fin;
end;
$$;

revoke all on function public.solicitud_cruces_admin_v1(uuid,uuid,jsonb) from public, anon, authenticated;
grant execute on function public.solicitud_cruces_admin_v1(uuid,uuid,jsonb) to authenticated;

create function hulp_ofertas.resumen_asignacion_admin(p_solicitud uuid,p_publicacion uuid)
returns jsonb
language sql stable security definer set search_path to ''
as $$
  select jsonb_strip_nulls(jsonb_build_object('programada_para',p.programada_para,
    'rechazado_en',r.ocurrido_en,'rechazado_por',r.nombre))
  from hulp_ofertas.publicaciones p
  left join lateral (
    select e.ocurrido_en,
      coalesce(nullif(e.detalles->>'nombre',''),nullif(trim(concat_ws(' ',u.nombres,u.apellidos)),''),'Proveedor') nombre
    from public.solicitud_estado_eventos e
    left join public.usuarios u on u.id=e.actor_id
    where p.motivo='rechazo' and e.solicitud_id=p.solicitud_id and e.accion='rechazar_oferta'
      and e.ocurrido_en<=p.creada_en
    order by e.ocurrido_en desc limit 1
  ) r on true
  where p.id=p_publicacion and p.solicitud_id=p_solicitud
    and (auth.role()='service_role' or exists (
      select 1 from public.usuarios operador where operador.id=auth.uid() and operador.rol='administrador'))
$$;

revoke all on function hulp_ofertas.resumen_asignacion_admin(uuid,uuid) from public, anon, authenticated;
grant execute on function hulp_ofertas.resumen_asignacion_admin(uuid,uuid) to authenticated, service_role;

create or replace view public.vw_solicitudes_servicios_completa as
 SELECT v.solicitud_id,
    v.ticket,
    v.usuario_id,
    v.solicitud_descripcion,
    v.informacion_adicional,
    v.ubicacion,
    v.fecha,
    v.hora,
    v.precio_solicitud,
    v.precio_base,
    v.precio_adicionales,
    v.precio_total,
    v.precio_calculado,
    v.estado_solicitud,
    v.estado_pago,
    v.solicitud_creada_en,
    v.cliente_id_usuario,
    v.cliente_nombres,
    v.cliente_apellidos,
    v.cliente_nombre_completo,
    v.cliente_telefono,
    v.cliente_correo,
    v.cliente_direccion,
    v.cliente_foto_perfil,
    v.servicio_id,
    v.servicio_nombre,
    v.servicio_descripcion,
    v.servicio_precio_base,
    v.servicio_estado,
    v.servicio_informacion_relevante,
    v.servicio_fotos,
    v.servicio_items,
    v.profesional_id,
    v.proveedor_id_usuario,
    v.proveedor_nombres,
    v.proveedor_apellidos,
    v.proveedor_nombre_completo,
    v.proveedor_telefono,
    v.proveedor_correo,
    v.proveedor_direccion,
    v.proveedor_foto_perfil,
    v.proveedor_experiencia,
    v.proveedor_registro_tributario,
    v.proveedor_verificado,
    v.proveedor_disponible,
    v.subcategoria_id,
    v.subcategoria_nombre,
    v.subcategoria_descripcion,
    v.categoria_id,
    v.categoria_nombre,
    v.categoria_imagen,
    v.puntuacion,
    v.proveedor_calificacion_promedio,
    v.proveedor_total_resenas,
    v.proveedor_servicios_completados,
    v.solicitud_ciudad,
    v.latitud,
    v.longitud,
    v.direccion_usuario_id,
    v.finanzas_version,
    v.finanzas_revision,
    v.finanzas_calculadas_en,
    v.notas_cliente,
    v.motivo_precio_pagado,
    v.adelanto_proveedor,
    v.adelanto_motivo,
    v.aplica_wompi,
    v.aplica_ajuste_iva,
    v.requiere_fe,
    v.materiales_total,
    v.pago_proveedor,
    v.saldo_transferir,
    v.comision_base,
    v.ajuste_iva_valor,
    v.comision_hulp_iva,
    v.comision_neta_hulp,
    v.iva_valor,
    v.comision_efectiva,
    v.wompi_valor,
    v.total_cliente,
    v.tipo_asignacion,
    v.publicacion_id,
    v.revision_asignacion,
    v.perfil_enviado_en,
    v.perfil_pendiente,
    v.proveedor_cancelacion,
    v.cancelacion_proveedor_en,
    v.ciudad_id,
    v.whatsapp_confirmado,
    v.facturado_en,
    s.tipo AS solicitud_origen,
    s.forma_pago AS solicitud_forma_pago,
    (EXISTS ( SELECT 1
           FROM transacciones t
          WHERE t.solicitud_id = s.id AND upper(t.proveedor_pago::text) = 'QR'::text AND upper(t.metodo_pago) = 'QR'::text)) AS pago_qr_registrado,
    hulp_ofertas.resumen_asignacion_admin(s.id,s.publicacion_id) as asignacion_admin
   FROM ( SELECT v_1.solicitud_id,
            v_1.ticket,
            v_1.usuario_id,
            v_1.solicitud_descripcion,
            v_1.informacion_adicional,
            v_1.ubicacion,
            v_1.fecha,
            v_1.hora,
            v_1.precio_solicitud,
            v_1.precio_base,
            v_1.precio_adicionales,
            v_1.precio_total,
            v_1.precio_calculado,
            v_1.estado_solicitud,
            v_1.estado_pago,
            v_1.solicitud_creada_en,
            v_1.cliente_id_usuario,
            v_1.cliente_nombres,
            v_1.cliente_apellidos,
            v_1.cliente_nombre_completo,
            v_1.cliente_telefono,
            v_1.cliente_correo,
            v_1.cliente_direccion,
            v_1.cliente_foto_perfil,
            v_1.servicio_id,
            v_1.servicio_nombre,
            v_1.servicio_descripcion,
            v_1.servicio_precio_base,
            v_1.servicio_estado,
            v_1.servicio_informacion_relevante,
            v_1.servicio_fotos,
            v_1.servicio_items,
            v_1.profesional_id,
            v_1.proveedor_id_usuario,
            v_1.proveedor_nombres,
            v_1.proveedor_apellidos,
            v_1.proveedor_nombre_completo,
            v_1.proveedor_telefono,
            v_1.proveedor_correo,
            v_1.proveedor_direccion,
            v_1.proveedor_foto_perfil,
            v_1.proveedor_experiencia,
            v_1.proveedor_registro_tributario,
            v_1.proveedor_verificado,
            v_1.proveedor_disponible,
            v_1.subcategoria_id,
            v_1.subcategoria_nombre,
            v_1.subcategoria_descripcion,
            v_1.categoria_id,
            v_1.categoria_nombre,
            v_1.categoria_imagen,
            v_1.puntuacion,
            v_1.proveedor_calificacion_promedio,
            v_1.proveedor_total_resenas,
            v_1.proveedor_servicios_completados,
            v_1.solicitud_ciudad,
            v_1.latitud,
            v_1.longitud,
            v_1.direccion_usuario_id,
            v_1.finanzas_version,
            v_1.finanzas_revision,
            v_1.finanzas_calculadas_en,
            v_1.notas_cliente,
            v_1.motivo_precio_pagado,
            v_1.adelanto_proveedor,
            v_1.adelanto_motivo,
            v_1.aplica_wompi,
            v_1.aplica_ajuste_iva,
            v_1.requiere_fe,
            v_1.materiales_total,
            v_1.pago_proveedor,
            v_1.saldo_transferir,
            v_1.comision_base,
            v_1.ajuste_iva_valor,
            v_1.comision_hulp_iva,
            v_1.comision_neta_hulp,
            v_1.iva_valor,
            v_1.comision_efectiva,
            v_1.wompi_valor,
            v_1.total_cliente,
            v_1.tipo_asignacion,
            v_1.publicacion_id,
            v_1.revision_asignacion,
            v_1.perfil_enviado_en,
            v_1.perfil_pendiente,
            v_1.proveedor_cancelacion,
            v_1.cancelacion_proveedor_en,
            v_1.ciudad_id,
            v_1.whatsapp_confirmado,
                CASE
                    WHEN CURRENT_USER = 'service_role'::name OR ( SELECT (EXISTS ( SELECT 1
                               FROM usuarios u
                              WHERE u.id = (( SELECT auth.uid() AS uid)) AND u.rol = 'administrador'::text)) AS "exists") THEN f.facturado_en
                    ELSE NULL::timestamp with time zone
                END AS facturado_en
           FROM ( SELECT v_1_1.solicitud_id,
                    v_1_1.ticket,
                    v_1_1.usuario_id,
                    v_1_1.solicitud_descripcion,
                    v_1_1.informacion_adicional,
                    v_1_1.ubicacion,
                    v_1_1.fecha,
                    v_1_1.hora,
                    v_1_1.precio_solicitud,
                    v_1_1.precio_base,
                    v_1_1.precio_adicionales,
                    v_1_1.precio_total,
                    v_1_1.precio_calculado,
                    v_1_1.estado_solicitud,
                    v_1_1.estado_pago,
                    v_1_1.solicitud_creada_en,
                    v_1_1.cliente_id_usuario,
                    v_1_1.cliente_nombres,
                    v_1_1.cliente_apellidos,
                    v_1_1.cliente_nombre_completo,
                    v_1_1.cliente_telefono,
                    v_1_1.cliente_correo,
                    v_1_1.cliente_direccion,
                    v_1_1.cliente_foto_perfil,
                    v_1_1.servicio_id,
                    v_1_1.servicio_nombre,
                    v_1_1.servicio_descripcion,
                    v_1_1.servicio_precio_base,
                    v_1_1.servicio_estado,
                    v_1_1.servicio_informacion_relevante,
                    v_1_1.servicio_fotos,
                    v_1_1.servicio_items,
                    v_1_1.profesional_id,
                    v_1_1.proveedor_id_usuario,
                    v_1_1.proveedor_nombres,
                    v_1_1.proveedor_apellidos,
                    v_1_1.proveedor_nombre_completo,
                    v_1_1.proveedor_telefono,
                    v_1_1.proveedor_correo,
                    v_1_1.proveedor_direccion,
                    v_1_1.proveedor_foto_perfil,
                    v_1_1.proveedor_experiencia,
                    v_1_1.proveedor_registro_tributario,
                    v_1_1.proveedor_verificado,
                    v_1_1.proveedor_disponible,
                    v_1_1.subcategoria_id,
                    v_1_1.subcategoria_nombre,
                    v_1_1.subcategoria_descripcion,
                    v_1_1.categoria_id,
                    v_1_1.categoria_nombre,
                    v_1_1.categoria_imagen,
                    v_1_1.puntuacion,
                    v_1_1.proveedor_calificacion_promedio,
                    v_1_1.proveedor_total_resenas,
                    v_1_1.proveedor_servicios_completados,
                    v_1_1.solicitud_ciudad,
                    v_1_1.latitud,
                    v_1_1.longitud,
                    v_1_1.direccion_usuario_id,
                    v_1_1.finanzas_version,
                    v_1_1.finanzas_revision,
                    v_1_1.finanzas_calculadas_en,
                    v_1_1.notas_cliente,
                    v_1_1.motivo_precio_pagado,
                    v_1_1.adelanto_proveedor,
                    v_1_1.adelanto_motivo,
                    v_1_1.aplica_wompi,
                    v_1_1.aplica_ajuste_iva,
                    v_1_1.requiere_fe,
                    v_1_1.materiales_total,
                    v_1_1.pago_proveedor,
                    v_1_1.saldo_transferir,
                    v_1_1.comision_base,
                    v_1_1.ajuste_iva_valor,
                    v_1_1.comision_hulp_iva,
                    v_1_1.comision_neta_hulp,
                    v_1_1.iva_valor,
                    v_1_1.comision_efectiva,
                    v_1_1.wompi_valor,
                    v_1_1.total_cliente,
                    v_1_1.tipo_asignacion,
                    v_1_1.publicacion_id,
                    v_1_1.revision_asignacion,
                    v_1_1.perfil_enviado_en,
                    v_1_1.perfil_pendiente,
                    v_1_1.proveedor_cancelacion,
                    v_1_1.cancelacion_proveedor_en,
                    v_1_1.ciudad_id,
                        CASE
                            WHEN CURRENT_USER = 'service_role'::name OR ( SELECT (EXISTS ( SELECT 1
                                       FROM usuarios u
                                      WHERE u.id = (( SELECT auth.uid() AS uid)) AND u.rol = 'administrador'::text)) AS "exists") THEN ( SELECT c.solicitud_id IS NOT NULL
                               FROM solicitudes_servicio s_1
                                 LEFT JOIN solicitud_confirmaciones_whatsapp c ON c.solicitud_id = s_1.id
                              WHERE s_1.id = v_1_1.solicitud_id AND s_1.tipo = 'app'::text AND (s_1.forma_pago = 'directo'::text OR c.solicitud_id IS NOT NULL))
                            ELSE NULL::boolean
                        END AS whatsapp_confirmado
                   FROM ( SELECT v_1_1_1.solicitud_id,
                            v_1_1_1.ticket,
                            v_1_1_1.usuario_id,
                            v_1_1_1.solicitud_descripcion,
                            v_1_1_1.informacion_adicional,
                            v_1_1_1.ubicacion,
                            v_1_1_1.fecha,
                            v_1_1_1.hora,
                            v_1_1_1.precio_solicitud,
                            v_1_1_1.precio_base,
                            v_1_1_1.precio_adicionales,
                            v_1_1_1.precio_total,
                            v_1_1_1.precio_calculado,
                            v_1_1_1.estado_solicitud,
                            v_1_1_1.estado_pago,
                            v_1_1_1.solicitud_creada_en,
                            v_1_1_1.cliente_id_usuario,
                            v_1_1_1.cliente_nombres,
                            v_1_1_1.cliente_apellidos,
                            v_1_1_1.cliente_nombre_completo,
                            v_1_1_1.cliente_telefono,
                            v_1_1_1.cliente_correo,
                            v_1_1_1.cliente_direccion,
                            v_1_1_1.cliente_foto_perfil,
                            v_1_1_1.servicio_id,
                            v_1_1_1.servicio_nombre,
                            v_1_1_1.servicio_descripcion,
                            v_1_1_1.servicio_precio_base,
                            v_1_1_1.servicio_estado,
                            v_1_1_1.servicio_informacion_relevante,
                            v_1_1_1.servicio_fotos,
                            v_1_1_1.servicio_items,
                            v_1_1_1.profesional_id,
                            v_1_1_1.proveedor_id_usuario,
                            v_1_1_1.proveedor_nombres,
                            v_1_1_1.proveedor_apellidos,
                            v_1_1_1.proveedor_nombre_completo,
                            v_1_1_1.proveedor_telefono,
                            v_1_1_1.proveedor_correo,
                            v_1_1_1.proveedor_direccion,
                            v_1_1_1.proveedor_foto_perfil,
                            v_1_1_1.proveedor_experiencia,
                            v_1_1_1.proveedor_registro_tributario,
                            v_1_1_1.proveedor_verificado,
                            v_1_1_1.proveedor_disponible,
                            v_1_1_1.subcategoria_id,
                            v_1_1_1.subcategoria_nombre,
                            v_1_1_1.subcategoria_descripcion,
                            v_1_1_1.categoria_id,
                            v_1_1_1.categoria_nombre,
                            v_1_1_1.categoria_imagen,
                            v_1_1_1.puntuacion,
                            v_1_1_1.proveedor_calificacion_promedio,
                            v_1_1_1.proveedor_total_resenas,
                            v_1_1_1.proveedor_servicios_completados,
                            v_1_1_1.solicitud_ciudad,
                            v_1_1_1.latitud,
                            v_1_1_1.longitud,
                            v_1_1_1.direccion_usuario_id,
                            v_1_1_1.finanzas_version,
                            v_1_1_1.finanzas_revision,
                            v_1_1_1.finanzas_calculadas_en,
                            v_1_1_1.notas_cliente,
                            v_1_1_1.motivo_precio_pagado,
                            v_1_1_1.adelanto_proveedor,
                            v_1_1_1.adelanto_motivo,
                            v_1_1_1.aplica_wompi,
                            v_1_1_1.aplica_ajuste_iva,
                            v_1_1_1.requiere_fe,
                            v_1_1_1.materiales_total,
                            v_1_1_1.pago_proveedor,
                            v_1_1_1.saldo_transferir,
                            v_1_1_1.comision_base,
                            v_1_1_1.ajuste_iva_valor,
                            v_1_1_1.comision_hulp_iva,
                            v_1_1_1.comision_neta_hulp,
                            v_1_1_1.iva_valor,
                            v_1_1_1.comision_efectiva,
                            v_1_1_1.wompi_valor,
                            v_1_1_1.total_cliente,
                            meta.tipo_asignacion,
                            meta.publicacion_id,
                            meta.revision_asignacion,
                            meta.perfil_enviado_en,
                            meta.perfil_pendiente,
                            meta.proveedor_cancelacion,
                            meta.cancelacion_proveedor_en,
                            meta.ciudad_id
                           FROM ( SELECT ss.id AS solicitud_id,
                                    ss.ticket,
                                    ss.usuario_id,
                                    ss.descripcion AS solicitud_descripcion,
CASE
 WHEN (CURRENT_USER = ANY (ARRAY['postgres'::name, 'service_role'::name])) OR (EXISTS ( SELECT 1
    FROM usuarios operador
   WHERE operador.id = auth.uid() AND operador.rol = 'administrador'::text)) THEN ss.informacion_adicional
 ELSE NULL::text
END AS informacion_adicional,
                                    ss.ubicacion,
                                    ss.fecha,
                                    ss.hora,
                                    ss.precio AS precio_solicitud,
                                    ss.precio_base,
                                    ss.precio_adicionales,
CASE
 WHEN ss.finanzas_version IS NULL THEN COALESCE(ss.precio_base, ss.precio, 0::numeric) + COALESCE(ss.precio_adicionales, 0::numeric)
 WHEN ss.finanzas_version = 1 THEN ss.total_cliente
 ELSE NULL::numeric
END AS precio_total,
CASE
 WHEN ss.finanzas_version IS NULL THEN COALESCE(ss.precio_base, ss.precio, s_1.precio, 0::numeric) + COALESCE(ss.precio_adicionales, 0::numeric)
 WHEN ss.finanzas_version = 1 THEN ss.total_cliente
 ELSE NULL::numeric
END AS precio_calculado,
                                    ss.estado AS estado_solicitud,
                                    ss.estado_pago,
                                    ss.creado_en AS solicitud_creada_en,
                                    u_cliente.id_usuario AS cliente_id_usuario,
                                    u_cliente.nombres AS cliente_nombres,
                                    u_cliente.apellidos AS cliente_apellidos,
                                    concat(u_cliente.nombres, ' ', u_cliente.apellidos) AS cliente_nombre_completo,
                                    u_cliente.telefono AS cliente_telefono,
                                    u_cliente.correo_electronico AS cliente_correo,
                                    u_cliente.direccion AS cliente_direccion,
                                    u_cliente.foto_perfil_url AS cliente_foto_perfil,
                                    ss.servicio_id,
                                    COALESCE(s_1.nombre, ss.servicio_nombre) AS servicio_nombre,
                                    s_1.descripcion AS servicio_descripcion,
                                    s_1.precio AS servicio_precio_base,
                                    s_1.estado AS servicio_estado,
                                    s_1.informacion_relevante AS servicio_informacion_relevante,
                                    s_1.fotos AS servicio_fotos,
                                    s_1.items AS servicio_items,
                                    ss.profesional_id,
                                    u_proveedor.id_usuario AS proveedor_id_usuario,
                                    u_proveedor.nombres AS proveedor_nombres,
                                    u_proveedor.apellidos AS proveedor_apellidos,
                                    concat(u_proveedor.nombres, ' ', u_proveedor.apellidos) AS proveedor_nombre_completo,
                                    u_proveedor.telefono AS proveedor_telefono,
                                    u_proveedor.correo_electronico AS proveedor_correo,
                                    u_proveedor.direccion AS proveedor_direccion,
                                    u_proveedor.foto_perfil_url AS proveedor_foto_perfil,
                                    u_proveedor.anios_experiencia AS proveedor_experiencia,
                                    u_proveedor.registro_tributario AS proveedor_registro_tributario,
                                    u_proveedor.verificado AS proveedor_verificado,
                                    u_proveedor.disponibilidad AS proveedor_disponible,
                                    sub.id AS subcategoria_id,
                                    sub.nombre AS subcategoria_nombre,
                                    sub.descripcion AS subcategoria_descripcion,
                                    cat.id AS categoria_id,
                                    cat.nombre AS categoria_nombre,
                                    cat.imagen_url AS categoria_imagen,
                                    r_solicitud.calificacion AS puntuacion,
                                    ( SELECT avg(r.calificacion) AS avg
   FROM resenas r
  WHERE r.proveedor_id = ss.profesional_id) AS proveedor_calificacion_promedio,
                                    ( SELECT count(*) AS count
   FROM resenas r
  WHERE r.proveedor_id = ss.profesional_id) AS proveedor_total_resenas,
                                    ( SELECT count(*) AS count
   FROM solicitudes_servicio ss2
  WHERE ss2.profesional_id = ss.profesional_id AND ss2.estado = 'completado'::text) AS proveedor_servicios_completados,
                                    c.nombre AS solicitud_ciudad,
                                    ss.latitud,
                                    ss.longitud,
                                    ss.direccion_usuario_id,
                                    ss.finanzas_version,
                                    ss.finanzas_revision,
                                    ss.finanzas_calculadas_en,
CASE
 WHEN (CURRENT_USER = ANY (ARRAY['postgres'::name, 'service_role'::name])) OR ss.usuario_id = auth.uid() OR (EXISTS ( SELECT 1
    FROM usuarios operador
   WHERE operador.id = auth.uid() AND operador.rol = 'administrador'::text)) THEN ss.notas_cliente
 ELSE NULL::text
END AS notas_cliente,
                                    ss.motivo_precio_pagado,
                                    ss.adelanto_proveedor,
                                    ss.adelanto_motivo,
                                    ss.aplica_wompi,
                                    ss.aplica_ajuste_iva,
                                    ss.requiere_fe,
                                    ss.materiales_total,
                                    ss.pago_proveedor,
                                    ss.saldo_transferir,
                                    ss.comision_base,
                                    ss.ajuste_iva_valor,
                                    ss.comision_hulp_iva,
                                    ss.comision_neta_hulp,
                                    ss.iva_valor,
                                    ss.comision_efectiva,
                                    ss.wompi_valor,
                                    ss.total_cliente
                                   FROM solicitudes_servicio ss
                                     LEFT JOIN usuarios u_cliente ON ss.usuario_id = u_cliente.id
                                     LEFT JOIN usuarios u_proveedor ON ss.profesional_id = u_proveedor.id
                                     LEFT JOIN servicios s_1 ON ss.servicio_id = s_1.id
                                     LEFT JOIN subcategorias sub ON s_1.subcategoria_id = sub.id
                                     LEFT JOIN categorias cat ON sub.categoria_id = cat.id
                                     LEFT JOIN resenas r_solicitud ON r_solicitud.solicitud_servicio_id = ss.id
                                     LEFT JOIN ciudades c ON c.id = ss.ciudad_id
                                  WHERE ss.servicio_id IS NOT NULL
                                  ORDER BY ss.creado_en DESC) v_1_1_1
                             JOIN solicitudes_servicio meta ON meta.id = v_1_1_1.solicitud_id
                          WHERE (CURRENT_USER = ANY (ARRAY['postgres'::name, 'service_role'::name])) OR puede_leer_solicitud_sprint4(v_1_1_1.solicitud_id)) v_1_1) v_1
             LEFT JOIN solicitud_facturacion f ON f.solicitud_id = v_1.solicitud_id) v
     LEFT JOIN solicitudes_servicio s ON s.id = v.solicitud_id;
