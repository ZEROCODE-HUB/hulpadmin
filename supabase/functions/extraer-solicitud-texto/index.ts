import { extraer, maxTexto } from './extraccion.ts';
import type { ServicioCatalogo } from './extraccion.ts';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const respuesta = (body: unknown, status = 200) =>
  Response.json(body, { status, headers: cors });

async function leerPeticion(req: Request) {
  const limite = maxTexto * 6 + 100;
  const lector = req.body?.getReader();
  if (!lector) return null;
  const decoder = new TextDecoder('utf-8', { fatal: true });
  let texto = '';
  let bytes = 0;
  while (true) {
    const dato = await lector.read();
    if (dato.done) break;
    bytes += dato.value.byteLength;
    if (bytes > limite) {
      await lector.cancel();
      return null;
    }
    texto += decoder.decode(dato.value, { stream: true });
  }
  return JSON.parse(texto + decoder.decode());
}

async function cargarCatalogo(url: string, apikey: string) {
  const catalogo: ServicioCatalogo[] = [];
  const limite = 250;
  const signal = AbortSignal.timeout(5000);
  for (let offset = 0; ; offset += limite) {
    const pagina = await fetch(
      `${url}/rest/v1/servicios?select=id,nombre,tiempo&estado=eq.activo&order=nombre,id&limit=${limite}&offset=${offset}`,
      { headers: { apikey, Authorization: `Bearer ${apikey}` }, signal },
    );
    if (!pagina.ok) throw new Error('catalogo');
    const filas: ServicioCatalogo[] = await pagina.json();
    catalogo.push(...filas);
    if (filas.length < limite) return catalogo;
  }
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return respuesta({ message: 'Método no permitido.' }, 405);
  const auth = req.headers.get('Authorization');
  if (!auth?.startsWith('Bearer ')) return respuesta({ message: 'Se requiere sesión.' }, 401);
  try {
    const url = Deno.env.get('SUPABASE_URL')!;
    const apikey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const sesion = await fetch(`${url}/auth/v1/user`, {
      headers: { apikey, Authorization: auth },
      signal: AbortSignal.timeout(5000),
    });
    if (!sesion.ok) return respuesta({ message: 'Sesión inválida.' }, 401);
    const { id } = await sesion.json();
    if (typeof id !== 'string' || !/^[0-9a-f-]{36}$/i.test(id)) {
      return respuesta({ message: 'Sesión inválida.' }, 401);
    }
    const perfil = await fetch(`${url}/rest/v1/usuarios?id=eq.${id}&select=rol&limit=1`, {
      headers: { apikey, Authorization: `Bearer ${apikey}` },
      signal: AbortSignal.timeout(5000),
    });
    if (!perfil.ok) return respuesta({ message: 'No se pudo verificar el permiso.' }, 503);
    const [usuario] = await perfil.json();
    if (usuario?.rol !== 'administrador') return respuesta({ message: 'Sin permiso.' }, 403);

    let entrada;
    try {
      entrada = await leerPeticion(req);
    } catch {
      return respuesta({ message: 'Formato de solicitud inválido.' }, 400);
    }
    const texto = typeof entrada?.texto === 'string' ? entrada.texto.trim() : '';
    if (!texto || texto.length > maxTexto) {
      return respuesta({ message: 'Pega un chat de hasta 12.000 caracteres.' }, 400);
    }
    const hoy = new Intl.DateTimeFormat('sv-SE', { timeZone: 'America/Bogota' }).format(new Date());
    const apiKey = Deno.env.get('ANTHROPIC_API_KEY')?.trim();
    return respuesta(await extraer(texto, hoy, {
      apiKey,
      modelo: Deno.env.get('ANTHROPIC_MODEL'),
      catalogo: apiKey ? await cargarCatalogo(url, apikey).catch(() => undefined) : undefined,
    }));
  } catch {
    return respuesta({ message: 'No se pudo leer el chat. Puedes completar el formulario manualmente.' }, 503);
  }
});
