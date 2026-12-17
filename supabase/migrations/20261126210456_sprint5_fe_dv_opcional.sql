-- El DV puede faltar en un perfil incompleto y solo se admite cuando el documento es NIT.
alter table public.cliente_datos_facturacion
  drop constraint cliente_datos_facturacion_check,
  add constraint cliente_datos_facturacion_dv_check
    check (digito_verificacion is null or
      (tipo_documento is not distinct from 'NIT' and digito_verificacion ~ '^[0-9]$'));
