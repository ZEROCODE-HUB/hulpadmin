import '/backend/supabase/supabase.dart';
import '/flutter_flow/solicitud_payment_helpers.dart';

bool cumpleFiltrosSolicitud(
  VwSolicitudesServiciosCompletaRow row, {
  String? pago,
  String? facturacion,
  String? fe,
  String? origen,
  String? asignacion,
  required bool facturada,
  bool confirmacionReciente = false,
}) {
  final asignado = (row.profesionalId?.isNotEmpty ?? false) &&
      const {'aceptadas', 'iniciadas', 'en camino', 'en proceso', 'finalizadas'}
          .contains(row.estadoSolicitud);
  if (asignacion == 'asignado' && !asignado) return false;
  if (asignacion == 'sin_asignar' && asignado) return false;
  if (pago == 'pagado' && !isPaymentReceived(row.estadoPago)) return false;
  if (pago == 'pendiente' && !isPaymentPending(row.estadoPago)) return false;
  if (facturacion == 'facturada' && !facturada) return false;
  if (facturacion == 'sin_facturar' && facturada) return false;
  if (fe == 'si' && row.requiereFe != true) return false;
  if (fe == 'no' && row.requiereFe != false) return false;
  if (origen == 'por_confirmar') {
    return row.porConfirmar && !confirmacionReciente;
  }
  return origen == null || row.solicitudOrigen == origen;
}
