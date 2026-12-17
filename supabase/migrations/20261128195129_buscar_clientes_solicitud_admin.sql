begin;

create index if not exists usuarios_clientes_recientes_idx
  on public.usuarios ((coalesce(fecha_registro, '-infinity'::timestamp)) desc, id desc)
  where rol = 'usuario';

create function public.buscar_clientes_solicitud_admin_v1(
  p_texto text,
  p_cursor_fecha timestamp without time zone default null,
  p_cursor_id uuid default null
)
returns table (
  id uuid,
  nombres text,
  apellidos text,
  telefono text,
  correo_electronico text,
  direccion text,
  ciudad text,
  fecha_registro timestamp without time zone
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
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
      or strpos(lower(regexp_replace(concat_ws(' ', u.nombres, u.apellidos), '[[:space:]]+', ' ', 'g')), texto) > 0
      or strpos(lower(coalesce(u.correo_electronico, '')), texto) > 0
      or (digitos <> '' and (
        strpos(regexp_replace(coalesce(u.telefono, ''), '[^0-9]', '', 'g'), digitos) > 0
        or strpos(regexp_replace(concat(u.codigo_pais, u.telefono), '[^0-9]', '', 'g'), digitos) > 0
      )))
  order by coalesce(u.fecha_registro, '-infinity'::timestamp) desc, u.id desc
  limit 9; -- Ocho resultados y uno para detectar si hay otra página.
end;
$$;

revoke all on function public.buscar_clientes_solicitud_admin_v1(text, timestamp without time zone, uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.buscar_clientes_solicitud_admin_v1(text, timestamp without time zone, uuid)
  to authenticated;

commit;
