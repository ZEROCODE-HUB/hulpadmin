-- El motivo es opcional. Los reintentos comparan correctamente un motivo ausente.
create or replace function public.solicitud_agenda_corregir_hora_v1(
  p_actor uuid, p_id uuid, p_ciclo text, p_paso text, p_hora timestamptz,
  p_motivo text, p_operacion uuid, p_version text default null
)
returns jsonb
language plpgsql set search_path = ''
as $$
declare
  s public.solicitudes_servicio;
  operacion public.solicitud_estado_eventos;
  ciclo record;
  pasos jsonb;
  orden text[] := array['aceptar', 'en_camino', 'empece', 'termine'];
  posicion integer := array_position(orden, p_paso);
  motivo text := nullif(btrim(p_motivo), '');
begin
  if not exists (select 1 from public.usuarios u where u.id = p_actor and u.rol = 'administrador') then
    raise sqlstate 'PT403' using message = 'Sin permiso';
  end if;
  if posicion is null or p_hora is null or not isfinite(p_hora)
     or p_hora > clock_timestamp() or p_operacion is null then
    raise sqlstate 'PT400' using message = 'Revisa el paso, la fecha y la hora.';
  end if;
  if char_length(motivo) > 500 then
    raise sqlstate 'PT400' using message = 'El motivo debe tener hasta 500 caracteres.';
  end if;

  select * into s from public.solicitudes_servicio where id = p_id for update;
  if not found then
    raise sqlstate 'PT404' using message = 'Solicitud no encontrada.';
  end if;
  select * into operacion from public.solicitud_estado_eventos
  where solicitud_id = p_id and actor_id = p_actor and idempotencia_id = p_operacion;
  if found then
    if operacion.accion = 'corregir_hora_agenda'
      and operacion.detalles->>'ciclo' = p_ciclo and operacion.detalles->>'paso' = p_paso
      and (operacion.detalles->>'hora_nueva')::timestamptz = p_hora
      and (operacion.detalles->>'motivo') is not distinct from motivo then
      return jsonb_build_object('guardado', true);
    end if;
    raise sqlstate 'PT409' using message = 'La operación ya fue utilizada.';
  end if;

  select * into ciclo from hulp_ofertas.agenda_ciclos(s) c where c.ciclo = p_ciclo;
  if not found then
    raise sqlstate 'PT409' using message = 'La asignación cambió. Vuelve a consultar las horas.';
  end if;
  if p_hora < ciclo.inicio_ciclo or p_hora >= ciclo.fin_ciclo
     or (ciclo.proveedor_id is null and (p_paso = 'aceptar' or s.estado = 'entrantes'))
     or (ciclo.vigente and s.estado in ('cancelada', 'canceladas') and p_hora >= s.fecha_cancelacion) then
    raise sqlstate 'PT400' using message = 'La hora debe pertenecer al ciclo de asignación elegido.';
  end if;
  pasos := hulp_ofertas.agenda_pasos(s, ciclo.publicacion_id, ciclo.proveedor_id,
    ciclo.inicio_ciclo, ciclo.fin_ciclo, ciclo.vigente);
  if pasos->p_paso->>'version' is distinct from p_version then
    raise sqlstate 'PT409' using message = 'La hora cambió. Vuelve a consultar antes de editar.';
  end if;
  if exists (
    select 1 from unnest(orden) with ordinality as paso(nombre, indice)
    where (indice < posicion and (pasos->nombre->>'hora')::timestamptz > p_hora)
       or (indice > posicion and (pasos->nombre->>'hora')::timestamptz < p_hora)
  ) then
    raise sqlstate 'PT400' using message = 'La hora no respeta el orden de los pasos registrados.';
  end if;

  insert into public.solicitud_estado_eventos
    (solicitud_id, accion, estado_anterior, estado_nuevo, actor_id, ocurrido_en,
     idempotencia_id, publicacion_id, detalles)
  values (p_id, 'corregir_hora_agenda', s.estado, s.estado, p_actor, clock_timestamp(),
    p_operacion, ciclo.publicacion_id, jsonb_build_object(
      'ciclo', p_ciclo, 'paso', p_paso, 'proveedor_id', ciclo.proveedor_id,
      'hora_anterior', pasos->p_paso->'hora', 'hora_nueva', p_hora, 'motivo', motivo));
  return jsonb_build_object('guardado', true);
end;
$$;
