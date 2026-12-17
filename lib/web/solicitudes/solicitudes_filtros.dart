import '/backend/supabase/supabase.dart';
import '/flutter_flow/solicitud_payment_helpers.dart';

bool cumpleFiltrosSolicitud(
  VwSolicitudesServiciosCompletaRow row, {
  String? pago,
  String? facturacion,
  String? fe,
  String? origen,
  required bool facturada,
  required bool? whatsappConfirmado,
}) {
  if (pago == 'pagado' && !isPaymentReceived(row.estadoPago)) return false;
  if (pago == 'pendiente' && !isPaymentPending(row.estadoPago)) return false;
  if (facturacion == 'facturada' && !facturada) return false;
  if (facturacion == 'sin_facturar' && facturada) return false;
  if (fe == 'si' && row.requiereFe != true) return false;
  if (fe == 'no' && row.requiereFe != false) return false;
  if (origen == 'por_confirmar') return whatsappConfirmado == false;
  return origen == null || row.solicitudOrigen == origen;
}
