create or replace view public.vw_lista_usuarios_con_servicios as
select
  u.id,
  u.nombres,
  u.apellidos,
  u.tipo_documento,
  u.numero_documento,
  u.pais,
  u.codigo_pais,
  u.telefono,
  u.correo_electronico,
  u.direccion,
  u.foto_perfil_url,
  u.rol,
  u.fecha_registro,
  u.anios_experiencia,
  u.registro_tributario,
  u.verificado,
  u.disponibilidad,
  u.id_usuario,
  u.cedula,
  u.cuenta_bancaria,
  u.contrato,
  u.ciudad,
  u.suscripcion_id,
  u.redes_sociales,
  (
    select count(*)
    from public.solicitudes_servicio s
    where s.usuario_id = u.id
  ) as total_servicios,
  (
    select count(*)
    from public.solicitudes_servicio s
    where s.usuario_id = u.id
      and lower(s.estado) = 'finalizadas'
  ) as total_servicios_finalizados,
  u.usuario_externo
from public.usuarios u;

notify pgrst, 'reload schema';
