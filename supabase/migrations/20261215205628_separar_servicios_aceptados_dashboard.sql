-- La tarjeta de aceptados cuenta únicamente el estado aceptadas.
-- Se conserva servicios_activos para las métricas de actividad existentes.
do $migration$
declare
  definition text := pg_get_viewdef('public.vw_dashboard_metricas'::regclass, true);
  updated text;
begin
  if exists (
    select 1 from pg_attribute
    where attrelid = 'public.vw_dashboard_metricas'::regclass
      and attname = 'servicios_aceptados' and not attisdropped
  ) then
    raise exception 'La vista ya contiene servicios_aceptados';
  end if;
  updated := regexp_replace(
    definition,
    $pattern$\s+FROM (public\.)?solicitudes_servicio (AS )?ss;?\s*$$pattern$,
    $replacement$, count(*) filter (where ss.estado = 'aceptadas') as servicios_aceptados
from public.solicitudes_servicio ss$replacement$,
    'i'
  );
  if updated = definition then
    raise exception 'La definición de vw_dashboard_metricas no coincide con la esperada';
  end if;
  execute 'create or replace view public.vw_dashboard_metricas as ' || updated;
end
$migration$;
