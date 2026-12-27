import '/backend/supabase/supabase.dart';
import 'package:uuid/uuid.dart';

const camposPerfilFe = <String, String>{
  'tipo_persona': 'Tipo de persona',
  'nombre_razon_social': 'Nombre o razón social',
  'tipo_documento': 'Tipo de documento',
  'numero_documento': 'Número de documento',
  'digito_verificacion': 'DV',
  'correo_fe': 'Correo para FE',
  'ciudad_facturacion': 'Ciudad de facturación',
  'direccion_facturacion': 'Dirección de facturación',
};

Future<Map<String, dynamic>> _facturacion(
  String accion,
  String id, [
  Map<String, dynamic> datos = const {},
]) async {
  final respuesta = await SupaFlow.client.functions.invoke(
    'solicitudes-finanzas',
    body: {'accion': accion, 'id': id, ...datos},
  );
  return Map<String, dynamic>.from(respuesta.data as Map);
}

Future<Map<String, dynamic>> leerPerfilFe(String clienteId) =>
    _facturacion('leer_perfil_fe', clienteId);

Future<Map<String, dynamic>> leerFeSolicitud(String solicitudId) =>
    _facturacion('leer_fe_solicitud', solicitudId);

Future<void> guardarCopiaFeSolicitud(String solicitudId) async {
  await _facturacion('guardar_copia_fe', solicitudId);
}

Future<Map<String, dynamic>> guardarPerfilFe(
  String clienteId,
  Map<String, dynamic> datos,
  int revision,
) =>
    _facturacion('guardar_perfil_fe', clienteId, {
      'datos': datos,
      'revision': revision,
    });

Future<DateTime> registrarFactura(String solicitudId) async {
  final resultado = await _facturacion('facturar', solicitudId, {
    'operacion_id': const Uuid().v4(),
  });
  return DateTime.parse(resultado['facturado_en'] as String);
}

Future<void> desmarcarFactura(
  String solicitudId, {
  required String facturadoEn,
  required String motivo,
}) async {
  await _facturacion('desmarcar_factura', solicitudId, {
    'facturado_en': facturadoEn,
    'motivo': motivo.trim(),
  });
}
