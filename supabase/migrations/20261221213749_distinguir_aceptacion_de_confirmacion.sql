create or replace function hulp_ofertas.estado_reserva(
  p_estado text, p_confirmada boolean, p_cliente boolean
)
returns text
language sql immutable
set search_path = ''
as $func$
  select case
    when p_estado = 'entrantes' and p_confirmada then 'confirmado'
    when p_estado in ('aceptadas', 'iniciadas') and p_cliente and p_confirmada then 'confirmado'
    else p_estado
  end;
$func$;

-- La respuesta de aceptación permite conservar el aviso de una reserva ya confirmada.
do $migracion$
declare
  definicion text := pg_get_functiondef(
    'public.solicitud_transicion_sprint4(uuid,uuid,text,uuid,uuid)'::regprocedure
  );
  retorno constant text := 'return v_resultado;';
begin
  if (select count(*) from regexp_matches(definicion, retorno, 'g')) <> 1 then
    raise exception 'No se encontró el retorno de la aceptación';
  end if;
  execute replace(definicion, retorno, $retorno$
    return v_resultado || jsonb_build_object('confirmada', exists (
      select 1 from hulp_ofertas.confirmaciones_reserva where solicitud_id = p_id
    ));
  $retorno$);
end;
$migracion$;
