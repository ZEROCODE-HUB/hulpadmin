-- Conserva el contrato de creación y ajusta su validación de disponibilidad.
do $migration$
declare
  definicion text := pg_get_functiondef(
    'public.solicitud_crear_v1(uuid,jsonb,jsonb,jsonb)'::regprocedure
  );
  validacion_anterior constant text := $before$ if not exists(select 1 from public.servicios where id=s.servicio_id and estado='activo') then
  raise exception 'Servicio activo requerido';
 end if;$before$;
  validacion_nueva constant text := $after$ -- Mantiene estable la disponibilidad hasta que termine la reserva.
 perform 1 from public.servicios where id=s.servicio_id and estado='activo' for share;
 if not found then
  if admin then
   raise exception 'Servicio activo requerido';
  end if;
  raise exception using errcode='PT409',
   message='Este servicio ya no está disponible. Elige otro para agendar.';
 end if;$after$;
begin
  if position(validacion_nueva in definicion) > 0 then
    return;
  end if;
  if position(validacion_anterior in definicion) = 0 then
    raise exception 'No se encontró la validación de servicio en solicitud_crear_v1';
  end if;
  execute replace(definicion, validacion_anterior, validacion_nueva);
end;
$migration$;
