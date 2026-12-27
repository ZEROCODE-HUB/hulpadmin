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
            facturada: true),
        isTrue);
    expect(
        cumpleFiltrosSolicitud(row,
            pago: 'pagado',
            facturacion: 'facturada',
            fe: 'si',
            facturada: true),
        isFalse);
    expect(
        cumpleFiltrosSolicitud(row,
            facturacion: 'sin_facturar',
            facturada: true),
        isFalse);
  });

  test('las solicitudes antiguas conservan FE sin definir', () {
    final row = solicitud(pago: null, fe: null, origen: null);
    expect(
        cumpleFiltrosSolicitud(row,
            pago: 'pendiente', facturada: false),
        isTrue);
    for (final filtro in ['si', 'no']) {
      expect(
          cumpleFiltrosSolicitud(row,
              fe: filtro, facturada: false),
          isFalse);
    }
    expect(
        cumpleFiltrosSolicitud(solicitud(fe: false),
            fe: 'no', facturada: false),
        isTrue);
  });

  test('asignado requiere aceptación y un profesional vigente', () {
    for (final (estado, profesional, asignado) in [
      ('entrantes', 'proveedor', false),
      ('entrantes', null, false),
      ('aceptadas', 'proveedor', true),
      ('iniciadas', 'proveedor', true),
      ('finalizadas', 'proveedor', true),
      ('aceptadas', null, false),
      ('canceladas', 'proveedor', false),
    ]) {
      final row = VwSolicitudesServiciosCompletaRow({
        'estado_solicitud': estado,
        'profesional_id': profesional,
      });
      expect(
          cumpleFiltrosSolicitud(row,
              asignacion: 'asignado', facturada: false),
          asignado);
      expect(
          cumpleFiltrosSolicitud(row,
              asignacion: 'sin_asignar',
              facturada: false),
          !asignado);
    }
  });

  test('origen corresponde a la solicitud y respeta la confirmación vigente',
      () {
    final row = solicitud(origen: 'externo');
    expect(
        cumpleFiltrosSolicitud(row,
            origen: 'externo', facturada: false),
        isTrue);
    expect(
        cumpleFiltrosSolicitud(row,
            origen: 'app', facturada: false),
        isFalse);
    for (final (estado, confirmada, reciente, esperado) in [
      ('entrantes', false, false, true),
      ('entrantes', false, true, false),
      ('entrantes', true, false, false),
      ('aceptadas', false, false, true),
      ('finalizadas', false, false, false),
    ]) {
      final fila = VwSolicitudesServiciosCompletaRow({
        'estado_solicitud': estado,
        'solicitud_origen': 'app',
        'estado_operativo': estado,
        if (confirmada) 'confirmacion_en': '2026-12-01T12:00:00Z',
      });
      expect(
          cumpleFiltrosSolicitud(fila,
              origen: 'por_confirmar',
              facturada: false,
              confirmacionReciente: reciente),
          esperado);
    }
  });
}
