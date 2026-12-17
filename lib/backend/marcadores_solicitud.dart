import 'package:uuid/uuid.dart';

import 'supabase/supabase.dart';

enum MarcadorSolicitud {
  revision('Revisión'),
  cambio('Cambio');

  const MarcadorSolicitud(this.etiqueta);
  final String etiqueta;
}

const opcionesFiltroMarcador = {
  'revision': 'Revisión',
  'cambio': 'Cambio',
  'sin_marcador': 'Sin marcador',
};

class MarcadoresSolicitud {
  const MarcadoresSolicitud({
    this.revision = false,
    this.cambio = false,
    this.version = 0,
  });

  factory MarcadoresSolicitud.fromJson(Map<String, dynamic> data) =>
      MarcadoresSolicitud(
        revision: data['revision_activa'] == true,
        cambio: data['cambio_activo'] == true,
        version: (data['version'] as num).toInt(),
      );

  final bool revision;
  final bool cambio;
  final int version;

  bool activo(MarcadorSolicitud marcador) =>
      marcador == MarcadorSolicitud.revision ? revision : cambio;

  bool cumpleFiltro(String? filtro) => switch (filtro) {
        'revision' => revision,
        'cambio' => cambio,
        'sin_marcador' => !revision && !cambio,
        _ => true,
      };
}

class MarcadoresSolicitudRepository {
  static const tabla = 'solicitud_marcadores';
  static const _columnas = 'solicitud_id,revision_activa,cambio_activo,version';

  Future<Map<String, MarcadoresSolicitud>> listar() async {
    const tamanoPagina = 500;
    final resultado = <String, MarcadoresSolicitud>{};
    String? cursor;
    while (true) {
      var consulta = SupaFlow.client.from(tabla).select(_columnas);
      if (cursor != null) consulta = consulta.gt('solicitud_id', cursor);
      final pagina = await consulta.order('solicitud_id').limit(tamanoPagina);
      for (final fila in pagina) {
        resultado[fila['solicitud_id'] as String] =
            MarcadoresSolicitud.fromJson(fila);
      }
      if (pagina.length < tamanoPagina) return resultado;
      cursor = pagina.last['solicitud_id'] as String;
    }
  }

  Future<MarcadoresSolicitud> guardar({
    required String solicitudId,
    required MarcadorSolicitud marcador,
    required bool activo,
    required int version,
    String? motivo,
  }) async {
    final respuesta = await SupaFlow.client.functions.invoke(
      'solicitudes-finanzas',
      body: {
        'accion': 'marcador_operativo',
        'id': solicitudId,
        'marcador': marcador.name,
        'activo': activo,
        'motivo': motivo,
        'version': version,
        'operacion_id': const Uuid().v4(),
      },
    );
    return MarcadoresSolicitud.fromJson(respuesta.data as Map<String, dynamic>);
  }
}
