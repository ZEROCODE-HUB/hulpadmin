-- El motivo de los cambios manuales de marcadores es opcional.
create or replace function public.solicitud_guardar_marcador_admin_v1(
  p_actor uuid, p_id uuid, p_marcador text, p_activo boolean, p_motivo text,
  p_version integer, p_idempotencia uuid
) returns jsonb language plpgsql set search_path = '' as $$
declare
  s public.solicitudes_servicio%rowtype;
  m public.solicitud_marcadores%rowtype;
  e public.solicitud_marcador_eventos%rowtype;
  motivo text := nullif(regexp_replace(p_motivo, '^[[:space:]]+|[[:space:]]+$', '', 'g'), '');
begin
  if not exists (select 1 from public.usuarios u where u.id = p_actor and u.rol = 'administrador') then
    raise exception using errcode = '42501', message = 'Solo un administrador puede cambiar marcadores.';
  end if;
  if p_marcador is null or p_marcador not in ('revision', 'cambio') or p_activo is null
    or p_version is null or p_version < 0 or p_idempotencia is null then
    raise exception using errcode = '22023', message = 'Datos de marcador inválidos.';
  end if;
  if char_length(motivo) > 500 then
    raise exception using errcode = '22023', message = 'El motivo debe tener hasta 500 caracteres.';
  end if;
  select * into s from public.solicitudes_servicio where id = p_id for update;
  if not found then raise exception using errcode = 'PT404', message = 'No se encontró la solicitud.'; end if;
  select * into e from public.solicitud_marcador_eventos
    where solicitud_id = p_id and idempotencia_id = p_idempotencia;
  if found then
    if (e.actor_id, e.marcador, e.activo_nuevo, e.motivo) is distinct from (p_actor, p_marcador, p_activo, motivo) then
      raise exception using errcode = 'PT409', message = 'La operación ya se usó para otro cambio.';
    end if;
  else
    select * into m from public.solicitud_marcadores where solicitud_id = p_id;
    if coalesce(m.version, 0) <> p_version then
      raise exception using errcode = 'PT409', message = 'Los marcadores cambiaron. Revisa la fila antes de volver a guardar.';
    end if;
    perform hulp_ofertas.guardar_marcador_sprint6(
      p_id, p_marcador, p_activo, 'manual', motivo, p_actor, s.publicacion_id, null, p_idempotencia);
  end if;
  select * into m from public.solicitud_marcadores where solicitud_id = p_id;
  return jsonb_build_object(
    'solicitud_id', p_id, 'revision_activa', coalesce(m.revision_activa, false),
    'cambio_activo', coalesce(m.cambio_activo, false), 'version', coalesce(m.version, 0));
end;
$$;
