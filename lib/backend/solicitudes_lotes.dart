import 'package:shared_preferences/shared_preferences.dart';

import '/environment_values.dart';
import 'supabase/supabase.dart';

const maxFechasLote = 20;

/// Repite cada fecha seleccionada hasta el final de su mes.
/// Devuelve null si la selección supera el límite de un envío.
List<DateTime>? fechasParaLote(Set<DateTime> base,
    {bool repetirCadaSemana = false}) {
  final fechas = {...base};
  if (fechas.length > maxFechasLote) return null;
  if (repetirCadaSemana) {
    for (final fecha in base) {
      final ultimoDia = DateTime(fecha.year, fecha.month + 1, 0).day;
      for (var dia = fecha.day + 7; dia <= ultimoDia; dia += 7) {
        fechas.add(DateTime(fecha.year, fecha.month, dia));
        if (fechas.length > maxFechasLote) return null;
      }
    }
  }
  return fechas.toList()..sort();
}

class SolicitudesLotes {
  SolicitudesLotes()
      : _claveLocal =
            'solicitudes.lote.${FFDevEnvironmentValues().supabaseUrl}.${SupaFlow.client.auth.currentUser?.id ?? ''}';

  final String _claveLocal;
  Future<String?> clavePendiente() async {
    final preferencias = await SharedPreferences.getInstance();
    await preferencias.reload();
    final prefijo = '$_claveLocal.';
    for (final clave in preferencias.getKeys()) {
      if (clave.startsWith(prefijo)) return clave.substring(prefijo.length);
    }
    return null;
  }

  Future<void> recordar(String clave) async {
    final preferencias = await SharedPreferences.getInstance();
    if (!await preferencias.setBool('$_claveLocal.$clave', true)) {
      throw StateError('No se pudo conservar la referencia del envío.');
    }
  }

  Future<void> olvidar(String clave) async {
    final preferencias = await SharedPreferences.getInstance();
    await preferencias.remove('$_claveLocal.$clave');
  }

  Future<List<Map<String, dynamic>>?> enviar(
    String accion,
    String clave, {
    Map<String, dynamic>? lote,
  }) async {
    final respuesta = await SupaFlow.client.functions.invoke(
      'solicitudes-finanzas',
      body: {'accion': accion, 'clave': clave, ...?lote},
    );
    final solicitudes = (respuesta.data as Map)['solicitudes'] as List?;
    return solicitudes?.map((fila) => Map<String, dynamic>.from(fila)).toList();
  }
}
