import '/backend/supabase/supabase.dart';

class TransaccionSolicitudResumen {
  const TransaccionSolicitudResumen({
    required this.proveedor,
    required this.metodo,
    required this.estado,
    required this.fecha,
  });

  final String? proveedor;
  final String? metodo;
  final String? estado;
  final DateTime? fecha;
}

/// Lee la transacción más reciente de cada solicitud sin traer el payload
/// completo de Wompi ni duplicar las filas de solicitudes.
class SolicitudesTransaccionesRepository {
  const SolicitudesTransaccionesRepository();

  static const _tamanoLote = 100;
  static const _lotesConcurrentes = 5;

  Future<Map<String, TransaccionSolicitudResumen>> leerUltimas(
    Iterable<String> solicitudIds,
  ) async {
    final ids = solicitudIds.toSet().toList();
    final ultimas = <String, TransaccionSolicitudResumen>{};

    final tamanoGrupo = _tamanoLote * _lotesConcurrentes;
    for (var inicio = 0; inicio < ids.length; inicio += tamanoGrupo) {
      final finGrupo = inicio + tamanoGrupo;
      final consultas = <Future<List<Map<String, dynamic>>>>[];
      for (var posicion = inicio;
          posicion < finGrupo && posicion < ids.length;
          posicion += _tamanoLote) {
        final fin = posicion + _tamanoLote;
        final lote = ids.sublist(posicion, fin < ids.length ? fin : ids.length);
        consultas.add(_leerLote(lote));
      }

      final grupos = await Future.wait(consultas);
      for (final filas in grupos) {
        for (final fila in filas) {
          final id = fila['solicitud_id']?.toString();
          if (id == null || id.isEmpty) continue;

          final fecha = _fechaMasReciente(fila);
          final anterior = ultimas[id];
          if (anterior != null &&
              (fecha == null ||
                  (anterior.fecha != null &&
                      !fecha.isAfter(anterior.fecha!)))) {
            continue;
          }

          ultimas[id] = TransaccionSolicitudResumen(
            proveedor: _texto(fila['proveedor_pago']),
            metodo: _texto(fila['metodo_pago']),
            estado: _texto(fila['estado_pasarela']),
            fecha: fecha,
          );
        }
      }
    }

    return ultimas;
  }

  Future<List<Map<String, dynamic>>> _leerLote(List<String> ids) async {
    final filas = await SupaFlow.client
        .from('transacciones')
        .select(
          'solicitud_id,proveedor_pago,metodo_pago,created_at,fecha_registro,fecha_pago,estado_pasarela:datos_pago->>status',
        )
        .inFilter('solicitud_id', ids);
    return filas
        .map((fila) => Map<String, dynamic>.from(fila as Map))
        .toList();
  }

  static String? _texto(dynamic value) {
    final texto = value?.toString().trim();
    return texto == null || texto.isEmpty ? null : texto;
  }

  static DateTime? _fechaMasReciente(Map<String, dynamic> fila) {
    for (final campo in const ['created_at', 'fecha_registro', 'fecha_pago']) {
      final fecha = DateTime.tryParse(fila[campo]?.toString() ?? '');
      if (fecha != null) return fecha;
    }
    return null;
  }
}
