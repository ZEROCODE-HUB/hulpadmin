create function hulp_finanzas.proteger_forma_pago_reserva()
returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if new.forma_pago is not null and current_user not in ('postgres', 'service_role') then
      raise exception 'Elige la forma de pago desde la operación de reserva' using errcode = '42501';
    end if;
  elsif new.forma_pago is distinct from old.forma_pago then
    raise exception 'La forma de pago se elige al agendar' using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke all on function hulp_finanzas.proteger_forma_pago_reserva()
  from public, anon, authenticated;

create trigger proteger_forma_pago_reserva
  before insert or update of forma_pago on public.solicitudes_servicio
  for each row execute function hulp_finanzas.proteger_forma_pago_reserva();
