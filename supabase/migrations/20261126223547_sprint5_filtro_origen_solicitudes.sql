-- Expone el origen persistido para los filtros de Admin.
-- CREATE OR REPLACE conserva permisos y opciones de seguridad de la vista.
DO $migration$
DECLARE
  definicion text;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'vw_solicitudes_servicios_completa'
      AND column_name = 'solicitud_origen'
  ) THEN
    definicion := rtrim(
      pg_get_viewdef('public.vw_solicitudes_servicios_completa'::regclass, true),
      E';\n\r '
    );
    EXECUTE format(
      'CREATE OR REPLACE VIEW public.vw_solicitudes_servicios_completa
       WITH (security_barrier = true) AS
       SELECT v.*, s.tipo AS solicitud_origen
       FROM (%s) v
       LEFT JOIN public.solicitudes_servicio s ON s.id = v.solicitud_id',
      definicion
    );
  END IF;
END;
$migration$;

ALTER VIEW public.vw_solicitudes_servicios_completa SET (security_barrier = true);

NOTIFY pgrst, 'reload schema';
