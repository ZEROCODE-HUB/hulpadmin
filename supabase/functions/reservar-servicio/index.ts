import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.119.0';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (req) => {
  const method = req.method.toUpperCase();
  if (method === 'OPTIONS') return new Response('ok', { headers: cors });
  const reply = (body: unknown, status: number) => new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json' },
  });
  if (method !== 'POST') return reply({ message: 'Método no permitido' }, 405);

  try {
    const client = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
    const { data: auth, error: sessionError } = await client.auth.getUser(token);
    if (sessionError || !auth.user) return reply({ message: 'Sesión inválida' }, 401);

    const input = await req.json().catch(() => null);
    if (!input || !['app', 'directo'].includes(input.forma_pago) ||
        typeof input.precio !== 'number' || !Number.isFinite(input.precio) || input.precio <= 0) {
      return reply({ message: 'Forma de pago o precio inválido' }, 400);
    }

    const { data, error } = await client.rpc('solicitud_crear_sprint4', {
      p_actor: auth.user.id,
      p_datos: {
        usuario_id: auth.user.id,
        forma_pago: input.forma_pago,
        servicio_id: input.servicio_id,
        notas_cliente: input.notas_cliente,
        fecha: input.fecha,
        hora: input.hora,
        ubicacion: input.ubicacion,
        ciudad_id: input.ciudad_id,
        direccion_usuario_id: input.direccion_usuario_id,
        latitud: input.latitud,
        longitud: input.longitud,
      },
      p_finanzas: { precio: input.precio },
      p_items: [],
      p_tipo: null,
    });
    if (error) {
      const status = error.code === 'PT409' ? 409 : error.code === '42501' ? 403 : 400;
      return reply({ message: error.message, code: error.code }, status);
    }
    return reply({ id: data.solicitud_id, ticket: data.ticket, forma_pago: input.forma_pago }, 201);
  } catch (error) {
    console.error('Fallo al reservar:', error);
    return reply({ message: 'No se pudo agendar el servicio' }, 500);
  }
});
