-- Los eventos manuales de Revisión pueden guardarse sin motivo.
-- Los eventos automáticos de Revisión conservan su motivo obligatorio.
alter table public.solicitud_marcador_eventos
  drop constraint solicitud_marcador_eventos_check1,
  add constraint solicitud_marcador_eventos_revision_motivo_check
    check (origen = 'manual' or marcador <> 'revision'
      or nullif(btrim(motivo), '') is not null);
