import { assert, assertEquals } from 'https://deno.land/std@0.224.0/assert/mod.ts';

const serve = Deno.serve;
Deno.serve = (() => ({})) as unknown as typeof Deno.serve;
const { manejarSolicitud } = await import('./index.ts');
Deno.serve = serve;
Deno.env.set('SUPABASE_URL', 'https://backend.example');
Deno.env.set('SUPABASE_SERVICE_ROLE_KEY', 'credencial-ficticia-de-prueba');
const actor = '11111111-1111-4111-8111-111111111111';
const response = (v: unknown, status = 200) => new Response(JSON.stringify(v), { status, headers: { 'Content-Type': 'application/json' } });

Deno.test('Excel devuelve la proyección por lote solo a Admin', async () => {
  const anterior = globalThis.fetch;
  const primera = '22222222-2222-4222-8222-222222222222';
  const segunda = '33333333-3333-4333-8333-333333333333';
  const profesional = '44444444-4444-4444-8444-444444444444';
  let rol = 'usuario';
  let completa = true;
  const consultas: string[] = [];
  globalThis.fetch = (input, init) => {
    const url = new URL(String(input));
    const recurso = url.pathname.split('/').at(-1);
    const campos = url.searchParams.get('select');
    if (recurso === 'user') return Promise.resolve(response({ id: actor }));
    if (recurso === 'usuarios' && campos === 'rol') {
      return Promise.resolve(response({ rol }));
    }
    assertEquals(init?.method, 'GET');
    consultas.push(recurso!);
    if (recurso === 'vw_solicitudes_servicios_completa') {
      assertEquals(url.searchParams.get('solicitud_id'), `in.(${primera},${segunda})`);
      assert(campos?.includes('notas_cliente'));
      assert(!campos?.includes('cliente_correo'));
      return Promise.resolve(response([
        { solicitud_id: segunda, profesional_id: null },
        ...(completa ? [
          { solicitud_id: primera, profesional_id: profesional, total_cliente: 125895 },
          { solicitud_id: primera, profesional_id: profesional, total_cliente: 125895 },
        ] : []),
      ]));
    }
    assertEquals(recurso, 'usuarios');
    assertEquals(campos, 'id,numero_documento');
    assertEquals(url.searchParams.get('id'), `in.(${profesional})`);
    return Promise.resolve(response([{ id: profesional, numero_documento: '00012' }]));
  };
  const exportar = (ids: string[]) => manejarSolicitud(new Request('http://local', {
    method: 'POST', headers: { Authorization: 'Bearer sesion' },
    body: JSON.stringify({ accion: 'exportar_solicitudes_admin', ids }),
  }));
  try {
    for (rol of ['usuario', 'proveedor']) {
      assertEquals((await exportar([primera, segunda])).status, 403);
    }
    rol = 'administrador';
    assertEquals((await exportar(['inválido'])).status, 400);
    assertEquals((await exportar([])).status, 400);
    assertEquals(consultas, []);
    const libro = await exportar([primera, segunda]);
    assertEquals(libro.status, 200);
    assertEquals(await libro.json(), [
      { solicitud_id: primera, profesional_id: profesional, total_cliente: 125895, proveedor_documento: '00012' },
      { solicitud_id: segunda, profesional_id: null, proveedor_documento: null },
    ]);
    assertEquals(consultas, ['vw_solicitudes_servicios_completa', 'usuarios']);
    completa = false;
    assertEquals((await exportar([primera, segunda])).status, 409);
  } finally {
    globalThis.fetch = anterior;
  }
});

Deno.test('Agenda autoriza las lecturas y correcciones solo para Admin', async () => {
  const anterior = globalThis.fetch;
  const id = '22222222-2222-4222-8222-222222222222';
  let sesion = true;
  let rol = 'usuario';
  const consultas: { operacion: string; args: unknown }[] = [];
  globalThis.fetch = (input, init) => {
    const operacion = new URL(String(input)).pathname.split('/').at(-1)!;
    if (operacion === 'user') return Promise.resolve(sesion
      ? response({ id: actor }) : response({ message: 'Sesión inválida' }, 401));
    if (operacion === 'usuarios') return Promise.resolve(response({ rol }));
    consultas.push({ operacion, args: JSON.parse(String(init?.body)) });
    return Promise.resolve(response({ correcto: true }));
  };
  const llamar = (body: Record<string, unknown>) => manejarSolicitud(new Request('http://local', {
    method: 'POST', headers: { Authorization: 'Bearer sesion' }, body: JSON.stringify(body),
  }));
  const dia = { accion: 'agenda_dia_admin', fecha: '2026-12-02' };
  const libro = { accion: 'agenda_ciclos_admin', id };
  const correccion = {
    accion: 'agenda_corregir_hora_admin', id, ciclo: 'a'.repeat(32), paso: 'empece',
    hora: '2026-12-02T13:14:00.000Z', motivo: ' Confirmada ', operacion_id: id,
    actor_id: id,
  };
  try {
    sesion = false;
    assertEquals((await llamar(dia)).status, 401);
    sesion = true;
    for (rol of ['usuario', 'proveedor']) {
      for (const llamada of [dia, libro, correccion, { accion: 'agenda_aceptaciones_admin', ids: [id] }]) {
        assertEquals((await llamar(llamada)).status, 403);
      }
    }
    rol = 'administrador';
    assertEquals((await llamar({ ...dia, fecha: '2026-02-31' })).status, 400);
    assertEquals((await llamar({ ...dia, cursor: { hora: '25:00:00', ticket: 22, id } })).status, 400);
    assertEquals((await llamar({ ...correccion, motivo: ' ' })).status, 400);
    assertEquals(consultas, []);
    assertEquals((await llamar({ ...dia, marcador: 'cambio' })).status, 200);
    assertEquals((await llamar({ accion: 'agenda_aceptaciones_admin', ids: [id] })).status, 200);
    assertEquals((await llamar(libro)).status, 200);
    assertEquals((await llamar(correccion)).status, 200);
    assertEquals(consultas, [
      { operacion: 'solicitud_agenda_dia_v1', args: { p_fecha: dia.fecha, p_ciudad: null,
        p_proveedor: null, p_marcador: 'cambio', p_cursor_hora: null, p_cursor_ticket: null, p_cursor_id: null } },
      { operacion: 'solicitud_agenda_aceptaciones_v1', args: { p_ids: [id] } },
      { operacion: 'solicitud_agenda_ciclos_v1', args: { p_id: id } },
      { operacion: 'solicitud_agenda_corregir_hora_v1', args: { p_actor: actor, p_id: id,
        p_ciclo: correccion.ciclo, p_paso: 'empece', p_hora: correccion.hora,
        p_motivo: 'Confirmada', p_operacion: id, p_version: null } },
    ]);
  } finally {
    globalThis.fetch = anterior;
  }
});

for (const [accion, operacion] of [
  ['activar_admin', 'solicitud_activar_admin_v1'],
  ['iniciar_admin', 'solicitud_iniciar_admin_v1'],
]) Deno.test(`solo Admin puede ejecutar ${accion}`, async () => {
  const original = globalThis.fetch;
  const solicitud = '22222222-2222-4222-8222-222222222222';
  let rol = 'proveedor';
  let cambios = 0;
  globalThis.fetch = (input, init) => {
    const recurso = new URL(String(input)).pathname.split('/').at(-1);
    if (recurso === 'user') return Promise.resolve(response({ id: actor }));
    if (recurso === 'usuarios') return Promise.resolve(response({ rol }));
    assertEquals(recurso, operacion);
    assertEquals(JSON.parse(String(init?.body)), { p_actor: actor, p_id: solicitud });
    cambios++;
    return Promise.resolve(response(true));
  };
  const activar = (id: string) => manejarSolicitud(new Request('http://local', {
    method: 'POST', headers: { Authorization: 'Bearer sesion' },
    body: JSON.stringify({ accion, id }),
  }));
  try {
    assertEquals((await activar(solicitud)).status, 403);
    rol = 'administrador';
    assertEquals((await activar('inválida')).status, 400);
    assertEquals(cambios, 0);
    const result = await activar(solicitud);
    assertEquals(result.status, 200);
    assertEquals(await result.json(), true);
    assertEquals(cambios, 1);
  } finally {
    globalThis.fetch = original;
  }
});

Deno.test('el resumen de cierre solo expone al admin la disponibilidad del cobro', async () => {
  const original = globalThis.fetch;
  const solicitud = '22222222-2222-4222-8222-222222222222';
  const cliente = '33333333-3333-4333-8333-333333333333';
  const consultar = (id = solicitud) => manejarSolicitud(new Request('http://local', {
    method: 'POST', headers: { Authorization: 'Bearer sesion' },
    body: JSON.stringify({ accion: 'resumen_finalizacion_admin', id }),
  }));
  let rol = 'proveedor';
  let forma = 'app';
  let estado = 'pendiente';
  let origen = 'app';
  let intentoPendiente = false;
  let fuente: string | null = null;
  let guardado = false;
  let consultas = 0;
  globalThis.fetch = (input, init) => {
    const url = new URL(String(input));
    const recurso = url.pathname.split('/').at(-1);
    if (recurso === 'user') return Promise.resolve(response({ id: actor }));
    if (recurso === 'usuarios') return Promise.resolve(response({ rol }));
    consultas++;
    if (recurso === 'solicitudes_servicio') {
      assertEquals(url.searchParams.get('id'), `eq.${solicitud}`);
      return Promise.resolve(response([{ usuario_id: cliente, tipo: origen, forma_pago: forma,
        estado_pago: estado, finanzas_version: 1, total_cliente: 10500, precio: 10000 }]));
    }
    if (recurso === 'solicitud_cobro_cotizar_v1') {
      assertEquals(JSON.parse(String(init?.body)), {
        p_actor: actor, p_id: solicitud, p_recibo: null, p_tarjeta: true,
      });
      return Promise.resolve(response({ monto: 9400, revision: 3, pagado: false }));
    }
    if (recurso === 'solicitud_metodo_predeterminado_v1') {
      assertEquals(JSON.parse(String(init?.body)), { p_cliente: cliente });
      return Promise.resolve(response(fuente));
    }
    if (recurso === 'intentos_cobro') {
      assertEquals(url.searchParams.get('solicitud_id'), `eq.${solicitud}`);
      assertEquals(url.searchParams.get('resultado'), 'eq.pendiente');
      return Promise.resolve(response(intentoPendiente ? [{ id: 'intento' }] : []));
    }
    assert(recurso === 'metodos_pago' || recurso === 'tarjetas_guardadas');
    assertEquals(url.searchParams.get('usuario_id'), `eq.${cliente}`);
    assertEquals(url.searchParams.get('select'), 'id');
    return Promise.resolve(response(guardado && recurso === 'metodos_pago' ? [{ id: 'guardado' }] : []));
  };
  try {
    assertEquals((await consultar()).status, 403);
    rol = 'administrador';
    assertEquals((await consultar('inválida')).status, 400);
    assertEquals(consultas, 0);
    forma = 'directo';
    origen = 'externo';
    assertEquals(await (await consultar()).json(), { forma_pago: 'directo', pagado: false, monto: 10500 });
    assertEquals(consultas, 1);
    forma = 'app';
    estado = 'pagado';
    assertEquals(await (await consultar()).json(), { forma_pago: 'app', pagado: true, monto: 10500 });
    assertEquals(consultas, 2);
    estado = 'pendiente';
    assertEquals((await (await consultar()).json()).metodo_pago, 'sin_registrar');
    guardado = true;
    assertEquals((await (await consultar()).json()).metodo_pago, 'sin_predeterminado');
    fuente = '12345';
    assertEquals(await (await consultar()).json(), {
      forma_pago: 'app', pagado: false, monto: 9400, revision: 3, metodo_pago: 'disponible',
    });
    forma = 'directo';
    origen = 'app';
    assertEquals(await (await consultar()).json(), {
      forma_pago: 'directo', pagado: false, monto: 9400, revision: 3,
      metodo_pago: 'disponible', cambio_a_app: true,
    });
    intentoPendiente = true;
    assertEquals((await (await consultar()).json()).cambio_a_app, undefined);
    intentoPendiente = false;
    fuente = null;
    assertEquals(await (await consultar()).json(), {
      forma_pago: 'directo', pagado: false, monto: 10500, revision: 3,
      metodo_pago: 'sin_predeterminado',
    });
    estado = 'pagado';
    assertEquals(await (await consultar()).json(), { forma_pago: 'directo', pagado: true, monto: 10500 });
  } finally {
    globalThis.fetch = original;
  }
});

Deno.test('finalizar Admin solo cambia Pago directo si se confirma la cotización', async () => {
  const original = globalThis.fetch;
  const id = '22222222-2222-4222-8222-222222222222';
  let rol = 'usuario';
  let cambio = false;
  let llamadas = 0;
  globalThis.fetch = (input, init) => {
    const recurso = new URL(String(input)).pathname.split('/').at(-1);
    if (recurso === 'user') return Promise.resolve(response({ id: actor }));
    if (recurso === 'usuarios') return Promise.resolve(response({ rol }));
    llamadas++;
    assertEquals(recurso, cambio
      ? 'solicitud_finalizar_cambio_pago_admin_v1' : 'solicitud_finalizar_admin_v1');
    assertEquals(JSON.parse(String(init?.body)), {
      p_actor: actor, p_id: id, p_profesional_id: null,
      ...(cambio ? { p_revision: 3, p_centavos: 940000 } : {}),
    });
    return Promise.resolve(response(true));
  };
  const finalizar = (datos = {}) => manejarSolicitud(new Request('http://local', {
    method: 'POST', headers: { Authorization: 'Bearer sesion' },
    body: JSON.stringify({ accion: 'finalizar_admin', id, ...datos }),
  }));
  try {
    const confirmacion = { cambiar_pago_app: true, revision: 3, monto_centavos: 940000 };
    assertEquals((await finalizar(confirmacion)).status, 403);
    rol = 'administrador';
    assertEquals((await finalizar({ cambiar_pago_app: true })).status, 400);
    assertEquals(llamadas, 0);
    assertEquals(await (await finalizar()).json(), true);
    cambio = true;
    assertEquals(await (await finalizar(confirmacion)).json(), true);
    assertEquals(llamadas, 2);
  } finally {
    globalThis.fetch = original;
  }
});

Deno.test('solo admin guarda un marcador y se usa el actor de su sesión', async () => {
  const original = globalThis.fetch;
  const id = '22222222-2222-4222-8222-222222222222';
  let rol = 'proveedor';
  let cambios = 0;
  globalThis.fetch = (input, init) => {
    const recurso = new URL(String(input)).pathname.split('/').at(-1);
    if (recurso === 'user') return Promise.resolve(response({ id: actor }));
    if (recurso === 'usuarios') return Promise.resolve(response({ rol }));
    assertEquals(recurso, 'solicitud_guardar_marcador_admin_v1');
    assertEquals(JSON.parse(String(init?.body)), {
      p_actor: actor, p_id: id, p_marcador: 'revision', p_activo: true,
      p_motivo: 'Seguimiento', p_version: 0, p_idempotencia: id,
    });
    cambios++;
    return Promise.resolve(response({ solicitud_id: id, revision_activa: true, cambio_activo: false, version: 1 }));
  };
  const guardar = (version = 0) => manejarSolicitud(new Request('https://function.example', {
    method: 'POST', headers: { Authorization: 'Bearer token-prueba' },
    body: JSON.stringify({ accion: 'marcador_operativo', marcador: 'revision', activo: true,
      motivo: 'Seguimiento', id, operacion_id: id, version, actor_id: id }),
  }));
  try {
    assertEquals((await guardar()).status, 403);
    rol = 'administrador';
    assertEquals((await guardar(-1)).status, 400);
    assertEquals(cambios, 0);
    assertEquals(await (await guardar()).json(), {
      solicitud_id: id, revision_activa: true, cambio_activo: false, version: 1,
    });
    assertEquals(cambios, 1);
  } finally {
    globalThis.fetch = original;
  }
});

Deno.test('historial combinado consulta fuentes y marcadores para un administrador', async () => {
  const original = globalThis.fetch;
  const solicitud = '22222222-2222-4222-8222-222222222222';
  const proveedora = '33333333-3333-4333-8333-333333333333';
  const consultar = (id: string) => manejarSolicitud(new Request('http://local', { method: 'POST',
    headers: { Authorization: 'Bearer sesion' },
    body: JSON.stringify({ accion: 'historial_admin', id }),
  }));
  let rol = 'proveedor';
  let confirmadaEn: string | null = '2026-11-08T20:10:00+00:00';
  let conMarcador = true;
  let conFacturas = true;
  const consultas = new Set<string>();
  globalThis.fetch = (input, init) => {
    const url = new URL(String(input));
    const recurso = url.pathname.split('/').at(-1)!;
    consultas.add(recurso);
    if (recurso === 'user') return Promise.resolve(response({ id: actor }));
    if (recurso === 'usuarios' && url.searchParams.get('select') === 'rol') {
      return Promise.resolve(response({ rol }));
    }
    if (recurso === 'solicitudes_servicio') {
      assertEquals(url.searchParams.get('id'), `eq.${solicitud}`);
      return Promise.resolve(response([{ creado_en: '2026-11-08T20:05:00', tipo: 'app' }]));
    }
    if (recurso === 'solicitud_estado_eventos') {
      assertEquals(url.searchParams.get('solicitud_id'), `eq.${solicitud}`);
      return Promise.resolve(response([{ id: 'evento', accion: 'aceptar', actor_id: proveedora,
        ocurrido_en: '2026-11-08T20:40:00+00:00' }]));
    }
    if (recurso === 'solicitud_marcador_eventos') {
      assertEquals(url.searchParams.get('solicitud_id'), `eq.${solicitud}`);
      return Promise.resolve(response(conMarcador ? [{
        id: 'marca', marcador: 'revision', activo_nuevo: true, actor_id: actor,
        ocurrido_en: '2026-11-08T20:15:00+00:00', origen: 'manual', motivo: 'Seguimiento',
      }] : []));
    }
    if (recurso === 'solicitud_facturacion') {
      return Promise.resolve(response(conFacturas ? [{
        id: 'primera', facturado_en: '2026-11-08T21:00:00+00:00',
        facturado_por: actor, desmarcado_en: '2026-11-08T22:00:00+00:00',
        desmarcado_por: actor, motivo_desmarcado: 'Marcada por error',
      }, {
        id: 'segunda', facturado_en: '2026-11-08T23:00:00+00:00',
        facturado_por: actor, desmarcado_en: null,
      }] : []));
    }
    if (recurso === 'solicitud_confirmaciones_whatsapp') {
      assertEquals(url.searchParams.get('solicitud_id'), `eq.${solicitud}`);
      assertEquals(url.searchParams.get('select'), 'confirmado_en');
      return Promise.resolve(response(confirmadaEn ? [{ confirmado_en: confirmadaEn }] : []));
    }
    if (recurso === 'solicitud_finanzas_historial') {
      assertEquals(url.searchParams.get('solicitud_id'), `eq.${solicitud}`);
      return Promise.resolve(response([{ revision: 1, entradas: { datos: {}, items: [] },
        resultados: {}, autor_id: actor, motivo: 'Creación', creado_en: '2026-11-08T20:05:00+00:00' }]));
    }
    assertEquals(recurso, 'usuarios');
    return Promise.resolve(response([
      { id: proveedora, nombres: 'Laura', apellidos: 'Méndez', rol: 'proveedor' },
      { id: actor, nombres: 'Equipo', apellidos: 'Hulp', rol: 'administrador' },
    ]));
  };
  try {
    assertEquals((await consultar(solicitud)).status, 403);
    assertEquals([...consultas], ['user', 'usuarios']);
    rol = 'administrador';
    assertEquals((await consultar('inválido')).status, 400);
    assertEquals([...consultas], ['user', 'usuarios']);
    const result = await consultar(solicitud);
    assertEquals(result.status, 200);
    const { creacion, eventos, revisiones } = await result.json();
    assertEquals(creacion, { fecha: '2026-11-08T20:05:00Z', tipo: 'app' });
    assertEquals(eventos[0].autor, { nombre: 'Laura Méndez', rol: 'proveedor' });
    assertEquals(eventos[0].actor_id, undefined);
    assertEquals(eventos[1], {
      id: 'marca', accion: 'marcador_revision_activado', fecha: '2026-11-08T20:15:00+00:00',
      detalles: { origen: 'manual', motivo: 'Seguimiento' },
      autor: { nombre: 'Equipo Hulp', rol: 'administrador' },
    });
    assertEquals(eventos[2], {
      id: `whatsapp:${solicitud}`, accion: 'confirmar_whatsapp', fecha: confirmadaEn,
      autor: { rol: 'administrador' },
    });
    assertEquals(revisiones[0].autor, { nombre: 'Equipo Hulp', rol: 'administrador' });
    assertEquals(revisiones[0].autor_id, undefined);
    assertEquals(eventos.slice(3).map((evento: { id: string; accion: string }) =>
      [evento.id, evento.accion]), [
      ['factura:primera', 'facturar'],
      ['factura:segunda', 'facturar'],
      ['factura-desmarcada:primera', 'desmarcar_factura'],
    ]);
    assertEquals(eventos[5].detalles, { motivo: 'Marcada por error' });
    assertEquals(eventos[5].autor, { nombre: 'Equipo Hulp', rol: 'administrador' });
    confirmadaEn = null;
    conMarcador = false;
    conFacturas = false;
    const pendiente = await consultar(solicitud);
    assertEquals(pendiente.status, 200);
    assertEquals((await pendiente.json()).eventos, [eventos[0]]);
  } finally {
    globalThis.fetch = original;
  }
});

Deno.test('preflight permite las cabeceras de Flutter/PostgREST sin consultar datos', async () => {
  const original = globalThis.fetch;
  globalThis.fetch = () => { throw new Error('OPTIONS no debe consultar el backend'); };
  try {
    const r = await manejarSolicitud(new Request('http://local', { method: 'OPTIONS',
      headers: { Origin: 'http://localhost:52802',
        'Access-Control-Request-Method': 'POST',
        'Access-Control-Request-Headers': 'accept-profile,content-profile,authorization,apikey,content-type,x-client-info,prefer,range,range-unit' },
    }));
    assertEquals(r.status, 200);
    assertEquals(r.headers.get('Access-Control-Allow-Origin'), '*');
    assert(r.headers.get('Access-Control-Allow-Methods')?.includes('POST'));
    const allowed = r.headers.get('Access-Control-Allow-Headers')!.split(',').map((h) => h.trim());
    for (const header of ['accept-profile', 'content-profile', 'authorization', 'apikey', 'content-type', 'x-client-info', 'prefer', 'range', 'range-unit']) {
      assert(allowed.includes(header), header);
    }
  } finally { globalThis.fetch = original; }
});

for (const [table, query] of [
  ['solicitudes_servicio', 'select=%2A'],
  ['vw_solicitudes_servicios_completa', 'select=%2A&cliente_nombre_completo=ilike.%25%25&order=fecha.desc.nullslast'],
]) {
  Deno.test(`Admin lee ${table} con cabeceras normales y Prefer heredado`, async () => {
    const original = globalThis.fetch;
    globalThis.fetch = (input, init) => {
      const url = String(input);
      if (url.includes('/auth/v1/user')) return Promise.resolve(response({ id: actor }));
      if (url.includes('/rest/v1/usuarios')) return Promise.resolve(response({ rol: 'administrador' }));
      assertEquals(new URL(url).pathname, `/rest/v1/${table}`);
      assertEquals(new URL(url).searchParams.get('select'), '*');
      assertEquals(new Headers(init?.headers).get('Prefer'), 'return=representation');
      assertEquals(new Headers(init?.headers).get('Range'), '0-9');
      if (table.startsWith('vw_')) {
        assertEquals(new URL(url).searchParams.get('cliente_nombre_completo'), 'ilike.%%');
        assertEquals(new URL(url).searchParams.get('order'), 'fecha.desc.nullslast');
      }
      return Promise.resolve(new Response('[{"id":"solicitud"}]', { headers: { 'Content-Range': '0-0/1' } }));
    };
    try {
      const r = await manejarSolicitud(new Request('http://local', { method: 'POST',
        headers: { Authorization: 'Bearer sesion', Origin: 'http://localhost:52802' },
        body: JSON.stringify({ accion: 'rest', tabla: table, metodo: 'GET', query,
          headers: { Prefer: 'nullreturn=representation', Range: '0-9', 'Accept-Profile': 'public' } }),
      }));
      assertEquals(r.status, 200);
      assertEquals(r.headers.get('Access-Control-Allow-Origin'), '*');
      assertEquals(r.headers.get('Content-Range'), '0-0/1');
      assertEquals(await r.json(), [{ id: 'solicitud' }]);
    } finally { globalThis.fetch = original; }
  });
}

Deno.test('proveedora recibe ingreso guardado, sin precio acordado ni notas', async () => {
  const original = globalThis.fetch;
  let consulta = '';
  globalThis.fetch = (input) => {
    const url = String(input);
    if (url.includes('/auth/v1/user')) return Promise.resolve(response({ id: actor }));
    if (url.includes('/rest/v1/usuarios')) return Promise.resolve(response({ rol: 'proveedor' }));
    consulta = url;
    return Promise.resolve(response([{ id: 'solicitud', finanzas_version: 1, precio: 120000,
      pago_proveedor: 86400, informacion_adicional: 'secreto', notas_cliente: 'privado' }]));
  };
  try {
    const r = await manejarSolicitud(new Request('http://local', { method: 'POST',
      headers: { Authorization: 'Bearer sesion' },
      body: JSON.stringify({ accion: 'rest', tabla: 'solicitudes_servicio', metodo: 'GET', query: 'select=*&estado=eq.entrantes' }),
    }));
    assertEquals(r.status, 200);
    const row = (await r.json())[0];
    assertEquals(row.pago_proveedor, 86400);
    assert(!('precio' in row)); assert(!('notas_cliente' in row)); assert(!('informacion_adicional' in row));
    assert(new URL(consulta).searchParams.get('and')?.includes(`profesional_id.eq.${actor}`));
  } finally { globalThis.fetch = original; }
});

Deno.test('consulta histórica conserva precio y oculta las notas', async () => {
  const original = globalThis.fetch;
  globalThis.fetch = (input) => Promise.resolve(response(String(input).includes('/auth/v1/user') ? { id: actor }
    : String(input).includes('/rest/v1/usuarios') ? { rol: 'proveedor' }
    : [{ id: 'historica', precio: 180000, finanzas_version: null, informacion_adicional: 'privado' }]));
  try {
    const r = await manejarSolicitud(new Request('http://local', { method: 'POST', headers: { Authorization: 'Bearer sesion' },
      body: JSON.stringify({ accion: 'rest', tabla: 'solicitudes_servicio', metodo: 'GET', query: 'select=*' }) }));
    const row = (await r.json())[0];
    assertEquals(row.precio, 180000); assert(!('informacion_adicional' in row));
  } finally { globalThis.fetch = original; }
});

Deno.test('sesión inválida y filtros sobre notas privadas se rechazan', async () => {
  const original = globalThis.fetch;
  globalThis.fetch = () => Promise.resolve(response({ message: 'Sesión inválida' }, 401));
  try {
    const r = await manejarSolicitud(new Request('http://local', { method: 'POST', headers: { Authorization: 'Bearer invalida' }, body: '{}' }));
    assertEquals(r.status, 401);
    globalThis.fetch = (input) => Promise.resolve(response(String(input).includes('/auth/v1/user') ? { id: actor } : { rol: 'proveedor' }));
    const denied = await manejarSolicitud(new Request('http://local', { method: 'POST', headers: { Authorization: 'Bearer sesion' },
      body: JSON.stringify({ accion: 'rest', tabla: 'solicitudes_servicio', metodo: 'GET', query: 'select=*&informacion_adicional=eq.secreto' }) }));
    assertEquals(denied.status, 403);
  } finally { globalThis.fetch = original; }
});


for (const medio of ['CARD', 'NEQUI', 'DAVIPLATA', 'BANCOLOMBIA_TRANSFER', 'NEQUI_PAGADO']) {
  Deno.test(`cotización ${medio}: recargo Wompi y respeto del pago histórico`, async () => {
    const original = globalThis.fetch;
    let cotizaciones = 0;
    globalThis.fetch = (input, init) => {
      const url = String(input);
      if (url.includes('/auth/v1/user')) return Promise.resolve(response({ id: actor }));
      if (url.includes('/rest/v1/usuarios')) return Promise.resolve(response({ rol: 'administrador' }));
      if (url.includes('/rest/v1/solicitudes_servicio')) return Promise.resolve(response({
        usuario_id: actor, estado_pago: medio === 'NEQUI_PAGADO' ? 'pagado' : 'pendiente', aplica_wompi: false,
      }));
      if (url.includes('/rest/v1/tarjetas_guardadas')) return Promise.resolve(response(medio === 'CARD' ? { id: 'tarjeta' } : null));
      if (url.includes('/rest/v1/metodos_pago')) return Promise.resolve(response({ tipo: medio }));
      assertEquals(new URL(url).pathname, '/rest/v1/rpc/solicitud_cobro_cotizar_v1');
      const args = JSON.parse(String(init?.body));
      assertEquals(args.p_tarjeta, medio !== 'NEQUI_PAGADO');
      assertEquals(args.p_actor, actor);
      cotizaciones++;
      return Promise.resolve(response({ version: 1, recargo: args.p_tarjeta ? 676.6 : 0 }));
    };
    try {
      const r = await manejarSolicitud(new Request('http://local', { method: 'POST',
        headers: { Authorization: 'Bearer sesion' },
        body: JSON.stringify({ accion: 'cotizar_cobro', id: 'solicitud',
          fuente: medio === 'BANCOLOMBIA_TRANSFER' ? null : 123 }),
      }));
      assertEquals(r.status, 200);
      assertEquals(cotizaciones, 1);
    } finally { globalThis.fetch = original; }
  });
}

Deno.test('cotización rechaza fuente ajena incluso con recargo Wompi universal', async () => {
  const original = globalThis.fetch;
  globalThis.fetch = (input) => {
    const url = String(input);
    if (url.includes('/auth/v1/user')) return Promise.resolve(response({ id: actor }));
    if (url.includes('/rest/v1/usuarios')) return Promise.resolve(response({ rol: 'administrador' }));
    if (url.includes('/rest/v1/solicitudes_servicio')) return Promise.resolve(response({ usuario_id: actor, estado_pago: 'pendiente' }));
    if (url.includes('/rest/v1/tarjetas_guardadas') || url.includes('/rest/v1/metodos_pago')) return Promise.resolve(response(null));
    throw new Error('No debe cotizar con una fuente ajena');
  };
  try {
    const r = await manejarSolicitud(new Request('http://local', { method: 'POST',
      headers: { Authorization: 'Bearer sesion' },
      body: JSON.stringify({ accion: 'cotizar_cobro', id: 'solicitud', fuente: 999 }),
    }));
    assertEquals(r.status, 403);
  } finally { globalThis.fetch = original; }
});

for (const rol of ['usuario', 'proveedor']) {
 Deno.test(`desglose_app ${rol}: pagos del chat sin duplicar ni exponer finanzas privadas`, async () => {
  const original = globalThis.fetch;
  globalThis.fetch = (input) => {
   const url = String(input);
   if (url.includes('/auth/v1/user')) return Promise.resolve(response({ id: actor }));
   if (url.includes('/rest/v1/usuarios')) return Promise.resolve(response({ rol }));
   if (url.includes('/rpc/solicitud_finanzas_leer')) return Promise.resolve(response({ version:1,
    precio:10000, materiales_total:3000, ajuste_iva_valor:532, wompi_valor:676.6,
    total_cliente:14208.6, items:[], pago_proveedor:7200, adelanto_proveedor:2000, saldo_transferir:5200 }));
   if (url.includes('/rest/v1/transacciones')) return Promise.resolve(response([{monto:3150,recibo_id:'recibo'}]));
   if (url.includes('/rest/v1/recibos')) return Promise.resolve(response([{id:'recibo',titulo:'Grifos'}]));
   if (url.includes('/rest/v1/solicitudes_servicio')) {
    assertEquals(new URL(url).searchParams.get('select'), 'adelanto_motivo');
    return Promise.resolve(response({adelanto_motivo:'Para su pasaje'}));
   }
   throw new Error(url);
  };
  try {
   const r=await manejarSolicitud(new Request('http://local',{method:'POST',headers:{Authorization:'Bearer sesion'},
    body:JSON.stringify({accion:'desglose_app',id:'solicitud'})}));
   assertEquals(r.status,200); const d=await r.json();
   if(rol==='usuario') { assertEquals(d.total_cliente,14208.6); assertEquals(d.pagos_realizados,3150);
    assertEquals(d.saldo_pendiente,11058.6); assertEquals(d.pago_proveedor,undefined); }
   else { assertEquals(d.saldo_transferir,5200); assertEquals(d.recibos_pagados,[{titulo:'Grifos'}]);
    assertEquals(d.total_cliente,undefined); assertEquals(d.pagos,undefined); assertEquals(d.wompi_valor,undefined);
    assertEquals(d.adelanto_motivo,'Para su pasaje'); assertEquals(d.adelanto_concepto,undefined); }
  } finally { globalThis.fetch=original; }
 });
}
Deno.test('desglose_app rechaza solicitud ajena antes de consultar pagos',async()=>{
 const original=globalThis.fetch;
 globalThis.fetch=(input)=>{
  const url=String(input);
  if(url.includes('/auth/v1/user'))return Promise.resolve(response({id:actor}));
  if(url.includes('/rest/v1/usuarios'))return Promise.resolve(response({rol:'usuario'}));
  if(url.includes('/rpc/solicitud_finanzas_leer'))return Promise.resolve(response({message:'Acceso no autorizado',code:'42501'},403));
  throw new Error('No debe consultar datos privados');
 };
 try {const r=await manejarSolicitud(new Request('http://local',{method:'POST',headers:{Authorization:'Bearer sesion'},body:JSON.stringify({accion:'desglose_app',id:'ajena'})}));
  assertEquals(r.status,400); assertEquals((await r.json()).code,'42501');
 }finally{globalThis.fetch=original;}
});
