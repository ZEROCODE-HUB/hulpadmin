-- Una confirmación ya guardada sigue visible si el admin cambia la forma de pago.
do $migracion$
declare
  vista regclass := 'public.vw_solicitudes_servicios_completa'::regclass;
  definicion text := rtrim(pg_get_viewdef(vista, true), E';\n\r ');
  opciones text;
  regla text := $patron$((?:public\.)?solicitud_confirmaciones_whatsapp ([a-z_0-9]+) ON [^\r\n]+[[:space:]]+WHERE [^()]+? AND )([a-z_0-9]+\.forma_pago = 'directo'::text)\)$patron$;
begin
  if (select count(*) from regexp_matches(definicion, regla, 'gi')) <> 1 then
    raise exception 'No se encontró una única condición de confirmación por WhatsApp';
  end if;

  select array_to_string(c.reloptions, ', ') into opciones
  from pg_class c where c.oid = vista;

  definicion := regexp_replace(definicion, regla,
    $reemplazo$\1(\3 OR \2.solicitud_id IS NOT NULL))$reemplazo$, 'i');

  execute format('create or replace view public.vw_solicitudes_servicios_completa %s as %s',
    coalesce('with (' || opciones || ')', ''), definicion);
end;
$migracion$;
