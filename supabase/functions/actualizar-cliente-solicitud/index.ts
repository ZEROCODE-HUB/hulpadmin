// Setup type definitions for built-in Supabase Runtime APIs
import 'jsr:@supabase/functions-js/edge-runtime.d.ts'
import { withSupabase } from 'jsr:@supabase/server@^1'

interface ReqPayload {
  usuarioId: string
  telefono: string
  correoElectronico: string
  direccion: string
  ciudad: string
  nombre_completo?: string
  nombres?: string
  apellidos?: string
  soloContacto?: boolean
}

const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

const errorResponse = (error: string, status: number) =>
  Response.json({ error }, { status })

export default {
  // El JWT de una sesión autenticada es obligatorio. `ctx.supabaseAdmin` es
  // provisto por el wrapper y nunca se expone al navegador.
  fetch: withSupabase({ auth: 'user' }, async (req, ctx) => {
    if (req.method !== 'POST') {
      return errorResponse('Método no permitido', 405)
    }

    let payload: ReqPayload
    try {
      payload = await req.json()
    } catch (_) {
      return errorResponse('El cuerpo debe ser JSON válido', 400)
    }

    const usuarioId = payload.usuarioId?.trim()
    const telefono = payload.telefono?.trim() ?? ''
    const correoElectronico = payload.correoElectronico?.trim().toLowerCase()
    const direccion = payload.direccion?.trim() ?? ''
    const ciudad = payload.ciudad?.trim()
    const soloContacto = payload.soloContacto === true
    const usaNombreCompleto = payload.nombre_completo !== undefined
    const usaNombreAnterior = payload.nombres !== undefined || payload.apellidos !== undefined
    const editarNombre = usaNombreCompleto || usaNombreAnterior
    const nombreRecibido = usaNombreCompleto
      ? payload.nombre_completo
      : typeof payload.nombres === 'string' && typeof payload.apellidos === 'string'
        ? [payload.nombres, payload.apellidos].join(' ')
        : undefined
    const nombreCompleto = typeof nombreRecibido === 'string'
      ? nombreRecibido.trim().replace(/\s+/g, ' ')
      : ''
    if (editarNombre && (!nombreCompleto || [...nombreCompleto].length > 200)) {
      return errorResponse('Ingresa un nombre completo de hasta 200 caracteres', 400)
    }

    if (!usuarioId || (correoElectronico && !emailPattern.test(correoElectronico))) {
      return errorResponse('Los datos del cliente no son válidos', 400)
    }

    if (!soloContacto && !ciudad) {
      return errorResponse('Debes seleccionar una ciudad', 400)
    }

    // El rol se consulta del servidor: nunca se acepta desde el cliente.
    const { data: operador, error: operadorError } = await ctx.supabaseAdmin
      .from('usuarios')
      .select('rol')
      .eq('id', ctx.userClaims!.id)
      .maybeSingle()

    if (operadorError) {
      console.error('No se pudo validar al operador', operadorError)
      return errorResponse('No se pudo validar la sesión', 500)
    }
    if (operador?.rol !== 'administrador') {
      return errorResponse('No tienes permiso para editar clientes', 403)
    }

    const { data: cliente, error: clienteError } = await ctx.supabaseAdmin
      .from('usuarios')
      .select('id, rol, nombre_completo, nombres, apellidos, correo_electronico, telefono, direccion, ciudad')
      .eq('id', usuarioId)
      .maybeSingle()

    if (clienteError) {
      console.error('No se pudo consultar al cliente', clienteError)
      return errorResponse('No se pudo consultar el cliente', 500)
    }
    if (!cliente) {
      return errorResponse('Cliente no encontrado', 404)
    }
    if (cliente.rol !== 'usuario') return errorResponse('El perfil no es un cliente', 400)
    if (!correoElectronico && cliente.correo_electronico) {
      return errorResponse('No se puede quitar un correo ya registrado', 400)
    }

    if (!soloContacto) {
      const { data: ciudadActiva, error: ciudadError } = await ctx.supabaseAdmin
        .from('ciudades')
        .select('id')
        .eq('nombre', ciudad)
        .eq('activo', true)
        .maybeSingle()

      if (ciudadError) {
        console.error('No se pudo validar la ciudad', ciudadError)
        return errorResponse('No se pudo validar la ciudad', 500)
      }
      if (!ciudadActiva) {
        return errorResponse('La ciudad seleccionada no está activa', 400)
      }
    }

    const correoNuevo = correoElectronico || null
    const correoCambio = (cliente.correo_electronico || null) !== correoNuevo
    const telefonoCambio = (cliente.telefono ?? '') !== telefono
    const direccionCambio = !soloContacto && (cliente.direccion ?? '') !== direccion
    const ciudadCambio = !soloContacto && (cliente.ciudad ?? '') !== ciudad
    const nombreCambio = editarNombre &&
      (cliente.nombre_completo ?? [cliente.nombres, cliente.apellidos].filter(Boolean).join(' ').trim()) !== nombreCompleto

    if (!correoCambio && !telefonoCambio && !direccionCambio && !ciudadCambio && !nombreCambio) {
      return Response.json({ ok: true, changed: false })
    }

    const { data: identidad, error: identidadError } = await ctx.supabaseAdmin.auth.admin.getUserById(usuarioId)
    if (identidadError || !identidad.user) return errorResponse('No se pudo consultar la identidad', 500)
    const celularQuickAdd = Boolean(identidad.user.app_metadata?.quick_add_request_id)
    const digitos = telefono.replace(/\D/g, '')
    const celular = digitos.length === 10 ? '57' + digitos : digitos
    const cambiarCelular = celularQuickAdd && telefonoCambio
    if (cambiarCelular && !/^573\d{9}$/.test(celular)) return errorResponse('Ingresa un celular colombiano de 10 dígitos', 400)
    if (cambiarCelular) {
      const { data: duplicado, error } = await ctx.supabaseAdmin.rpc('quick_add_buscar', { p_telefono: celular })
      if (error || (duplicado && duplicado.cliente.id !== usuarioId)) return errorResponse('Ese celular ya está registrado en otro perfil', 409)
    }

    // Todo cliente tiene una fila vinculada en Auth. También se sincroniza el
    // correo de los externos para conservar una sola fuente de verdad.
    if (correoCambio || cambiarCelular) {
      const { error: authError } = await ctx.supabaseAdmin.auth.admin
        .updateUserById(usuarioId, {
          ...(correoCambio ? { email: correoNuevo!, email_confirm: true } : {}),
          ...(cambiarCelular ? { phone: '+' + celular, phone_confirm: false } : {}),
        })

      if (authError) {
        // Supabase rechaza también un correo ya asignado a otra cuenta.
        console.warn('No se pudo actualizar el correo de Auth', authError)
        return errorResponse(
          'No se pudo actualizar el correo o celular. Verifica que no estén en uso.',
          409,
        )
      }
    }

    const { data: clienteActualizado, error: actualizacionError } =
      await ctx.supabaseAdmin
        .from('usuarios')
        .update({
          ...(telefonoCambio ? { telefono: celularQuickAdd ? celular.substring(2) : telefono } : {}),
          ...(correoCambio ? { correo_electronico: correoNuevo } : {}),
          ...(nombreCambio ? { nombre_completo: nombreCompleto } : {}),
          ...(!soloContacto ? { direccion, ciudad } : {}),
        })
        .eq('id', usuarioId)
        .select('id, nombre_completo, nombres, apellidos, telefono, correo_electronico, direccion, ciudad')
        .single()

    if (actualizacionError) {
      // Compensación: si Auth ya cambió pero la tabla pública falló, se intenta
      // volver al correo anterior. El fallo de esta compensación debe alertarse.
      if (correoCambio || cambiarCelular) {
        const { error: rollbackError } = await ctx.supabaseAdmin.auth.admin
          .updateUserById(usuarioId, {
            ...(correoCambio ? { email: identidad.user.email ?? '', email_confirm: Boolean(identidad.user.email_confirmed_at) } : {}),
            ...(cambiarCelular ? { phone: identidad.user.phone, phone_confirm: Boolean(identidad.user.phone_confirmed_at) } : {}),
          })
        if (rollbackError) {
          console.error('Auth y usuarios quedaron inconsistentes', rollbackError)
        }
      }
      console.error('No se pudo actualizar el perfil público', actualizacionError)
      return errorResponse('No se pudo guardar el cliente', 500)
    }

    return Response.json({ ok: true, changed: true, cliente: clienteActualizado })
  }),
}
