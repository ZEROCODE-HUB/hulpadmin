begin;
set local hulp.target_ref = 'ptafsiwlhxomgqmdmidf';
do $$ begin
  if current_setting('hulp.target_ref', true) is distinct from 'ptafsiwlhxomgqmdmidf' then
    raise exception 'Solo Hulp/test';
  end if;
end $$;

-- adelanto_concepto fue retirado de solicitudes_servicio; quita la referencia
-- residual de los dos RPC QR sin alterar sus demás reglas financieras.
do $migracion$
declare
  definicion text;
  firmas regprocedure[] := array[
    'public.solicitud_pago_qr_v1(uuid,uuid)'::regprocedure,
    'public.solicitud_pago_qr_anular_v1(uuid,uuid,text)'::regprocedure
  ];
  firma regprocedure;
begin
  foreach firma in array firmas loop
    definicion := pg_get_functiondef(firma);
    if position('s.adelanto_concepto' in definicion) = 0 then
      raise exception 'No se encontró la referencia esperada en %', firma;
    end if;

    definicion := regexp_replace(
      definicion,
      $patron$'adelanto_concepto',[[:space:]]*s\.adelanto_concepto,[[:space:]]*$patron$,
      '',
      'g'
    );

    if position('s.adelanto_concepto' in definicion) > 0 then
      raise exception 'Quedó una referencia obsoleta en %', firma;
    end if;
    execute definicion;
  end loop;
end;
$migracion$;

notify pgrst, 'reload schema';
commit;
