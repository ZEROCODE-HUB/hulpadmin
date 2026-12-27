-- Nombre canónico compartido por Talento, Usuarios y Admin.
alter table public.usuarios add column nombre_completo text;

create function public.normalizar_nombre_completo(valor text)
returns text
language sql
immutable
set search_path = ''
as $$
  select nullif(btrim(regexp_replace(valor, '[[:space:]]+', ' ', 'g')), '');
$$;

update public.usuarios
set nombre_completo = public.normalizar_nombre_completo(concat_ws(' ', nombres, apellidos));

-- Los clientes publicados todavía pueden escribir las columnas históricas.
create function public.usuarios_sincronizar_nombre_completo()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if new.nombre_completo is not distinct from old.nombre_completo
      and (new.nombres is distinct from old.nombres
        or new.apellidos is distinct from old.apellidos) then
      new.nombre_completo := concat_ws(' ', new.nombres, new.apellidos);
    end if;
  elsif new.nombre_completo is null then
    new.nombre_completo := concat_ws(' ', new.nombres, new.apellidos);
  end if;

  new.nombre_completo := public.normalizar_nombre_completo(new.nombre_completo);
  return new;
end;
$$;

create trigger usuarios_sincronizar_nombre_completo
before insert or update of nombre_completo, nombres, apellidos on public.usuarios
for each row execute function public.usuarios_sincronizar_nombre_completo();

alter table public.usuarios
  add constraint usuarios_nombre_completo_valido
  check (nombre_completo is null or char_length(nombre_completo) between 1 and 200);

-- Mantiene las firmas y los permisos vigentes de vistas y funciones.

create or replace view public.vw_lista_usuarios_con_servicios as
SELECT u.id,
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
    ( SELECT count(*) AS count
           FROM solicitudes_servicio s
          WHERE (s.usuario_id = u.id)) AS total_servicios,
    ( SELECT count(*) AS count
           FROM solicitudes_servicio s
          WHERE ((s.usuario_id = u.id) AND (lower(s.estado) = 'finalizadas'::text))) AS total_servicios_finalizados,
    u.usuario_externo,
    coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos))) AS nombre_completo
   FROM usuarios u;

create or replace view public.vw_mensajes_chat_completo as
SELECT m.id AS mensaje_id,
    m.chat_id,
    m.tipo_mensaje,
    m.contenido,
    m.archivo_url,
    m.recibo_id,
    m.enviado_en,
    m.rol_remitente,
    u.nombres AS remitente_nombres,
    u.apellidos AS remitente_apellidos,
    u.foto_perfil_url AS remitente_foto,
    c.solicitud_id,
    s.ticket,
    s.servicio_nombre,
    r.titulo AS recibo_titulo,
    r.total AS recibo_total,
    r.estado AS recibo_estado,
    coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos))) AS remitente_nombre_completo
   FROM ((((mensajes_chat m
     JOIN usuarios u ON ((m.remitente_id = u.id)))
     JOIN chats_solicitud c ON ((m.chat_id = c.id)))
     JOIN solicitudes_servicio s ON ((c.solicitud_id = s.id)))
     LEFT JOIN recibos r ON ((m.recibo_id = r.id)))
  ORDER BY m.enviado_en;

create or replace view public.vw_metricas_proveedores as
WITH ingresos_semanales AS (
         SELECT solicitudes_servicio.profesional_id,
            date_trunc('week'::text, solicitudes_servicio.creado_en) AS semana,
            sum(
                CASE
                    WHEN (solicitudes_servicio.finanzas_version IS NULL) THEN solicitudes_servicio.precio
                    WHEN (solicitudes_servicio.finanzas_version = 1) THEN solicitudes_servicio.pago_proveedor
                    ELSE NULL::numeric
                END) AS ingresos_semana,
            count(*) AS servicios_semana
           FROM solicitudes_servicio
          WHERE (solicitudes_servicio.estado = 'finalizadas'::text)
          GROUP BY solicitudes_servicio.profesional_id, (date_trunc('week'::text, solicitudes_servicio.creado_en))
        ), ingresos_semana_actual AS (
         SELECT ingresos_semanales.profesional_id,
            COALESCE(sum(ingresos_semanales.ingresos_semana), (0)::numeric) AS ingresos_actuales,
            COALESCE(sum(ingresos_semanales.servicios_semana), (0)::numeric) AS servicios_actuales
           FROM ingresos_semanales
          WHERE (ingresos_semanales.semana = date_trunc('week'::text, (CURRENT_DATE)::timestamp with time zone))
          GROUP BY ingresos_semanales.profesional_id
        ), ingresos_semana_anterior AS (
         SELECT ingresos_semanales.profesional_id,
            COALESCE(sum(ingresos_semanales.ingresos_semana), (0)::numeric) AS ingresos_anteriores,
            COALESCE(sum(ingresos_semanales.servicios_semana), (0)::numeric) AS servicios_anteriores
           FROM ingresos_semanales
          WHERE (ingresos_semanales.semana = date_trunc('week'::text, (CURRENT_DATE - '7 days'::interval)))
          GROUP BY ingresos_semanales.profesional_id
        ), servicios_trimestrales AS (
         SELECT solicitudes_servicio.profesional_id,
            date_trunc('quarter'::text, solicitudes_servicio.creado_en) AS trimestre,
            count(*) AS servicios_trimestre
           FROM solicitudes_servicio
          WHERE (solicitudes_servicio.estado = 'finalizadas'::text)
          GROUP BY solicitudes_servicio.profesional_id, (date_trunc('quarter'::text, solicitudes_servicio.creado_en))
        ), servicios_trimestre_actual AS (
         SELECT servicios_trimestrales.profesional_id,
            COALESCE(sum(servicios_trimestrales.servicios_trimestre), (0)::numeric) AS servicios_trimestre_actual
           FROM servicios_trimestrales
          WHERE (servicios_trimestrales.trimestre = date_trunc('quarter'::text, (CURRENT_DATE)::timestamp with time zone))
          GROUP BY servicios_trimestrales.profesional_id
        ), servicios_trimestre_anterior AS (
         SELECT servicios_trimestrales.profesional_id,
            COALESCE(sum(servicios_trimestrales.servicios_trimestre), (0)::numeric) AS servicios_trimestre_anterior
           FROM servicios_trimestrales
          WHERE (servicios_trimestrales.trimestre = date_trunc('quarter'::text, (CURRENT_DATE - '3 mons'::interval)))
          GROUP BY servicios_trimestrales.profesional_id
        ), total_servicios AS (
         SELECT solicitudes_servicio.profesional_id,
            count(*) AS total_servicios_realizados
           FROM solicitudes_servicio
          WHERE (solicitudes_servicio.estado = 'finalizadas'::text)
          GROUP BY solicitudes_servicio.profesional_id
        )
 SELECT u.id AS proveedor_id,
    coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos))) AS nombre_proveedor,
    u.correo_electronico,
    u.telefono,
    COALESCE(isa.ingresos_actuales, (0)::numeric) AS ingresos_semanales,
        CASE
            WHEN (COALESCE(isant.ingresos_anteriores, (0)::numeric) = (0)::numeric) THEN
            CASE
                WHEN (COALESCE(isa.ingresos_actuales, (0)::numeric) > (0)::numeric) THEN 100.0
                ELSE 0.0
            END
            ELSE round((((COALESCE(isa.ingresos_actuales, (0)::numeric) - COALESCE(isant.ingresos_anteriores, (0)::numeric)) * 100.0) / COALESCE(isant.ingresos_anteriores, (1)::numeric)), 2)
        END AS porcentaje_vs_semana_anterior,
    COALESCE(ts.total_servicios_realizados, (0)::bigint) AS servicios_realizados,
        CASE
            WHEN (COALESCE(sta.servicios_trimestre_anterior, (0)::numeric) = (0)::numeric) THEN
            CASE
                WHEN (COALESCE(stact.servicios_trimestre_actual, (0)::numeric) > (0)::numeric) THEN 100.0
                ELSE 0.0
            END
            ELSE round((((COALESCE(stact.servicios_trimestre_actual, (0)::numeric) - COALESCE(sta.servicios_trimestre_anterior, (0)::numeric)) * 100.0) / COALESCE(sta.servicios_trimestre_anterior, (1)::numeric)), 2)
        END AS porcentaje_servicios_vs_trimestre_anterior,
    COALESCE(isant.ingresos_anteriores, (0)::numeric) AS ingresos_semana_anterior,
    COALESCE(stact.servicios_trimestre_actual, (0)::numeric) AS servicios_trimestre_actual,
    COALESCE(sta.servicios_trimestre_anterior, (0)::numeric) AS servicios_trimestre_anterior,
    COALESCE(isa.servicios_actuales, (0)::numeric) AS servicios_semana_actual,
    CURRENT_TIMESTAMP AS fecha_actualizacion
   FROM (((((usuarios u
     LEFT JOIN ingresos_semana_actual isa ON ((u.id = isa.profesional_id)))
     LEFT JOIN ingresos_semana_anterior isant ON ((u.id = isant.profesional_id)))
     LEFT JOIN total_servicios ts ON ((u.id = ts.profesional_id)))
     LEFT JOIN servicios_trimestre_actual stact ON ((u.id = stact.profesional_id)))
     LEFT JOIN servicios_trimestre_anterior sta ON ((u.id = sta.profesional_id)))
  WHERE (u.rol = 'proveedor'::text)
  ORDER BY COALESCE(isa.ingresos_actuales, (0)::numeric) DESC, COALESCE(ts.total_servicios_realizados, (0)::bigint) DESC;

create or replace view public.vw_profesionales_completo as
SELECT u.id AS profesional_id,
    u.nombres,
    u.apellidos,
    coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos))) AS nombre_completo,
    u.tipo_documento,
    u.numero_documento,
    u.pais,
    u.codigo_pais,
    u.telefono,
    u.correo_electronico,
    u.direccion,
    u.foto_perfil_url,
    u.fecha_registro,
    u.anios_experiencia,
    u.registro_tributario,
    u.verificado,
    ps.servicio_id,
    s.nombre AS servicio_nombre,
    sc.id AS subcategoria_id,
    sc.nombre AS subcategoria_nombre,
    c.id AS categoria_id,
    c.nombre AS categoria_nombre,
        CASE
            WHEN (au.last_sign_in_at >= (CURRENT_TIMESTAMP - '30 days'::interval)) THEN 'activo'::text
            ELSE 'inactivo'::text
        END AS estado,
    au.last_sign_in_at AS ultimo_acceso,
    ( SELECT count(DISTINCT ss2.id) AS count
           FROM solicitudes_servicio ss2
          WHERE ((ss2.profesional_id = u.id) AND (ss2.estado = 'finalizadas'::text))) AS servicios_realizados,
    ( SELECT count(DISTINCT ps2.id) AS count
           FROM profesional_servicios ps2
          WHERE (ps2.usuario_id = u.id)) AS servicios_ofrecidos,
    ( SELECT round(avg(r2.calificacion), 2) AS round
           FROM resenas r2
          WHERE (r2.proveedor_id = u.id)) AS promedio_resenas,
    ( SELECT count(r3.id) AS count
           FROM resenas r3
          WHERE (r3.proveedor_id = u.id)) AS total_resenas,
    ( SELECT count(ss3.id) AS count
           FROM solicitudes_servicio ss3
          WHERE (ss3.profesional_id = u.id)) AS total_solicitudes,
        CASE
            WHEN (( SELECT count(ss4.id) AS count
               FROM solicitudes_servicio ss4
              WHERE (ss4.profesional_id = u.id)) > 0) THEN round((((( SELECT count(DISTINCT ss5.id) AS count
               FROM solicitudes_servicio ss5
              WHERE ((ss5.profesional_id = u.id) AND (ss5.estado = 'finalizadas'::text))))::numeric * 100.0) / (( SELECT count(ss6.id) AS count
               FROM solicitudes_servicio ss6
              WHERE (ss6.profesional_id = u.id)))::numeric), 2)
            ELSE (0)::numeric
        END AS tasa_finalizacion,
    u.ciudad
   FROM (((((usuarios u
     LEFT JOIN auth.users au ON ((u.id = au.id)))
     LEFT JOIN profesional_servicios ps ON ((u.id = ps.usuario_id)))
     LEFT JOIN servicios s ON ((ps.servicio_id = s.id)))
     LEFT JOIN subcategorias sc ON ((s.subcategoria_id = sc.id)))
     LEFT JOIN categorias c ON ((sc.categoria_id = c.id)))
  WHERE (u.rol = 'proveedor'::text)
  ORDER BY nombre_completo, c.nombre, s.nombre;

create or replace view public.vw_profesionales_servicios as
SELECT ps.usuario_id AS profesional_id,
    u.nombres,
    u.apellidos,
    s.id AS servicio_id,
    s.nombre AS servicio_nombre,
    sc.id AS subcategoria_id,
    sc.nombre AS subcategoria_nombre,
    c.id AS categoria_id,
    c.nombre AS categoria_nombre,
    coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos))) AS nombre_completo
   FROM ((((profesional_servicios ps
     JOIN usuarios u ON ((ps.usuario_id = u.id)))
     JOIN servicios s ON ((ps.servicio_id = s.id)))
     JOIN subcategorias sc ON ((s.subcategoria_id = sc.id)))
     JOIN categorias c ON ((sc.categoria_id = c.id)))
  WHERE (u.rol = 'proveedor'::text);

create or replace view public.vw_resenas_completa as
SELECT r.id AS resena_id,
    r.solicitud_servicio_id,
    r.usuario_id,
    r.proveedor_id,
    r.calificacion,
    r.comentario,
    r.creado_en AS resena_creada_en,
    u_usuario.nombres AS usuario_nombres,
    u_usuario.apellidos AS usuario_apellidos,
    coalesce(u_usuario.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_usuario.nombres, u_usuario.apellidos))) AS usuario_nombre_completo,
    u_usuario.correo_electronico AS usuario_correo,
    u_usuario.foto_perfil_url AS usuario_foto_perfil,
    u_proveedor.nombres AS proveedor_nombres,
    u_proveedor.apellidos AS proveedor_apellidos,
    coalesce(u_proveedor.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_proveedor.nombres, u_proveedor.apellidos))) AS proveedor_nombre_completo,
    u_proveedor.correo_electronico AS proveedor_correo,
    u_proveedor.foto_perfil_url AS proveedor_foto_perfil
   FROM ((resenas r
     LEFT JOIN usuarios u_usuario ON ((r.usuario_id = u_usuario.id)))
     LEFT JOIN usuarios u_proveedor ON ((r.proveedor_id = u_proveedor.id)))
  ORDER BY r.creado_en DESC;

create or replace view public.vw_resenas_recientes as
SELECT r.id,
    r.solicitud_servicio_id,
    r.usuario_id,
    r.proveedor_id,
    r.calificacion,
    r.comentario,
    r.creado_en,
    coalesce(u_usuario.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_usuario.nombres, u_usuario.apellidos))) AS nombre_usuario
   FROM (resenas r
     JOIN usuarios u_usuario ON ((r.usuario_id = u_usuario.id)))
  ORDER BY r.creado_en DESC;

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
          WHERE ((t.solicitud_id = s.id) AND (upper((t.proveedor_pago)::text) = 'QR'::text) AND (upper(t.metodo_pago) = 'QR'::text)))) AS pago_qr_registrado,
    hulp_ofertas.resumen_asignacion_admin(s.id, s.publicacion_id) AS asignacion_admin,
    hulp_ofertas.estado_reserva(s.estado, (conf.solicitud_id IS NOT NULL), false) AS estado_operativo,
    hulp_ofertas.estado_reserva(s.estado, (conf.solicitud_id IS NOT NULL), true) AS estado_cliente,
    conf.origen AS confirmacion_origen,
    conf.confirmado_en AS confirmacion_en,
    (w_conf.solicitud_id IS NOT NULL) AS confirmacion_whatsapp_registrada,
    ((s.estado = 'en camino'::text) AND (revision_camino.solicitud_id IS NOT NULL)) AS desplazamiento_por_revisar
   FROM ((((( SELECT v_1.solicitud_id,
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
                    WHEN ((CURRENT_USER = 'service_role'::name) OR ( SELECT (EXISTS ( SELECT 1
                               FROM usuarios u
                              WHERE ((u.id = ( SELECT auth.uid() AS uid)) AND (u.rol = 'administrador'::text)))) AS "exists")) THEN f.facturado_en
                    ELSE NULL::timestamp with time zone
                END AS facturado_en
           FROM (( SELECT v_1_1.solicitud_id,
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
                            WHEN ((CURRENT_USER = 'service_role'::name) OR ( SELECT (EXISTS ( SELECT 1
                                       FROM usuarios u
                                      WHERE ((u.id = ( SELECT auth.uid() AS uid)) AND (u.rol = 'administrador'::text)))) AS "exists")) THEN ( SELECT (c.solicitud_id IS NOT NULL)
                               FROM (solicitudes_servicio s_1
                                 LEFT JOIN solicitud_confirmaciones_whatsapp c ON ((c.solicitud_id = s_1.id)))
                              WHERE ((s_1.id = v_1_1.solicitud_id) AND (s_1.tipo = 'app'::text) AND ((s_1.forma_pago = 'directo'::text) OR (c.solicitud_id IS NOT NULL))))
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
                           FROM (( SELECT ss.id AS solicitud_id,
                                    ss.ticket,
                                    ss.usuario_id,
                                    ss.descripcion AS solicitud_descripcion,
CASE
 WHEN ((CURRENT_USER = ANY (ARRAY['postgres'::name, 'service_role'::name])) OR (EXISTS ( SELECT 1
    FROM usuarios operador
   WHERE ((operador.id = auth.uid()) AND (operador.rol = 'administrador'::text))))) THEN ss.informacion_adicional
 ELSE NULL::text
END AS informacion_adicional,
                                    ss.ubicacion,
                                    ss.fecha,
                                    ss.hora,
                                    ss.precio AS precio_solicitud,
                                    ss.precio_base,
                                    ss.precio_adicionales,
CASE
 WHEN (ss.finanzas_version IS NULL) THEN (COALESCE(ss.precio_base, ss.precio, (0)::numeric) + COALESCE(ss.precio_adicionales, (0)::numeric))
 WHEN (ss.finanzas_version = 1) THEN ss.total_cliente
 ELSE NULL::numeric
END AS precio_total,
CASE
 WHEN (ss.finanzas_version IS NULL) THEN (COALESCE(ss.precio_base, ss.precio, s_1.precio, (0)::numeric) + COALESCE(ss.precio_adicionales, (0)::numeric))
 WHEN (ss.finanzas_version = 1) THEN ss.total_cliente
 ELSE NULL::numeric
END AS precio_calculado,
                                    ss.estado AS estado_solicitud,
                                    ss.estado_pago,
                                    ss.creado_en AS solicitud_creada_en,
                                    u_cliente.id_usuario AS cliente_id_usuario,
                                    u_cliente.nombres AS cliente_nombres,
                                    u_cliente.apellidos AS cliente_apellidos,
                                    coalesce(u_cliente.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_cliente.nombres, u_cliente.apellidos))) AS cliente_nombre_completo,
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
                                    coalesce(u_proveedor.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_proveedor.nombres, u_proveedor.apellidos))) AS proveedor_nombre_completo,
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
  WHERE (r.proveedor_id = ss.profesional_id)) AS proveedor_calificacion_promedio,
                                    ( SELECT count(*) AS count
   FROM resenas r
  WHERE (r.proveedor_id = ss.profesional_id)) AS proveedor_total_resenas,
                                    ( SELECT count(*) AS count
   FROM solicitudes_servicio ss2
  WHERE ((ss2.profesional_id = ss.profesional_id) AND (ss2.estado = 'completado'::text))) AS proveedor_servicios_completados,
                                    c.nombre AS solicitud_ciudad,
                                    ss.latitud,
                                    ss.longitud,
                                    ss.direccion_usuario_id,
                                    ss.finanzas_version,
                                    ss.finanzas_revision,
                                    ss.finanzas_calculadas_en,
CASE
 WHEN ((CURRENT_USER = ANY (ARRAY['postgres'::name, 'service_role'::name])) OR (ss.usuario_id = auth.uid()) OR (EXISTS ( SELECT 1
    FROM usuarios operador
   WHERE ((operador.id = auth.uid()) AND (operador.rol = 'administrador'::text))))) THEN ss.notas_cliente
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
                                   FROM (((((((solicitudes_servicio ss
                                     LEFT JOIN usuarios u_cliente ON ((ss.usuario_id = u_cliente.id)))
                                     LEFT JOIN usuarios u_proveedor ON ((ss.profesional_id = u_proveedor.id)))
                                     LEFT JOIN servicios s_1 ON ((ss.servicio_id = s_1.id)))
                                     LEFT JOIN subcategorias sub ON ((s_1.subcategoria_id = sub.id)))
                                     LEFT JOIN categorias cat ON ((sub.categoria_id = cat.id)))
                                     LEFT JOIN resenas r_solicitud ON ((r_solicitud.solicitud_servicio_id = ss.id)))
                                     LEFT JOIN ciudades c ON ((c.id = ss.ciudad_id)))
                                  WHERE (ss.servicio_id IS NOT NULL)
                                  ORDER BY ss.creado_en DESC) v_1_1_1
                             JOIN solicitudes_servicio meta ON ((meta.id = v_1_1_1.solicitud_id)))
                          WHERE ((CURRENT_USER = ANY (ARRAY['postgres'::name, 'service_role'::name])) OR puede_leer_solicitud_sprint4(v_1_1_1.solicitud_id))) v_1_1) v_1
             LEFT JOIN solicitud_facturacion f ON ((f.solicitud_id = v_1.solicitud_id)))) v
     LEFT JOIN solicitudes_servicio s ON ((s.id = v.solicitud_id)))
     LEFT JOIN hulp_ofertas.confirmaciones_reserva conf ON ((conf.solicitud_id = s.id)))
     LEFT JOIN solicitud_confirmaciones_whatsapp w_conf ON ((w_conf.solicitud_id = s.id)))
     LEFT JOIN hulp_ofertas.desplazamientos_historicos_por_revisar revision_camino ON (((revision_camino.solicitud_id = s.id) AND (NOT (revision_camino.publicacion_id IS DISTINCT FROM s.publicacion_id)))));

CREATE OR REPLACE FUNCTION hulp_ofertas.resumen_asignacion_admin(p_solicitud uuid, p_publicacion uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_strip_nulls(jsonb_build_object('programada_para',p.programada_para,
    'rechazado_en',r.ocurrido_en,'rechazado_por',r.nombre))
  from hulp_ofertas.publicaciones p
  left join lateral (
    select e.ocurrido_en,
      coalesce(nullif(e.detalles->>'nombre',''),nullif(trim(coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos)))),''),'Proveedor') nombre
    from public.solicitud_estado_eventos e
    left join public.usuarios u on u.id=e.actor_id
    where p.motivo='rechazo' and e.solicitud_id=p.solicitud_id and e.accion='rechazar_oferta'
      and e.ocurrido_en<=p.creada_en
    order by e.ocurrido_en desc limit 1
  ) r on true
  where p.id=p_publicacion and p.solicitud_id=p_solicitud
    and (auth.role()='service_role' or exists (
      select 1 from public.usuarios operador where operador.id=auth.uid() and operador.rol='administrador'))
$function$;

CREATE OR REPLACE FUNCTION public.buscar_clientes_solicitud_admin_v1(p_texto text, p_cursor_fecha timestamp without time zone DEFAULT NULL::timestamp without time zone, p_cursor_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(id uuid, nombres text, apellidos text, telefono text, correo_electronico text, direccion text, ciudad text, fecha_registro timestamp without time zone)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  texto text := lower(btrim(regexp_replace(coalesce(p_texto, ''), '[[:space:]]+', ' ', 'g')));
  digitos text := case when texto ~ '^[0-9 +()-]+$'
    then regexp_replace(texto, '[^0-9]', '', 'g') else '' end;
begin
  if not exists (
    select 1 from public.usuarios a
    where a.id = (select auth.uid()) and a.rol = 'administrador'
  ) then
    raise exception 'Solo un administrador puede buscar clientes para una solicitud.'
      using errcode = '42501';
  end if;

  return query
  select u.id, u.nombres, u.apellidos, u.telefono, u.correo_electronico,
         u.direccion, u.ciudad, u.fecha_registro
  from public.usuarios u
  where u.rol = 'usuario'
    and (p_cursor_id is null or
      (coalesce(u.fecha_registro, '-infinity'::timestamp), u.id) <
      (coalesce(p_cursor_fecha, '-infinity'::timestamp), p_cursor_id))
    and (texto = ''
      or strpos(lower(regexp_replace(coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos))), '[[:space:]]+', ' ', 'g')), texto) > 0
      or strpos(lower(coalesce(u.correo_electronico, '')), texto) > 0
      or (digitos <> '' and (
        strpos(regexp_replace(coalesce(u.telefono, ''), '[^0-9]', '', 'g'), digitos) > 0
        or strpos(regexp_replace(concat(u.codigo_pais, u.telefono), '[^0-9]', '', 'g'), digitos) > 0
      )))
  order by coalesce(u.fecha_registro, '-infinity'::timestamp) desc, u.id desc
  limit 9; -- Ocho resultados y uno para detectar si hay otra página.
end;
$function$;

CREATE OR REPLACE FUNCTION public.buscar_clientes_solicitud_admin_v2(p_texto text, p_cursor_fecha timestamp without time zone DEFAULT NULL::timestamp without time zone, p_cursor_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(id uuid, nombres text, apellidos text, telefono text, correo_electronico text, direccion text, ciudad text, fecha_registro timestamp without time zone, nombre_completo text)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  texto text := lower(btrim(regexp_replace(coalesce(p_texto, ''), '[[:space:]]+', ' ', 'g')));
  digitos text := case when texto ~ '^[0-9 +()-]+$'
    then regexp_replace(texto, '[^0-9]', '', 'g') else '' end;
begin
  if not exists (
    select 1 from public.usuarios a
    where a.id = (select auth.uid()) and a.rol = 'administrador'
  ) then
    raise exception 'Solo un administrador puede buscar clientes para una solicitud.'
      using errcode = '42501';
  end if;

  return query
  select u.id, u.nombres, u.apellidos, u.telefono, u.correo_electronico,
         u.direccion, u.ciudad, u.fecha_registro, coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos)))
  from public.usuarios u
  where u.rol = 'usuario'
    and (p_cursor_id is null or
      (coalesce(u.fecha_registro, '-infinity'::timestamp), u.id) <
      (coalesce(p_cursor_fecha, '-infinity'::timestamp), p_cursor_id))
    and (texto = ''
      or strpos(lower(regexp_replace(coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos))), '[[:space:]]+', ' ', 'g')), texto) > 0
      or strpos(lower(coalesce(u.correo_electronico, '')), texto) > 0
      or (digitos <> '' and (
        strpos(regexp_replace(coalesce(u.telefono, ''), '[^0-9]', '', 'g'), digitos) > 0
        or strpos(regexp_replace(concat(u.codigo_pais, u.telefono), '[^0-9]', '', 'g'), digitos) > 0
      )))
  order by coalesce(u.fecha_registro, '-infinity'::timestamp) desc, u.id desc
  limit 9; -- Ocho resultados y uno para detectar si hay otra página.
end;
$function$;
revoke execute on function public.buscar_clientes_solicitud_admin_v2(text,timestamp,uuid) from public, anon;
grant execute on function public.buscar_clientes_solicitud_admin_v2(text,timestamp,uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.procesar_notificacion_mensaje()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    destinatario_id UUID;
    remitente_nombre TEXT;
    titulo TEXT;
    mensaje TEXT;
    solicitud_record RECORD;
BEGIN
    SELECT 
        s.usuario_id,
        s.profesional_id,
        coalesce(u_cliente.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_cliente.nombres, u_cliente.apellidos))) as nombre_cliente,
        coalesce(u_proveedor.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_proveedor.nombres, u_proveedor.apellidos))) as nombre_proveedor
    INTO solicitud_record
    FROM chats_solicitud c
    JOIN solicitudes_servicio s ON c.solicitud_id = s.id
    LEFT JOIN usuarios u_cliente ON s.usuario_id = u_cliente.id
    LEFT JOIN usuarios u_proveedor ON s.profesional_id = u_proveedor.id
    WHERE c.id = NEW.chat_id;
    
    -- Determinar destinatario y nombre del remitente
    IF NEW.rol_remitente = 'usuario' THEN
        destinatario_id := solicitud_record.profesional_id;
        remitente_nombre := solicitud_record.nombre_cliente;
    ELSIF NEW.rol_remitente = 'proveedor' THEN
        destinatario_id := solicitud_record.usuario_id;
        remitente_nombre := solicitud_record.nombre_proveedor;
    ELSE -- sistema
        -- Notificar a ambos (usuario y proveedor)
        IF solicitud_record.usuario_id IS NOT NULL THEN
            PERFORM enviar_notificacion_onesignal(
                solicitud_record.usuario_id,
                'Actualización del servicio',
                'Hay una actualización en tu solicitud de servicio'
            );
        END IF;
        
        IF solicitud_record.profesional_id IS NOT NULL THEN
            PERFORM enviar_notificacion_onesignal(
                solicitud_record.profesional_id,
                'Actualización del servicio',
                'Hay una actualización en el servicio asignado'
            );
        END IF;
        
        RETURN NEW;
    END IF;
    
    -- Solo proceder si hay destinatario
    IF destinatario_id IS NULL THEN
        RETURN NEW;
    END IF;
    
    -- Generar título y mensaje según tipo
    CASE NEW.tipo_mensaje
        WHEN 'texto' THEN
            titulo := 'Tienes un nuevo mensaje';
            mensaje := remitente_nombre || ' te ha enviado un nuevo mensaje';
            
        WHEN 'imagen' THEN
            titulo := 'Recibiste una imagen';
            mensaje := remitente_nombre || ' te ha enviado una imagen';
            
        WHEN 'documento' THEN
            titulo := 'Te enviaron un archivo';
            mensaje := remitente_nombre || ' te ha enviado un documento';
            
        WHEN 'recibo' THEN
            IF NEW.rol_remitente = 'proveedor' THEN
                titulo := 'Nuevo recibo pendiente';
                mensaje := remitente_nombre || ' te ha enviado un nuevo recibo que requiere tu aprobación';
            ELSE
                titulo := 'Respuesta a recibo';
                mensaje := remitente_nombre || ' ha respondido a tu recibo';
            END IF;
            
        WHEN 'sistema' THEN
            titulo := 'Actualización del servicio';
            mensaje := 'Hay una actualización en tu servicio';
            
        ELSE
            titulo := 'Nueva actividad';
            mensaje := remitente_nombre || ' ha enviado una actualización';
    END CASE;
    
    -- Enviar notificación
    PERFORM enviar_notificacion_onesignal(destinatario_id, titulo, mensaje);
    
    RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.procesar_notificacion_recibo()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    proveedor_nombre TEXT;
    cliente_nombre TEXT;
    titulo TEXT;
    mensaje TEXT;
BEGIN
    -- Solo cuando cambia el estado
    IF OLD.estado = NEW.estado THEN
        RETURN NEW;
    END IF;
    
    SELECT 
        coalesce(u_proveedor.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_proveedor.nombres, u_proveedor.apellidos))),
        coalesce(u_cliente.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u_cliente.nombres, u_cliente.apellidos)))
    INTO proveedor_nombre, cliente_nombre
    FROM solicitudes_servicio s
    JOIN usuarios u_proveedor ON s.profesional_id = u_proveedor.id
    JOIN usuarios u_cliente ON s.usuario_id = u_cliente.id
    WHERE s.id = NEW.solicitud_id;
    
    -- Generar notificación según nuevo estado
    CASE NEW.estado
        WHEN 'aceptado' THEN
            titulo := 'Recibo aceptado';
            mensaje := cliente_nombre || ' ha aceptado tu recibo: ' || NEW.titulo;
            -- Notificar al proveedor
            PERFORM enviar_notificacion_onesignal(NEW.proveedor_id, titulo, mensaje);
            
        WHEN 'rechazado' THEN
            titulo := 'Recibo rechazado';
            mensaje := cliente_nombre || ' ha rechazado tu recibo: ' || NEW.titulo;
            -- Notificar al proveedor
            PERFORM enviar_notificacion_onesignal(NEW.proveedor_id, titulo, mensaje);
            
        ELSE
            -- No hacer nada para 'pendiente' u otros estados
            NULL;
    END CASE;
    
    RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.proveedores_asignacion_sprint4(p_actor uuid, p_ciudad uuid, p_servicio uuid)
 RETURNS TABLE(id uuid, nombre text)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select u.id,trim(coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos))))
  from hulp_ofertas.proveedores_elegibles(p_ciudad,p_servicio) e
  join public.usuarios u on u.id=e.proveedor_id
  where exists(select 1 from public.usuarios a where a.id=p_actor and a.rol='administrador')
  order by 2
$function$;

CREATE OR REPLACE FUNCTION public.quick_add_finalizar_nombre_completo_v1(p_usuario uuid, p_operador uuid, p_request uuid, p_nombre_completo text, p_telefono text, p_direccion jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare existente jsonb; ciudad public.ciudades; cliente public.usuarios; direccion public.direcciones_usuario;
begin
  if not exists(select 1 from public.usuarios where id=p_operador and rol='administrador') then
    raise exception 'No autorizado';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_telefono,0));
  existente := public.quick_add_buscar(p_telefono);
  if existente is not null then return existente; end if;
  if coalesce(char_length(public.normalizar_nombre_completo(p_nombre_completo)), 0) not between 1 and 200
    or p_telefono is null or p_telefono !~ '^573[0-9]{9}$' then
    raise exception 'Nombre y celular válidos son obligatorios';
  end if;
  if not exists(select 1 from auth.users where id=p_usuario and phone=p_telefono
    and raw_app_meta_data->>'quick_add_request_id'=p_request::text
    and raw_app_meta_data->>'quick_add_operador_id' is not null
    and phone_confirmed_at is null
    and not exists(select 1 from auth.sessions where user_id=p_usuario)) then
    raise exception 'Identidad no válida para este alta';
  end if;
  select * into ciudad from public.ciudades where id=(p_direccion->>'ciudad_id')::uuid and activo;
  if ciudad.id is null then raise exception 'Selecciona una ciudad activa'; end if;
  insert into public.usuarios(id,nombre_completo,telefono,codigo_pais,pais,rol,usuario_externo,
    direccion,ciudad,correo_electronico)
  values(p_usuario,public.normalizar_nombre_completo(p_nombre_completo),substring(p_telefono from 3),'+57','Colombia','usuario',true,
    concat_ws(', ',nullif(btrim(p_direccion->>'direccion'),''),nullif(btrim(p_direccion->>'complemento'),''),
      nullif(btrim(p_direccion->>'referencia'),'')),ciudad.nombre,null) returning * into cliente;
  insert into public.direcciones_usuario(usuario_id,tipo,nombre,direccion,complemento,referencia,ciudad_id,latitud,longitud)
  values(p_usuario,coalesce(p_direccion->>'tipo','otra'),coalesce(p_direccion->>'nombre','Dirección inicial'),
    p_direccion->>'direccion',nullif(btrim(p_direccion->>'complemento'),''),nullif(btrim(p_direccion->>'referencia'),''),
    ciudad.id,(p_direccion->>'latitud')::numeric,(p_direccion->>'longitud')::numeric) returning * into direccion;
  return jsonb_build_object('cliente',to_jsonb(cliente),'direccion',to_jsonb(direccion),'existente',false);
end;
$function$;
revoke execute on function public.quick_add_finalizar_nombre_completo_v1(uuid,uuid,uuid,text,text,jsonb) from public, anon, authenticated;
grant execute on function public.quick_add_finalizar_nombre_completo_v1(uuid,uuid,uuid,text,text,jsonb) to service_role;

CREATE OR REPLACE FUNCTION public.registrar_talento_con_hoja_vida(p_ruta text, p_perfil jsonb, p_certificaciones jsonb, p_referencias jsonb, p_servicios uuid[], p_cuenta jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := (select auth.uid());
  v_perfil public.usuarios;
  v_cuenta public.cuentas_bancarias;
begin
  if v_uid is null then
    raise exception 'Se requiere una sesión para registrar el perfil' using errcode = '42501';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_uid::text, 19));
  if exists (
    select 1 from public.hojas_vida_proveedor h
    where h.proveedor_id = v_uid and h.ruta = p_ruta
  ) then
    return;
  end if;
  if exists (select 1 from public.usuarios u where u.id = v_uid) then
    raise exception 'La cuenta ya tiene un perfil' using errcode = '23505';
  end if;

  v_perfil := jsonb_populate_record(null::public.usuarios, p_perfil);
  if coalesce(char_length(public.normalizar_nombre_completo(
    coalesce(v_perfil.nombre_completo, concat_ws(' ', v_perfil.nombres, v_perfil.apellidos))
  )), 0) not between 1 and 200 then
    raise exception 'Ingresa un nombre completo de hasta 200 caracteres.' using errcode = '22023';
  end if;
  insert into public.usuarios (
    id, nombres, apellidos, nombre_completo, tipo_documento, numero_documento, pais, codigo_pais,
    telefono, correo_electronico, direccion, foto_perfil_url, rol, fecha_registro,
    anios_experiencia, registro_tributario, verificado, ciudad, usuario_externo,
    redes_sociales
  ) values (
    v_uid, v_perfil.nombres, v_perfil.apellidos, v_perfil.nombre_completo, v_perfil.tipo_documento,
    v_perfil.numero_documento, v_perfil.pais, v_perfil.codigo_pais, v_perfil.telefono,
    v_perfil.correo_electronico, v_perfil.direccion, v_perfil.foto_perfil_url,
    'proveedor', now(), v_perfil.anios_experiencia, v_perfil.registro_tributario,
    'pendiente', v_perfil.ciudad, v_perfil.usuario_externo, v_perfil.redes_sociales
  );

  insert into public.hojas_vida_proveedor (proveedor_id, ruta) values (v_uid, p_ruta);

  insert into public.certificaciones (
    usuario_id, entidad_certificadora, documento_url, titulo
  )
    select v_uid, c.entidad_certificadora, c.documento_url, c.titulo
    from jsonb_populate_recordset(null::public.certificaciones, p_certificaciones) c;

  insert into public.referencias_laborales (
    usuario_id, nombre_referencia, telefono_referencia, relacion_laboral
  )
    select v_uid, r.nombre_referencia, r.telefono_referencia, r.relacion_laboral
    from jsonb_populate_recordset(null::public.referencias_laborales, p_referencias) r;

  insert into public.profesional_servicios (usuario_id, servicio_id)
    select v_uid, servicio_id from unnest(p_servicios) as s(servicio_id)
    on conflict (usuario_id, servicio_id) do nothing;

  if p_cuenta is not null then
    v_cuenta := jsonb_populate_record(null::public.cuentas_bancarias, p_cuenta);
    insert into public.cuentas_bancarias (
      usuario_id, entidad_bancaria, tipo_cuenta, numero_cuenta, nombre_titular
    ) values (
      v_uid, v_cuenta.entidad_bancaria, v_cuenta.tipo_cuenta,
      v_cuenta.numero_cuenta, v_cuenta.nombre_titular
    );
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION public.solicitud_agenda_ciclos_v1(p_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object('ciclos', coalesce(jsonb_agg(jsonb_build_object(
      'ciclo', c.ciclo, 'vigente', c.vigente,
      'inicio_ciclo', case when isfinite(c.inicio_ciclo) then c.inicio_ciclo end,
      'proveedor', nullif(btrim(coalesce(p.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', p.nombres, p.apellidos)))), ''),
      'pasos', hulp_ofertas.agenda_pasos(s, c.publicacion_id, c.proveedor_id,
        c.inicio_ciclo, c.fin_ciclo, c.vigente)
    ) order by c.vigente desc, c.inicio_ciclo desc, c.ciclo), '[]'::jsonb))
  from public.solicitudes_servicio s
  cross join lateral hulp_ofertas.agenda_ciclos(s) c
  left join public.usuarios p on p.id = c.proveedor_id
  where s.id = p_id;
$function$;

CREATE OR REPLACE FUNCTION public.solicitud_agenda_dia_v1(p_fecha date, p_ciudad uuid DEFAULT NULL::uuid, p_proveedor uuid DEFAULT NULL::uuid, p_marcador text DEFAULT NULL::text, p_cursor_hora time without time zone DEFAULT NULL::time without time zone, p_cursor_ticket integer DEFAULT NULL::integer, p_cursor_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with base as not materialized (
    select s.*, coalesce(s.ticket, 2147483647) as orden_ticket,
      coalesce(s.hora, '23:59:59.999999'::time) as orden_hora
    from public.solicitudes_servicio s
    where s.fecha = p_fecha
      and coalesce(s.estado, '') not in ('canceladas', 'cancelada', 'reagendadas', 'reagendada')
  ),
  filtradas as (
    select b.*, coalesce(m.revision_activa, false) as revision_activa,
      coalesce(m.cambio_activo, false) as cambio_activo, coalesce(m.version, 0) as marca_version
    from base b
    left join public.solicitud_marcadores m on m.solicitud_id = b.id
    where (p_ciudad is null or b.ciudad_id = p_ciudad)
      and (p_proveedor is null or b.profesional_id = p_proveedor)
      and (p_marcador is null or case p_marcador
        when 'revision' then m.revision_activa
        when 'cambio' then m.cambio_activo
        when 'sin_marcador' then not coalesce(m.revision_activa or m.cambio_activo, false)
        else false end)
      and (p_cursor_id is null or (b.orden_hora, b.orden_ticket, b.id) >
                                   (p_cursor_hora, p_cursor_ticket, p_cursor_id))
    order by b.orden_hora, b.orden_ticket, b.id
    limit 201
  ),
  pagina as (
    select f.orden_hora, f.orden_ticket, f.id,
      jsonb_build_object(
        'solicitud_id', f.id, 'ticket', f.ticket, 'estado_solicitud', f.estado,
        'usuario_id', f.usuario_id, 'solicitud_origen', f.tipo,
        'cliente_nombre_completo', nullif(btrim(coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos)))), ''),
        'solicitud_ciudad', c.nombre,
        'servicio_nombre', coalesce(f.servicio_nombre, sv.nombre),
        'profesional_id', f.profesional_id, 'publicacion_id', f.publicacion_id,
        'proveedor_nombre_completo', nullif(btrim(coalesce(pr.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', pr.nombres, pr.apellidos)))), ''),
        'proveedor_cancelacion', f.proveedor_cancelacion, 'cancelacion_proveedor_en', f.cancelacion_proveedor_en,
        'perfil_enviado_en', f.perfil_enviado_en, 'confirmacion_aplica', f.forma_pago = 'directo',
        'whatsapp_confirmado', w.confirmado_en is not null,
        'confirmacion_whatsapp_registrada', w.confirmado_en is not null,
        'confirmacion_origen', conf.origen,
        'confirmacion_en', conf.confirmado_en,
        'estado_operativo', hulp_ofertas.estado_reserva(s.estado, conf.solicitud_id is not null, false),
        'agendada_en', (f.fecha + f.hora) at time zone 'America/Bogota',
        'marcadores', jsonb_build_object('revision_activa', f.revision_activa,
          'cambio_activo', f.cambio_activo, 'version', f.marca_version),
        'pasos', hulp_ofertas.agenda_pasos(s, f.publicacion_id, f.profesional_id,
          hulp_ofertas.agenda_inicio_ciclo(s), 'infinity'::timestamptz, true)
      ) as fila
    from (select * from filtradas order by orden_hora, orden_ticket, id limit 200) f
    join public.solicitudes_servicio s on s.id = f.id
    left join public.usuarios u on u.id = f.usuario_id
    left join public.usuarios pr on pr.id = f.profesional_id
    left join public.servicios sv on sv.id = f.servicio_id
    left join public.ciudades c on c.id = f.ciudad_id
    left join public.solicitud_confirmaciones_whatsapp w on w.solicitud_id = f.id
    left join hulp_ofertas.confirmaciones_reserva conf on conf.solicitud_id = f.id
  )
  select jsonb_build_object(
    'ahora', statement_timestamp(),
    'filas', coalesce((select jsonb_agg(fila order by orden_hora, orden_ticket, id) from pagina), '[]'::jsonb),
    'siguiente', case when (select count(*) from filtradas) > 200 then
      (select jsonb_build_object('hora', orden_hora, 'ticket', orden_ticket, 'id', id)
        from pagina order by orden_hora desc, orden_ticket desc, id desc limit 1) end,
    'ciudades', case when p_cursor_id is null then coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'nombre', c.nombre) order by lower(c.nombre), c.id)
      from public.ciudades c where exists (select 1 from base b where b.ciudad_id = c.id)
    ), '[]'::jsonb) end,
    'proveedores', case when p_cursor_id is null then coalesce((
      select jsonb_agg(jsonb_build_object('id', p.id, 'nombre', p.nombre) order by lower(p.nombre), p.id)
      from (
        select u.id, coalesce(nullif(btrim(coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos)))), ''), 'Proveedor') as nombre
        from public.usuarios u where exists (select 1 from base b where b.profesional_id = u.id)
      ) p
    ), '[]'::jsonb) end
  );
$function$;

CREATE OR REPLACE FUNCTION public.solicitud_perfil_cliente_v1(p_cliente uuid, p_solicitud uuid, p_profesional uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'nombre', coalesce(nullif(btrim(coalesce(u.nombre_completo, public.normalizar_nombre_completo(concat_ws(' ', u.nombres, u.apellidos)))), ''), 'Profesional'),
    'foto', nullif(btrim(u.foto_perfil_url), ''),
    'tipo_documento', nullif(btrim(u.tipo_documento), ''),
    'numero_documento', nullif(btrim(u.numero_documento), ''),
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
    select round(avg(rating.calificacion), 1) as promedio, count(rating.calificacion) as cantidad
    from public.resenas rating
    where rating.proveedor_id = u.id
  ) r
  where s.id = p_solicitud
    and s.usuario_id = p_cliente
    and s.profesional_id = p_profesional
    and s.perfil_enviado_en is not null
    and s.tipo_asignacion is distinct from 'sin_asignar'
$function$;
