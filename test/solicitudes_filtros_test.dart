import 'package:flutter_test/flutter_test.dart';
import 'package:hulp_admin/backend/supabase/supabase.dart';
import 'package:hulp_admin/web/solicitudes/solicitudes_filtros.dart';

void main() {
  VwSolicitudesServiciosCompletaRow solicitud({
    String? pago = 'pendiente',
    bool? fe = true,
    String? origen = 'app',
  }) =>
      VwSolicitudesServiciosCompletaRow({
        'estado_pago': pago,
        'requiere_fe': fe,
        'solicitud_origen': origen,
      });

  test('combina FE y facturación con pago independiente', () {
    final row = solicitud();
    expect(
        cumpleFiltrosSolicitud(row,
            pago: 'pendiente',
            facturacion: 'facturada',
            fe: 'si',
            origen: 'app',
            facturada: true,
            whatsappConfirmado: null),
        isTrue);
    expect(
        cumpleFiltrosSolicitud(row,
            pago: 'pagado',
            facturacion: 'facturada',
            fe: 'si',
            facturada: true,
            whatsappConfirmado: null),
        isFalse);
    expect(
        cumpleFiltrosSolicitud(row,
            facturacion: 'sin_facturar',
            facturada: true,
            whatsappConfirmado: null),
        isFalse);
  });

  test('las solicitudes antiguas conservan FE sin definir', () {
    final row = solicitud(pago: null, fe: null, origen: null);
    expect(
        cumpleFiltrosSolicitud(row,
            pago: 'pendiente', facturada: false, whatsappConfirmado: null),
        isTrue);
    for (final filtro in ['si', 'no']) {
      expect(
          cumpleFiltrosSolicitud(row,
              fe: filtro, facturada: false, whatsappConfirmado: null),
          isFalse);
    }
    expect(
        cumpleFiltrosSolicitud(solicitud(fe: false),
            fe: 'no', facturada: false, whatsappConfirmado: null),
        isTrue);
  });

  test('origen corresponde a la solicitud y respeta la confirmación vigente',
      () {
    final row = solicitud(origen: 'externo');
    expect(
        cumpleFiltrosSolicitud(row,
            origen: 'externo', facturada: false, whatsappConfirmado: null),
        isTrue);
    expect(
        cumpleFiltrosSolicitud(row,
            origen: 'app', facturada: false, whatsappConfirmado: null),
        isFalse);
    for (final confirmado in [null, false, true]) {
      expect(
          cumpleFiltrosSolicitud(solicitud(),
              origen: 'por_confirmar',
              facturada: false,
              whatsappConfirmado: confirmado),
          confirmado == false);
    }
  });
}
