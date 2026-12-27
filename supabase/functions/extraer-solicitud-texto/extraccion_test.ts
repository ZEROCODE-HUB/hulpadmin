import { deepEqual, equal, match, doesNotMatch } from 'node:assert/strict';
import { test } from 'node:test';
import { extraer, modeloPredeterminado } from './extraccion.ts';

const varios = `[10:12 a. m.] Cliente Ejemplo (+57 300 555 0000): Necesito limpieza el martes 15 de 4 horas, el miércoles 16 de 4 horas y el jueves 17 de 8 horas
[10:13 a. m.] Cliente Ejemplo: Los tres días a las 8am
[10:13 a. m.] Cliente Ejemplo: Calle 140 #12-30, Laureles
[10:14 a. m.] Cliente Ejemplo: Si puede ser la misma persona los tres días mejor`;

test('usa fechas y horas normalizadas por Claude y separa la hora del encabezado', async () => {
  const peticion: typeof fetch = async (_, init) => {
    const entrada = JSON.parse(JSON.parse(String(init?.body)).messages[0].content);
    match(entrada.chat, /Calle 140 #12-30, Laureles/);
    return Response.json({
      stop_reason: 'end_turn',
      content: [{ type: 'text', text: JSON.stringify({
        campos: {
          hora: { valor: '08:00', linea: 2, revisar: false },
          ciudad: { valor: 'Medellín', linea: 3, revisar: false },
          direccion: { valor: 'Calle 140 #12-30, Laureles', linea: 3, revisar: false },
        },
        fechas: [
          ['2026-12-15', '4'],
          ['2026-12-16', '4'],
          ['2026-12-17', '8'],
        ].map(([fecha, duracion]) => ({ fecha, hora: '08:00', duracion, linea: 1, revisar: false })),
        misma_proveedora: true,
        conflicto: false,
      }) }],
    });
  };
  const r = await extraer(varios, '2026-12-01', { apiKey: 'ficticia' }, peticion);
  deepEqual(r.fechas.map((f) => [f.fecha, f.hora, f.duracion]), [
    ['2026-12-15', '08:00', '4'],
    ['2026-12-16', '08:00', '4'],
    ['2026-12-17', '08:00', '8'],
  ]);
  equal(r.campos.ciudad?.valor, 'Medellín');
  equal(r.campos.ciudad?.revisar, false);
  equal(r.campos.direccion?.valor, 'Calle 140 #12-30, Laureles');
  equal(r.misma_proveedora, true);
});

test('una conversación sin hora ni duración deja los campos pendientes', async () => {
  const peticion: typeof fetch = async () => Response.json({
    stop_reason: 'end_turn',
    content: [{ type: 'text', text: JSON.stringify({
      campos: {},
      fechas: [{ fecha: '2026-12-15', hora: null, duracion: null, linea: 1, revisar: false }],
    }) }],
  });
  const r = await extraer('[9:42 a. m.] Cliente: Quiero limpieza el martes 15',
    '2026-12-01', { apiKey: 'ficticia' }, peticion);
  equal(r.campos.hora, undefined);
  equal(r.campos.duracion, undefined);
  equal(r.fechas[0].hora, null);
  equal(r.fechas[0].revisar, false);
});

test('no extrae fechas ni horas si Claude no está disponible', async () => {
  const r = await extraer('Limpieza el 27de diciembre a las 5:30pm', '2026-12-20', {});
  equal(r.fechas.length, 0);
  equal(r.campos.hora, undefined);
  match(r.aviso ?? '', /Claude no está configurado/);
});

test('valida el formato calendario de la fecha devuelta por Claude', async () => {
  const peticion: typeof fetch = async () => Response.json({
    stop_reason: 'end_turn',
    content: [{ type: 'text', text: JSON.stringify({
      campos: {},
      fechas: [{ fecha: '2027-02-30', hora: '08:00', linea: 1, revisar: false }],
    }) }],
  });
  const r = await extraer('Limpieza el martes 15', '2026-12-20', { apiKey: 'ficticia' }, peticion);
  equal(r.aviso, null);
  equal(r.fechas[0].fecha, null);
  equal(r.fechas[0].revisar, true);
});

test('usa las fechas que Claude normaliza y no envía fechas preprocesadas', async () => {
  const peticion: typeof fetch = async (_, init) => {
    const entrada = JSON.parse(JSON.parse(String(init?.body)).messages[0].content);
    equal(entrada.fecha_civil_bogota, '2026-12-01');
    match(entrada.chat, /el 15 y el martes a las 8am/);
    equal('fechas_incompletas' in entrada, false);
    return Response.json({
      stop_reason: 'end_turn',
      content: [{ type: 'text', text: JSON.stringify({
        campos: {},
        fechas: ['2026-12-15', '2026-12-22'].map((fecha) =>
          ({ fecha, hora: '08:00', servicio: 'Limpieza', duracion: '4', linea: 1, revisar: false })),
      }) }],
    });
  };
  const r = await extraer('Necesito limpieza el 15 y el martes a las 8am',
    '2026-12-01', { apiKey: 'ficticia' }, peticion);
  equal(r.aviso, null);
  deepEqual(r.fechas.map((f) => [f.fecha, f.hora, f.revisar]), [
    ['2026-12-15', '08:00', false],
    ['2026-12-22', '08:00', false],
  ]);
});

test('Claude recibe la fecha original del mensaje y el historial de direcciones produce conflicto', async () => {
  const peticion: typeof fetch = async (_, init) => {
    const entrada = JSON.parse(JSON.parse(String(init?.body)).messages[0].content);
    match(entrada.chat, /14\/12\/2026, 9:14 a\. m\./);
    match(entrada.chat, /Calle 20 #10-17/);
    match(entrada.chat, /Calle 19 #5-15/);
    return Response.json({
      stop_reason: 'end_turn',
      content: [{ type: 'text', text: JSON.stringify({
        campos: {
          hora: { valor: '10:00', linea: 1, revisar: false },
          direccion: { valor: 'Calle 20 #10-17', linea: 2, revisar: true },
        },
        fechas: [{ fecha: '2026-12-15', hora: '10:00', servicio: 'Limpieza',
          duracion: null, linea: 1, revisar: false }],
        conflicto: true,
      }) }],
    });
  };
  const r = await extraer('[14/12/2026, 9:14 a. m.] Cliente: Limpieza mañana a las 10am\nCalle 20 #10-17\nCalle 19 #5-15',
    '2026-12-01', { apiKey: 'ficticia' }, peticion);
  equal(r.fechas[0].fecha, '2026-12-15');
  equal(r.conflicto, true);
});

test('pide salida estructurada a Haiku y conserva campos no temporales si falla Claude', async () => {
  const peticion: typeof fetch = async (_, init) => {
    const cuerpo = JSON.parse(String(init?.body));
    equal(cuerpo.model, modeloPredeterminado);
    equal(cuerpo.output_config.format.type, 'json_schema');
    const chat = cuerpo.messages[0].content;
    doesNotMatch(chat, /300 555|Cliente Ejemplo/);
    match(chat, /Calle 140 #12-30, Laureles/);
    match(chat, /Los tres días a las 8am/);
    return new Response(null, { status: 429 });
  };
  const r = await extraer(varios, '2026-12-01', { apiKey: 'ficticia' }, peticion);
  equal(r.fechas.length, 0);
  equal(r.campos.duracion?.valor, '4');
  equal(r.campos.ciudad, undefined);
  equal(r.campos.direccion, undefined);
  match(r.aviso ?? '', /Claude no pudo/);
});

test('incorpora una corrección respaldada por Claude con el teléfono local', async () => {
  const chat = '[14/12/2026, 9:14 a. m.] Cliente (+57 300 555 0000): Limpieza mañana a las 8am\nMejor a mediodía';
  const peticion: typeof fetch = async () => Response.json({
    stop_reason: 'end_turn',
    content: [{ type: 'text', text: JSON.stringify({
      campos: { hora: { valor: '12:00', linea: 2, revisar: false } },
      fechas: [{ fecha: '2026-12-15', hora: '12:00', servicio: 'Limpieza',
        duracion: null, linea: 2, revisar: false }],
      conflicto: false,
      misma_proveedora: false,
    }) }],
  });
  const r = await extraer(chat, '2026-12-14', { apiKey: 'ficticia' }, peticion);
  equal(r.campos.telefono?.valor, '+57 300 555 0000');
  equal(r.campos.hora?.valor, '12:00');
  equal(r.fechas[0].hora, '12:00');
  equal(r.aviso, null);
});

test('Claude vincula el servicio común y las jornadas con referencias del catálogo activo', async () => {
  const catalogo = [
    { id: 'id-interno-tuberias', nombre: 'Limpieza tuberías - 4horas', tiempo: '2 Hrs' },
    { id: 'id-interno-aseo', nombre: 'Limpieza general - 4 horas', tiempo: '4 Hrs' },
  ];
  let llamadas = 0;
  const peticion: typeof fetch = async (_, init) => {
    llamadas++;
    const cuerpo = JSON.parse(String(init?.body));
    const entrada = JSON.parse(cuerpo.messages[0].content);
    deepEqual(entrada.catalogo_activo, [
      [1, 'Limpieza tuberías - 4horas', '2 Hrs'],
      [2, 'Limpieza general - 4 horas', '4 Hrs'],
    ]);
    doesNotMatch(JSON.stringify(entrada), /id-interno|300 555|Cliente Ejemplo/);
    match(cuerpo.system, /sinónimos locales/);
    return Response.json({
      stop_reason: 'end_turn',
      content: [{ type: 'text', text: JSON.stringify({
        campos: { servicio: { valor: 'Destapar los desagües', linea: 1, revisar: true } },
        coincidencias_servicio: { referencias: [1, 99, 1, '2'], revisar: false },
        fechas: [{ fecha: '2026-12-15', hora: null, servicio: 'Destapar los desagües',
          duracion: null, linea: 1, revisar: false,
          coincidencias_servicio: { referencias: [1], revisar: true } }],
      }) }],
    });
  };
  const r = await extraer('[9:14 a. m.] Cliente Ejemplo (+57 300 555 0000): Destapar los desagües el 15 de diciembre',
    '2026-12-01', { apiKey: 'ficticia', catalogo }, peticion);
  equal(llamadas, 1);
  equal(r.campos.duracion, undefined);
  deepEqual(r.coincidencias_servicio, { ids: ['id-interno-tuberias'], revisar: true });
  deepEqual(r.fechas[0].coincidencias_servicio, { ids: ['id-interno-tuberias'], revisar: true });
});

test('el endpoint verifica la sesión y exige el rol administrador antes de leer el chat', async (t) => {
  let atender: ((request: Request) => Promise<Response>) | undefined;
  const peticiones: string[] = [];
  Object.defineProperty(globalThis, 'Deno', {
    configurable: true,
    value: {
      serve: (callback: typeof atender) => atender = callback,
      env: { get: (campo: string) => campo === 'SUPABASE_URL' ? 'https://test.invalid' : 'ficticia' },
    },
  });
  t.after(() => Reflect.deleteProperty(globalThis, 'Deno'));
  t.mock.method(globalThis, 'fetch', async (url: string) => {
    peticiones.push(url);
    if (url.endsWith('/auth/v1/user')) return Response.json({ id: '11111111-1111-4111-8111-111111111111' });
    if (url.includes('/rest/v1/usuarios')) return Response.json([{ rol: 'usuario' }]);
    throw new Error('Una persona sin permiso no debe llegar a Claude.');
  });
  await import('./index.ts');
  const url = 'https://test.invalid/functions/v1/extraer-solicitud-texto';
  const anonima = await atender!(new Request(url, { method: 'POST', body: 'inválido' }));
  equal(anonima.status, 401);
  equal(peticiones.length, 0);
  const cliente = await atender!(new Request(url, {
    method: 'POST', headers: { Authorization: 'Bearer prueba' }, body: 'inválido',
  }));
  equal(cliente.status, 403);
  equal(peticiones.length, 2);
});
