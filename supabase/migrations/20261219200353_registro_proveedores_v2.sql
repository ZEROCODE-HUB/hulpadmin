create schema registro_proveedores;
revoke all on schema registro_proveedores from public;
grant usage on schema registro_proveedores to authenticated;

create table registro_proveedores.inscripciones (
  proveedor_id uuid primary key references public.usuarios(id) on delete cascade,
  envio uuid not null unique,
  version smallint not null default 2 check (version = 2),
  fecha_nacimiento date not null,
  fecha_expedicion date,
  emergencia_nombre text not null,
  emergencia_parentesco text not null,
  emergencia_telefono text not null,
  cuenta_id uuid not null references public.cuentas_bancarias(id),
  cuenta_propia boolean not null,
  relacion_titular text,
  eps text,
  arl text,
  pension text,
  enviado_en timestamptz not null default now(),
  aprobado_en timestamptz,
  aprobado_por uuid references public.usuarios(id) on delete set null,
  check ((cuenta_propia and relacion_titular is null) or
    (not cuenta_propia and nullif(btrim(relacion_titular), '') is not null))
);

create table registro_proveedores.documentos (
  proveedor_id uuid references registro_proveedores.inscripciones(proveedor_id) on delete cascade,
  tipo text check (tipo in ('cedula_frente', 'cedula_reverso', 'certificado_bancario',
    'cedula_titular', 'seguridad_social', 'contrato_firmado')),
  ruta text not null unique,
  primary key (proveedor_id, tipo)
);

create table registro_proveedores.autorizaciones (
  proveedor_id uuid references registro_proveedores.inscripciones(proveedor_id) on delete cascade,
  tipo text check (tipo in ('tratamiento_datos', 'consulta_antecedentes')),
  version text not null,
  aceptada_en timestamptz not null default now(),
  origen text not null default 'talento',
  primary key (proveedor_id, tipo, version)
);

alter table registro_proveedores.inscripciones enable row level security;
alter table registro_proveedores.documentos enable row level security;
alter table registro_proveedores.autorizaciones enable row level security;
revoke all on all tables in schema registro_proveedores from public, anon, authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('registro-proveedores', 'registro-proveedores', false, 10485760,
  array['application/pdf', 'image/jpeg', 'image/png', 'image/webp']);

create function registro_proveedores.es_admin()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.usuarios u
    where u.id = (select auth.uid()) and u.rol = 'administrador');
$$;

create function registro_proveedores.puede_cargar(p_ruta text)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select case
    when split_part(p_ruta, '/', 1) = (select auth.uid())::text
      and not exists (select 1 from registro_proveedores.inscripciones
        where proveedor_id = (select auth.uid()))
    then p_ruta ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/(cedula_frente|cedula_reverso|cedula_titular|certificado_bancario)\.(pdf|jpg|png|webp)$'
    when registro_proveedores.es_admin()
    then p_ruta ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/(seguridad_social|contrato_firmado)\.(pdf|jpg|png|webp)$'
      and exists (select 1 from registro_proveedores.inscripciones i
        where i.proveedor_id::text = split_part(p_ruta, '/', 1)
          and i.envio::text = split_part(p_ruta, '/', 2)
          and i.aprobado_en is null)
    else false
  end;
$$;

create policy "registro proveedor lectura titular o admin"
on storage.objects for select to authenticated using (
  bucket_id = 'registro-proveedores' and
  (split_part(name, '/', 1) = (select auth.uid())::text
    or (select registro_proveedores.es_admin()))
);

create policy "registro proveedor carga habilitada"
on storage.objects for insert to authenticated with check (
  bucket_id = 'registro-proveedores' and registro_proveedores.puede_cargar(name)
);

create policy "registro proveedor reintento de archivo"
on storage.objects for update to authenticated using (
  bucket_id = 'registro-proveedores' and owner_id = (select auth.uid())::text
    and registro_proveedores.puede_cargar(name)
) with check (
  bucket_id = 'registro-proveedores' and owner_id = (select auth.uid())::text
    and registro_proveedores.puede_cargar(name)
);

create function registro_proveedores.validar_archivo(
  p_ruta text, p_tipo text, p_proveedor uuid, p_envio uuid, p_solo_imagen boolean default false
) returns void
language plpgsql stable set search_path = ''
as $$
begin
  if p_ruta is null or not exists (
    select 1 from storage.objects o
    where o.bucket_id = 'registro-proveedores' and o.name = p_ruta
      and o.owner_id = (select auth.uid())::text
      and left(o.name, length(p_proveedor::text || '/' || p_envio::text || '/' || p_tipo || '.'))
        = p_proveedor::text || '/' || p_envio::text || '/' || p_tipo || '.'
      and (o.metadata->>'size')::bigint between 1 and 10485760
      and case split_part(o.name, '.', 2)
        when 'jpg' then o.metadata->>'mimetype' = 'image/jpeg'
        when 'png' then o.metadata->>'mimetype' = 'image/png'
        when 'webp' then o.metadata->>'mimetype' = 'image/webp'
        when 'pdf' then not p_solo_imagen and o.metadata->>'mimetype' = 'application/pdf'
        else false
      end
  ) then
    raise exception 'Archivo faltante o inválido para %', p_tipo using errcode = '22023';
  end if;
end;
$$;

create function registro_proveedores.esta_guardado(p_envio uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from registro_proveedores.inscripciones
    where proveedor_id = (select auth.uid()) and envio = p_envio);
$$;

create function registro_proveedores.confirmar(
  p_envio uuid, p_hoja_vida text, p_perfil jsonb, p_certificaciones jsonb,
  p_referencias jsonb, p_servicios uuid[], p_cuenta jsonb, p_datos jsonb, p_documentos jsonb
) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  titular uuid := (select auth.uid());
  hoy date := (now() at time zone 'America/Bogota')::date;
  nacimiento date := (p_datos->>'nacimiento')::date;
  expedicion date := (p_datos->>'expedicion')::date;
  propia boolean := (p_datos->>'cuenta_propia')::boolean;
  contacto text := regexp_replace(coalesce(p_datos->>'emergencia_telefono', ''), '[^0-9]', '', 'g');
  telefono text := regexp_replace(coalesce(p_perfil->>'telefono', ''), '[^0-9]', '', 'g');
  cedula boolean := coalesce(p_perfil->>'tipo_documento' in
    ('Cédula de ciudadanía', 'Cédula de extranjería'), false);
  tipos text[] := array['certificado_bancario'];
  tipo text;
  cuenta uuid;
begin
  if titular is null or p_envio is null or (select auth.jwt()->>'is_anonymous') = 'true' then
    raise exception 'Se requiere una sesión para registrar el perfil.' using errcode = '42501';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(titular::text, 19));
  if registro_proveedores.esta_guardado(p_envio) then return; end if;
  if exists (select 1 from public.usuarios where id = titular) then
    raise exception 'La cuenta ya tiene un perfil.' using errcode = '23505';
  end if;

  if not exists (
    select 1 from storage.objects o where o.bucket_id = 'fotosperfil'
      and o.name = substring(p_perfil->>'foto_perfil_url' from '/storage/v1/object/public/fotosperfil/([^?#]+)$')
  ) then
    raise exception 'Selecciona y carga la foto de perfil.' using errcode = '22023';
  end if;
  if nacimiento is null or nacimiento > (hoy - interval '18 years')::date then
    raise exception 'Debes tener 18 años cumplidos.' using errcode = '22023';
  end if;
  if cedula then
    if expedicion is null or expedicion < nacimiento or expedicion > hoy then
      raise exception 'Selecciona una fecha de expedición válida.' using errcode = '22023';
    end if;
    tipos := tipos || array['cedula_frente', 'cedula_reverso'];
  end if;
  contacto := regexp_replace(contacto, '^57([0-9]{10})$', '\1');
  telefono := regexp_replace(telefono, '^57([0-9]{10})$', '\1');
  if nullif(btrim(p_datos->>'emergencia_nombre'), '') is null
      or coalesce(p_datos->>'emergencia_parentesco','') not in
        ('Madre / padre', 'Pareja', 'Hermana / hermano', 'Hija / hijo', 'Otro familiar', 'Amistad', 'Otro')
      or length(contacto) not between 7 and 15 or contacto = telefono then
    raise exception 'Completa el contacto de emergencia con un teléfono distinto al tuyo.' using errcode = '22023';
  end if;
  if propia is null or nullif(btrim(p_cuenta->>'entidad_bancaria'), '') is null
      or nullif(btrim(p_cuenta->>'tipo_cuenta'), '') is null
      or nullif(btrim(p_cuenta->>'numero_cuenta'), '') is null
      or nullif(btrim(p_cuenta->>'nombre_titular'), '') is null then
    raise exception 'Completa los datos y la titularidad de la cuenta.' using errcode = '22023';
  end if;
  if not propia then
    if nullif(btrim(p_datos->>'relacion_titular'), '') is null then
      raise exception 'Indica tu relación con el titular.' using errcode = '22023';
    end if;
    tipos := array_append(tipos, 'cedula_titular');
  end if;
  if p_datos->>'version_textos' is distinct from '1'
    or p_datos->'autoriza_datos' is distinct from 'true'::jsonb
    or p_datos->'autoriza_antecedentes' is distinct from 'true'::jsonb then
    raise exception 'Confirma las dos autorizaciones vigentes.' using errcode = '22023';
  end if;
  if not exists (
    select 1 from storage.objects o where o.bucket_id = 'hojas-de-vida' and o.name = p_hoja_vida
      and o.owner_id = titular::text
  ) then
    raise exception 'Adjunta tu hoja de vida.' using errcode = '22023';
  end if;
  foreach tipo in array tipos loop
    perform registro_proveedores.validar_archivo(p_documentos->>tipo, tipo, titular, p_envio,
      tipo in ('cedula_frente', 'cedula_reverso', 'cedula_titular'));
  end loop;

  perform public.registrar_talento_con_hoja_vida(p_hoja_vida, p_perfil,
    p_certificaciones, p_referencias, p_servicios, p_cuenta);
  select b.id into strict cuenta from public.cuentas_bancarias b where b.usuario_id = titular;

  insert into registro_proveedores.inscripciones (
    proveedor_id, envio, fecha_nacimiento, fecha_expedicion, emergencia_nombre,
    emergencia_parentesco, emergencia_telefono, cuenta_id, cuenta_propia, relacion_titular, eps, arl, pension
  ) values (
    titular, p_envio, nacimiento, case when cedula then expedicion end, btrim(p_datos->>'emergencia_nombre'),
    p_datos->>'emergencia_parentesco', contacto, cuenta, propia,
    case when not propia then btrim(p_datos->>'relacion_titular') end,
    nullif(btrim(p_datos->>'eps'), ''), nullif(btrim(p_datos->>'arl'), ''), nullif(btrim(p_datos->>'pension'), '')
  );
  insert into registro_proveedores.documentos (proveedor_id, tipo, ruta)
    select titular, d.tipo, p_documentos->>d.tipo from unnest(tipos) as d(tipo);
  insert into registro_proveedores.autorizaciones (proveedor_id, tipo, version)
    values (titular, 'tratamiento_datos', '1'), (titular, 'consulta_antecedentes', '1');
end;
$$;

create function registro_proveedores.consultar(p_proveedor uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not registro_proveedores.es_admin() and (select auth.uid()) is distinct from p_proveedor then
    raise exception 'No tienes permiso para consultar esta inscripción.' using errcode = '42501';
  end if;
  return (
    select to_jsonb(i) || jsonb_build_object(
      'documentos', coalesce((select jsonb_object_agg(d.tipo, d.ruta)
        from registro_proveedores.documentos d where d.proveedor_id = p_proveedor), '{}'::jsonb),
      'autorizaciones', coalesce((select jsonb_object_agg(a.tipo,
        jsonb_build_object('version', a.version, 'aceptada_en', a.aceptada_en, 'origen', a.origen))
        from registro_proveedores.autorizaciones a where a.proveedor_id = p_proveedor), '{}'::jsonb)
    )
    from registro_proveedores.inscripciones i where i.proveedor_id = p_proveedor
  );
end;
$$;

create function registro_proveedores.aprobar(
  p_proveedor uuid, p_verificaciones jsonb, p_contrato text, p_seguridad_social text
) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  inscripcion registro_proveedores.inscripciones;
begin
  if not registro_proveedores.es_admin() then
    raise exception 'Solo Admin puede aprobar una inscripción.' using errcode = '42501';
  end if;
  select * into inscripcion from registro_proveedores.inscripciones
    where proveedor_id = p_proveedor for update;
  if not found then
    raise exception 'La inscripción no usa este flujo.' using errcode = '22023';
  end if;
  if inscripcion.aprobado_en is not null then return; end if;
  if not coalesce(p_verificaciones @> '{"antecedentes":true,"referencias":true,"certificaciones":true,"datos":true}'::jsonb, false) then
    raise exception 'Confirma las cuatro verificaciones.' using errcode = '22023';
  end if;
  perform registro_proveedores.validar_archivo(p_contrato, 'contrato_firmado',
    p_proveedor, inscripcion.envio);
  if p_seguridad_social is not null then
    perform registro_proveedores.validar_archivo(p_seguridad_social, 'seguridad_social',
      p_proveedor, inscripcion.envio);
    insert into registro_proveedores.documentos (proveedor_id, tipo, ruta)
      values (p_proveedor, 'seguridad_social', p_seguridad_social);
  end if;
  insert into registro_proveedores.documentos (proveedor_id, tipo, ruta)
    values (p_proveedor, 'contrato_firmado', p_contrato);
  update registro_proveedores.inscripciones
    set aprobado_en = now(), aprobado_por = (select auth.uid())
    where proveedor_id = p_proveedor;
  update public.usuarios set verificado = 'verificado' where id = p_proveedor;
end;
$$;

create function registro_proveedores.proteger_aprobacion()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if new.verificado is distinct from old.verificado and new.verificado = 'verificado'
    and exists (select 1 from registro_proveedores.inscripciones
      where proveedor_id = old.id and aprobado_en is null) then
    raise exception 'Aprueba la inscripción desde el flujo de revisión de Admin.' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger proteger_aprobacion_registro_proveedor
before update of verificado on public.usuarios
for each row execute function registro_proveedores.proteger_aprobacion();

revoke execute on all functions in schema registro_proveedores from public, anon, authenticated;
grant execute on function registro_proveedores.es_admin(),
  registro_proveedores.puede_cargar(text),
  registro_proveedores.esta_guardado(uuid),
  registro_proveedores.confirmar(uuid,text,jsonb,jsonb,jsonb,uuid[],jsonb,jsonb,jsonb),
  registro_proveedores.consultar(uuid),
  registro_proveedores.aprobar(uuid,jsonb,text,text) to authenticated;

create function public.registro_proveedor_guardado_v2(p_envio uuid)
returns boolean language sql stable set search_path = ''
as $$ select registro_proveedores.esta_guardado(p_envio); $$;

create function public.registrar_proveedor_v2(
  p_envio uuid, p_hoja_vida text, p_perfil jsonb, p_certificaciones jsonb,
  p_referencias jsonb, p_servicios uuid[], p_cuenta jsonb, p_datos jsonb, p_documentos jsonb
) returns void language sql set search_path = ''
as $$
  select registro_proveedores.confirmar(p_envio, p_hoja_vida, p_perfil,
    p_certificaciones, p_referencias, p_servicios, p_cuenta, p_datos, p_documentos);
$$;

create function public.consultar_registro_proveedor_v2(p_proveedor uuid)
returns jsonb language sql stable set search_path = ''
as $$ select registro_proveedores.consultar(p_proveedor); $$;

create function public.aprobar_registro_proveedor_v2(
  p_proveedor uuid, p_verificaciones jsonb, p_contrato text, p_seguridad_social text default null
) returns void language sql set search_path = ''
as $$ select registro_proveedores.aprobar(p_proveedor, p_verificaciones, p_contrato, p_seguridad_social); $$;

revoke execute on function public.registro_proveedor_guardado_v2(uuid),
  public.registrar_proveedor_v2(uuid,text,jsonb,jsonb,jsonb,uuid[],jsonb,jsonb,jsonb),
  public.consultar_registro_proveedor_v2(uuid),
  public.aprobar_registro_proveedor_v2(uuid,jsonb,text,text) from public, anon, authenticated;
grant execute on function public.registro_proveedor_guardado_v2(uuid),
  public.registrar_proveedor_v2(uuid,text,jsonb,jsonb,jsonb,uuid[],jsonb,jsonb,jsonb),
  public.consultar_registro_proveedor_v2(uuid),
  public.aprobar_registro_proveedor_v2(uuid,jsonb,text,text) to authenticated;
