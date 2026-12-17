-- Hoja de vida del alta móvil. La referencia queda fuera de la ficha pública.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('hojas-de-vida', 'hojas-de-vida', false, 10485760,
  array['application/pdf', 'image/jpeg', 'image/png', 'image/webp']);

create table public.hojas_vida_proveedor (
  proveedor_id uuid primary key references public.usuarios(id) on delete cascade,
  ruta text not null,
  constraint hoja_vida_ruta_del_proveedor check (
    ruta in (proveedor_id::text || '/hoja-de-vida.pdf',
      proveedor_id::text || '/hoja-de-vida.jpg',
      proveedor_id::text || '/hoja-de-vida.png',
      proveedor_id::text || '/hoja-de-vida.webp')
  )
);

alter table public.hojas_vida_proveedor enable row level security;
revoke all on public.hojas_vida_proveedor from public, anon, authenticated;
grant select, insert on public.hojas_vida_proveedor to authenticated;
grant select on public.hojas_vida_proveedor to service_role;

create policy "hoja de vida lectura titular o admin"
on public.hojas_vida_proveedor for select to authenticated
using (
  proveedor_id = (select auth.uid())
  or exists (
    select 1 from public.usuarios u
    where u.id = (select auth.uid()) and u.rol = 'administrador'
  )
);

create policy "hoja de vida registro del titular"
on public.hojas_vida_proveedor for insert to authenticated
with check (
  proveedor_id = (select auth.uid())
  and exists (
    select 1 from public.usuarios u where u.id = proveedor_id and u.rol = 'proveedor'
  )
  and exists (
    select 1 from storage.objects o
    where o.bucket_id = 'hojas-de-vida' and o.name = ruta
      and o.owner_id = (select auth.uid())::text
  )
);

create policy "archivo hoja de vida lectura titular o admin"
on storage.objects for select to authenticated
using (
  bucket_id = 'hojas-de-vida'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or exists (
      select 1 from public.usuarios u
      where u.id = (select auth.uid()) and u.rol = 'administrador'
    )
  )
);

create policy "archivo hoja de vida carga del titular"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'hojas-de-vida'
  and name in ((select auth.uid())::text || '/hoja-de-vida.pdf',
    (select auth.uid())::text || '/hoja-de-vida.jpg',
    (select auth.uid())::text || '/hoja-de-vida.png',
    (select auth.uid())::text || '/hoja-de-vida.webp')
  and not exists (
    select 1 from public.hojas_vida_proveedor h
    where h.proveedor_id = (select auth.uid())
  )
);

-- Permite reintentar una subida antes de confirmar el registro.
create policy "archivo hoja de vida reintento del titular"
on storage.objects for update to authenticated
using (
  bucket_id = 'hojas-de-vida' and owner_id = (select auth.uid())::text
  and not exists (
    select 1 from public.hojas_vida_proveedor h
    where h.proveedor_id = (select auth.uid())
  )
)
with check (
  bucket_id = 'hojas-de-vida' and owner_id = (select auth.uid())::text
  and name in ((select auth.uid())::text || '/hoja-de-vida.pdf',
    (select auth.uid())::text || '/hoja-de-vida.jpg',
    (select auth.uid())::text || '/hoja-de-vida.png',
    (select auth.uid())::text || '/hoja-de-vida.webp')
  and not exists (
    select 1 from public.hojas_vida_proveedor h
    where h.proveedor_id = (select auth.uid())
  )
);

create function public.registrar_talento_con_hoja_vida(
  p_ruta text, p_perfil jsonb, p_certificaciones jsonb,
  p_referencias jsonb, p_servicios uuid[], p_cuenta jsonb
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_perfil public.usuarios;
  v_cuenta public.cuentas_bancarias;
begin
  if v_uid is null then
    raise exception 'Se requiere una sesión para registrar el perfil' using errcode = '42501';
  end if;

  -- Un segundo envío espera al primero. Una respuesta perdida no duplica el alta.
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
  insert into public.usuarios (
    id, nombres, apellidos, tipo_documento, numero_documento, pais, codigo_pais,
    telefono, correo_electronico, direccion, foto_perfil_url, rol, fecha_registro,
    anios_experiencia, registro_tributario, verificado, ciudad, usuario_externo
  ) values (
    v_uid, v_perfil.nombres, v_perfil.apellidos, v_perfil.tipo_documento,
    v_perfil.numero_documento, v_perfil.pais, v_perfil.codigo_pais, v_perfil.telefono,
    v_perfil.correo_electronico, v_perfil.direccion, v_perfil.foto_perfil_url,
    'proveedor', now(), v_perfil.anios_experiencia, v_perfil.registro_tributario,
    'pendiente', v_perfil.ciudad, v_perfil.usuario_externo
  );

  -- La política exige que el archivo ya exista y pertenezca al usuario.
  insert into public.hojas_vida_proveedor (proveedor_id, ruta) values (v_uid, p_ruta);

  insert into public.certificaciones (usuario_id, entidad_certificadora, documento_url)
    select v_uid, c.entidad_certificadora, c.documento_url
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
      v_uid, v_cuenta.entidad_bancaria, v_cuenta.tipo_cuenta, v_cuenta.numero_cuenta,
      v_cuenta.nombre_titular
    );
  end if;
end;
$$;

revoke all on function public.registrar_talento_con_hoja_vida(
  text, jsonb, jsonb, jsonb, uuid[], jsonb
) from public, anon, authenticated;
grant execute on function public.registrar_talento_con_hoja_vida(
  text, jsonb, jsonb, jsonb, uuid[], jsonb
) to authenticated;
