-- El total del panel debe coincidir con la lista completa de solicitudes.
-- Se conserva la definición vigente de las demás métricas.
do $migration$
declare
  definition text := pg_get_viewdef('public.vw_dashboard_metricas'::regclass, true);
  updated text;
begin
  updated := regexp_replace(
    definition,
    $pattern$count\(\s*CASE\s*WHEN ss\.estado = ANY \(ARRAY\['aceptadas'::text, 'iniciadas'::text, 'en camino'::text, 'en proceso'::text, 'finalizadas'::text\]\) THEN 1\s*ELSE NULL::integer\s*END\) AS total_solicitudes_servicio$pattern$,
    'count(*) AS total_solicitudes_servicio',
    'i'
  );
  if updated = definition then
    raise exception 'La definición de total_solicitudes_servicio no coincide con la esperada';
  end if;
  execute 'create or replace view public.vw_dashboard_metricas as ' || updated;
end
$migration$;
