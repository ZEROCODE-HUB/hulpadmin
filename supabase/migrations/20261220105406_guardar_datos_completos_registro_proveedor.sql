-- Completa los datos de perfil y el consentimiento de términos del registro v2.
alter table public.certificaciones
  add column if not exists titulo text;

alter table registro_proveedores.autorizaciones
  drop constraint if exists autorizaciones_tipo_check;

alter table registro_proveedores.autorizaciones
  add constraint autorizaciones_tipo_check
  check (tipo in (
    'tratamiento_datos',
    'consulta_antecedentes',
    'terminos_condiciones'
  ));

create or replace function public.registrar_talento_con_hoja_vida(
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
    anios_experiencia, registro_tributario, verificado, ciudad, usuario_externo,
    redes_sociales
  ) values (
    v_uid, v_perfil.nombres, v_perfil.apellidos, v_perfil.tipo_documento,
    v_perfil.numero_documento, v_perfil.pais, v_perfil.codigo_pais, v_perfil.telefono,
    v_perfil.correo_electronico, v_perfil.direccion, v_perfil.foto_perfil_url,
    'proveedor', now(), v_perfil.anios_experiencia, v_perfil.registro_tributario,
    'pendiente', v_perfil.ciudad, v_perfil.usuario_externo, v_perfil.redes_sociales
  );

  insert into public.hojas_vida_proveedor (proveedor_id, ruta) values (v_uid, p_ruta);

  insert into public.certificaciones (
    usuario_id, entidad_certificadora, documento_url, titulo
  )
    select v_uid, c.entidad_certificadora, c.documento_url, c.titulo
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
      v_uid, v_cuenta.entidad_bancaria, v_cuenta.tipo_cuenta,
      v_cuenta.numero_cuenta, v_cuenta.nombre_titular
    );
  end if;
end;
$$;

create or replace function registro_proveedores.confirmar(
  p_envio uuid, p_hoja_vida text, p_perfil jsonb, p_certificaciones jsonb,
  p_referencias jsonb, p_servicios uuid[], p_cuenta jsonb,
  p_datos jsonb, p_documentos jsonb
) returns void
language plpgsql
security definer
set search_path = ''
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
  if p_datos->'terminos_aceptados' is distinct from 'true'::jsonb then
    raise exception 'Acepta los términos y condiciones para enviar el registro.' using errcode = '22023';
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
    emergencia_parentesco, emergencia_telefono, cuenta_id, cuenta_propia,
    relacion_titular, eps, arl, pension
  ) values (
    titular, p_envio, nacimiento, case when cedula then expedicion end,
    btrim(p_datos->>'emergencia_nombre'), p_datos->>'emergencia_parentesco',
    contacto, cuenta, propia,
    case when not propia then btrim(p_datos->>'relacion_titular') end,
    nullif(btrim(p_datos->>'eps'), ''), nullif(btrim(p_datos->>'arl'), ''),
    nullif(btrim(p_datos->>'pension'), '')
  );
  insert into registro_proveedores.documentos (proveedor_id, tipo, ruta)
    select titular, d.tipo, p_documentos->>d.tipo from unnest(tipos) as d(tipo);
  insert into registro_proveedores.autorizaciones (proveedor_id, tipo, version)
    values
      (titular, 'tratamiento_datos', '1'),
      (titular, 'consulta_antecedentes', '1'),
      (titular, 'terminos_condiciones', '1');
end;
$$;
