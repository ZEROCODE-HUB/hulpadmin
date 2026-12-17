create function public.solicitud_perfil_cliente_v1(
  p_cliente uuid,
  p_solicitud uuid,
  p_profesional uuid
) returns jsonb
language sql stable set search_path = ''
as $$
  select jsonb_build_object(
    'nombre', coalesce(nullif(btrim(concat_ws(' ', u.nombres, u.apellidos)), ''), 'Profesional'),
    'foto', nullif(btrim(u.foto_perfil_url), ''),
    'verificada', coalesce(u.verificado = 'verificado', false),
    'calificacion', r.promedio,
    'resenas', r.cantidad,
    'experiencia', u.anios_experiencia,
    'completados', (
      select count(*)
      from public.solicitudes_servicio hechas
      where hechas.profesional_id = u.id and hechas.estado = 'finalizadas'
    )
  )
  from public.solicitudes_servicio s
  join public.usuarios u on u.id = s.profesional_id and u.rol = 'proveedor'
  cross join lateral (
    select round(avg(c.puntaje), 1) as promedio, count(*) as cantidad
    from public.calificaciones c
    where c.proveedor_id = u.id
  ) r
  where s.id = p_solicitud
    and s.usuario_id = p_cliente
    and s.profesional_id = p_profesional
    and s.perfil_enviado_en is not null
    and s.tipo_asignacion is distinct from 'sin_asignar'
$$;

revoke all on function public.solicitud_perfil_cliente_v1(uuid, uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.solicitud_perfil_cliente_v1(uuid, uuid, uuid)
  to service_role;
