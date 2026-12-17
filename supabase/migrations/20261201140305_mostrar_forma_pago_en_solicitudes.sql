-- La forma de pago usa la misma fila de la solicitud que ya aporta el origen.
do $migracion$
declare
  vista regclass := 'public.vw_solicitudes_servicios_completa'::regclass;
  definicion text := rtrim(pg_get_viewdef(vista, true), E';\n\r ');
  opciones text;
  origen text := $patron$([a-z_0-9]+)\.tipo AS solicitud_origen$patron$;
begin
  if (select count(*) from regexp_matches(definicion, origen, 'gi')) <> 1 then
    raise exception 'No se encontró una única columna de origen en la vista de solicitudes';
  end if;

  select array_to_string(c.reloptions, ', ') into opciones
  from pg_class c where c.oid = vista;

  definicion := regexp_replace(definicion, origen,
    $reemplazo$\&,\1.forma_pago AS solicitud_forma_pago$reemplazo$, 'i');

  execute format('create or replace view public.vw_solicitudes_servicios_completa %s as %s',
    coalesce('with (' || opciones || ')', ''), definicion);
end;
$migracion$;

notify pgrst, 'reload schema';
