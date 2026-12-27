import 'package:intl/intl.dart';

import 'marcadores_solicitud.dart';
import 'supabase/supabase.dart';

// Las fechas operativas actuales de Colombia usan UTC−5 todo el año.
const desfaseBogota = Duration(hours: 5);

DateTime relojBogota(DateTime instante) =>
    instante.toUtc().subtract(desfaseBogota);

DateTime diaBogota(DateTime instante) {
  final civil = relojBogota(instante);
  return DateTime.utc(civil.year, civil.month, civil.day);
}

String claveDiaAgenda(DateTime dia) => DateFormat('yyyy-MM-dd').format(dia);

String horaBogotaAgenda(DateTime instante, {bool incluirFecha = false}) =>
    DateFormat(incluirFecha ? 'd/M h:mm a' : 'h:mm a', 'en_US')
        .format(relojBogota(instante));

enum PasoAgenda {
  aceptado('aceptar', 'Aceptado'),
  enCamino('en_camino', 'En camino'),
  inicio('empece', 'Empecé'),
  fin('termine', 'Terminé');

  const PasoAgenda(this.accion, this.etiqueta);
  final String accion;
  final String etiqueta;
}

enum ContadorAgenda {
  servicios('Servicios del día'),
  porConfirmar('Por confirmar'),
  sinProveedor('Sin proveedor'),
  sinPerfil('Sin perfil enviado'),
  sinIniciar('No ha empezado'),
  retraso('Con retraso'),
  enCurso('En curso'),
  terminados('Terminados');

  const ContadorAgenda(this.etiqueta);
  final String etiqueta;
}

class PasoRegistradoAgenda {
  const PasoRegistradoAgenda({this.hora, this.version});

  factory PasoRegistradoAgenda.fromJson(Map data) => PasoRegistradoAgenda(
        hora: DateTime.tryParse(data['hora']?.toString() ?? ''),
        version: data['version'] as String?,
      );

  final DateTime? hora;
  final String? version;
}

class CicloAgenda {
  CicloAgenda.fromJson(Map data)
      : clave = data['ciclo'] as String,
        pasos = {
          for (final paso in PasoAgenda.values)
            paso: PasoRegistradoAgenda.fromJson(
                (data['pasos'] as Map? ?? {})[paso.accion] as Map? ?? {}),
        };

  final String clave;
  final Map<PasoAgenda, PasoRegistradoAgenda> pasos;
}

class FilaAgenda {
  FilaAgenda.fromJson(Map<String, dynamic> data)
      : solicitud = VwSolicitudesServiciosCompletaRow(data),
        marcadores = MarcadoresSolicitud.fromJson(
            data['marcadores'] as Map<String, dynamic>),
        agendada = DateTime.tryParse(data['agendada_en']?.toString() ?? ''),
        pasos = {
          for (final paso in PasoAgenda.values)
            paso: PasoRegistradoAgenda.fromJson(
                (data['pasos'] as Map? ?? {})[paso.accion] as Map? ?? {}),
        };

  final VwSolicitudesServiciosCompletaRow solicitud;
  final MarcadoresSolicitud marcadores;
  final DateTime? agendada;
  final Map<PasoAgenda, PasoRegistradoAgenda> pasos;

  bool get pendiente => solicitud.estadoSolicitud == 'entrantes';
  bool get estaEnCurso => solicitud.estadoSolicitud == 'en proceso';
  bool get finalizada => solicitud.estadoSolicitud == 'finalizadas';
  bool get perfilEnviado =>
      solicitud.data['perfil_enviado_en'] != null &&
      solicitud.profesionalId != null;
  bool get aceptada =>
      solicitud.profesionalId != null &&
      (pasos[PasoAgenda.aceptado]?.hora != null ||
          const {'aceptadas', 'iniciadas'}.contains(solicitud.estadoSolicitud));

  int get minutosRetraso => agendada == null
      ? 0
      : pasos[PasoAgenda.inicio]?.hora?.difference(agendada!).inMinutes ?? 0;

  bool cumple(ContadorAgenda contador, DateTime ahora) {
    final inicio = pasos[PasoAgenda.inicio]?.hora;
    final fin = pasos[PasoAgenda.fin]?.hora;
    return switch (contador) {
      ContadorAgenda.servicios => true,
      ContadorAgenda.porConfirmar => solicitud.porConfirmar,
      ContadorAgenda.sinProveedor => pendiente && solicitud.confirmada,
      ContadorAgenda.sinPerfil => aceptada && !perfilEnviado,
      ContadorAgenda.sinIniciar => !finalizada &&
          !estaEnCurso &&
          inicio == null &&
          fin == null &&
          agendada != null &&
          ahora.isAfter(agendada!),
      ContadorAgenda.retraso => minutosRetraso >= 1,
      ContadorAgenda.enCurso => !finalizada && inicio != null && fin == null,
      ContadorAgenda.terminados => fin != null,
    };
  }

  bool faltaHoraHistorica(PasoAgenda paso) => switch (paso) {
        PasoAgenda.aceptado => aceptada ||
            solicitud.estadoSolicitud == 'en camino' ||
            estaEnCurso ||
            finalizada,
        PasoAgenda.enCamino => solicitud.estadoSolicitud == 'en camino' ||
            estaEnCurso ||
            finalizada ||
            pasos[PasoAgenda.inicio]?.hora != null ||
            pasos[PasoAgenda.fin]?.hora != null,
        PasoAgenda.inicio =>
          estaEnCurso || finalizada || pasos[PasoAgenda.fin]?.hora != null,
        PasoAgenda.fin => finalizada,
      };
}

typedef OpcionAgenda = ({String id, String nombre});

class DiaAgenda {
  const DiaAgenda({
    required this.filas,
    required this.ciudades,
    required this.proveedores,
    required this.horaServidor,
  });

  final List<FilaAgenda> filas;
  final List<OpcionAgenda> ciudades;
  final List<OpcionAgenda> proveedores;
  final DateTime horaServidor;
}

class AgendaSolicitudesRepository {
  const AgendaSolicitudesRepository();

  Future<Map> _llamar(Map<String, dynamic> body) async {
    final respuesta = await SupaFlow.client.functions.invoke(
      'solicitudes-finanzas',
      body: body,
    );
    return respuesta.data as Map;
  }

  Future<DiaAgenda> leerDia(
    DateTime dia, {
    String? ciudad,
    String? proveedor,
    String? marcador,
  }) async {
    final consulta = {
      'accion': 'agenda_dia_admin',
      'fecha': claveDiaAgenda(dia),
      'ciudad_id': ciudad,
      'profesional_id': proveedor,
      'marcador': marcador,
    };
    final primera = await _llamar(consulta);
    final filas = <String, FilaAgenda>{};
    var pagina = primera;
    while (true) {
      for (final data
          in (pagina['filas'] as List).cast<Map<String, dynamic>>()) {
        filas[data['solicitud_id'] as String] = FilaAgenda.fromJson(data);
      }
      final siguiente = pagina['siguiente'];
      if (siguiente == null) break;
      pagina = await _llamar({...consulta, 'cursor': siguiente});
    }
    List<OpcionAgenda> opciones(String campo) => [
          for (final Map item in (primera[campo] as List).cast<Map>())
            (id: item['id'] as String, nombre: item['nombre'] as String),
        ];
    return DiaAgenda(
      filas: filas.values.toList(),
      ciudades: opciones('ciudades'),
      proveedores: opciones('proveedores'),
      horaServidor: DateTime.parse(pagina['ahora'] as String),
    );
  }

  Future<Map<String, String>> leerAceptaciones(List<String> ids) async {
    final data =
        await _llamar({'accion': 'agenda_aceptaciones_admin', 'ids': ids});
    return data.cast<String, String>();
  }

  Future<CicloAgenda?> leerCicloVigente(String id) async {
    final data = await _llamar({'accion': 'agenda_ciclos_admin', 'id': id});
    for (final ciclo in (data['ciclos'] as List).cast<Map>()) {
      if (ciclo['vigente'] == true) return CicloAgenda.fromJson(ciclo);
    }
    return null;
  }

  Future<void> guardarHora({
    required String id,
    required CicloAgenda ciclo,
    required PasoAgenda paso,
    required DateTime instante,
    required String motivo,
    required String operacion,
  }) async {
    await _llamar({
      'accion': 'agenda_corregir_hora_admin',
      'id': id,
      'ciclo': ciclo.clave,
      'paso': paso.accion,
      'hora': instante.toUtc().toIso8601String(),
      'motivo': motivo,
      'operacion_id': operacion,
      'version': ciclo.pasos[paso]?.version,
    });
  }
}
