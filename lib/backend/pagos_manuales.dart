import '/backend/supabase/supabase.dart';
import '/flutter_flow/solicitud_payment_helpers.dart';

/// Registra el pago manual QR sin modificar el estado operativo del servicio.
/// Listado y Detalles comparten esta operación con validación administrativa.
Future<void> registrarPagoRecibidoQr(String solicitudId) async {
  if (solicitudId.trim().isEmpty) {
    throw ArgumentError('La solicitud es obligatoria.');
  }
  final solicitudes = await SolicitudesServicioTable().queryRows(
    queryFn: (query) => query.eq('id', solicitudId),
    limit: 1,
  );
  final solicitud = solicitudes.firstOrNull;
  if (solicitud == null) {
    throw StateError('No se encontró la solicitud.');
  }
  if (isPaymentReceived(solicitud.estadoPago)) {
    return;
  }
  if (!isPaymentPending(solicitud.estadoPago)) {
    throw StateError('El estado del pago cambió. Recarga la solicitud.');
  }

  await SupaFlow.client.functions.invoke('solicitudes-finanzas',
      body: {'accion': 'pago_qr', 'id': solicitudId});
}

/// Corrige un registro QR por error sin cambiar el estado operativo del servicio.
Future<void> anularPagoRecibidoQr(
  String solicitudId, {
  required String motivo,
}) async {
  if (solicitudId.trim().isEmpty) {
    throw ArgumentError('La solicitud es obligatoria.');
  }
  final motivoNormalizado = motivo.trim();
  if (motivoNormalizado.isNotEmpty &&
      (motivoNormalizado.length < 3 || motivoNormalizado.length > 500)) {
    throw ArgumentError('El motivo debe tener entre 3 y 500 caracteres.');
  }

  await SupaFlow.client.functions.invoke('solicitudes-finanzas', body: {
    'accion': 'anular_pago_qr',
    'id': solicitudId,
    'motivo': motivoNormalizado,
  });
}
