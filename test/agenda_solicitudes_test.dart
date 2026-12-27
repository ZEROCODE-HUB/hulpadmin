import 'package:flutter_test/flutter_test.dart';
import 'package:hulp_admin/backend/agenda_solicitudes.dart';
import 'package:hulp_admin/components/solicitud_historial_datos.dart';

void main() {
  final cita = DateTime.utc(2026, 12, 2, 13);

  FilaAgenda fila(
    String estado, {
    String? proveedor,
    DateTime? inicio,
    DateTime? fin,
    bool perfilEnviado = false,
    bool confirmada = false,
  }) =>
      FilaAgenda.fromJson({
        'solicitud_id': 'test',
        'estado_solicitud': estado,
        'solicitud_origen': 'app',
        'estado_operativo': confirmada && estado == 'entrantes' ? 'confirmado' : estado,
        if (confirmada) 'confirmacion_en': cita.toIso8601String(),
        'profesional_id': proveedor,
        'agendada_en': cita.toIso8601String(),
        'perfil_enviado_en': perfilEnviado ? cita.toIso8601String() : null,
        'marcadores': {'version': 0},
        'pasos': {
          if (inicio != null) 'empece': {'hora': inicio.toIso8601String()},
          if (fin != null) 'termine': {'hora': fin.toIso8601String()},
        },
      });

  test('la fecha y la hora son civiles en Colombia', () {
    final medianoche = DateTime.utc(2026, 12, 2, 5);
    expect(diaBogota(medianoche.subtract(const Duration(seconds: 1))),
        DateTime.utc(2026, 12, 1));
    expect(diaBogota(medianoche), DateTime.utc(2026, 12, 2));
    expect(horaBogotaAgenda(cita), '8:00 AM');
  });

  test('el reloj muestra falta de inicio solo si sigue operativo', () {
    final pendiente = fila('entrantes', proveedor: 'asignada');
    final despues = cita.add(const Duration(seconds: 1));
    expect(pendiente.cumple(ContadorAgenda.porConfirmar, cita), isTrue);
    expect(pendiente.cumple(ContadorAgenda.sinProveedor, cita), isFalse);
    final confirmada = fila('entrantes', proveedor: 'destinataria', confirmada: true);
    expect(confirmada.cumple(ContadorAgenda.sinProveedor, cita), isTrue);
    expect(confirmada.cumple(ContadorAgenda.porConfirmar, cita), isFalse);
    expect(fila('aceptadas', proveedor: 'aceptó')
        .cumple(ContadorAgenda.porConfirmar, cita), isTrue);
    expect(pendiente.cumple(ContadorAgenda.sinIniciar, cita), isFalse);
    expect(pendiente.cumple(ContadorAgenda.sinIniciar, despues), isTrue);
    expect(
        fila('en proceso').cumple(ContadorAgenda.sinIniciar, despues), isFalse);
    expect(fila('finalizadas').cumple(ContadorAgenda.sinIniciar, despues),
        isFalse);
    expect(fila('finalizadas').cumple(ContadorAgenda.terminados, despues),
        isFalse);
  });

  test('el retraso empieza a los 60 segundos y puede coincidir con En curso',
      () {
    for (final (segundos, retraso) in [
      (-60, false),
      (0, false),
      (59, false),
      (60, true),
      (899, true)
    ]) {
      final inicio = cita.add(Duration(seconds: segundos));
      final servicio = fila('en proceso', inicio: inicio);
      expect(servicio.cumple(ContadorAgenda.retraso, inicio), retraso);
      expect(servicio.cumple(ContadorAgenda.enCurso, inicio), isTrue);
    }
    final terminado = fila('finalizadas',
        inicio: cita, fin: cita.add(const Duration(hours: 2)));
    expect(terminado.cumple(ContadorAgenda.enCurso, cita), isFalse);
    expect(terminado.cumple(ContadorAgenda.terminados, cita), isTrue);
  });

  test('la aceptación legada se distingue del perfil enviado', () {
    final aceptada = fila('aceptadas', proveedor: 'proveedor');
    expect(aceptada.cumple(ContadorAgenda.sinPerfil, cita), isTrue);
    expect(aceptada.pasos[PasoAgenda.aceptado]?.hora, isNull);
    final perfil =
        fila('aceptadas', proveedor: 'proveedor', perfilEnviado: true);
    expect(perfil.cumple(ContadorAgenda.sinPerfil, cita), isFalse);
  });

  test(
      'el historial presenta la corrección con autor, motivo y horas de Colombia',
      () {
    final eventos = leerActividadesSolicitud({
      'eventos': [
        {
          'accion': 'corregir_hora_agenda',
          'fecha': '2026-12-02T16:00:00Z',
          'autor': {'rol': 'administrador', 'nombre': 'Admin de prueba'},
          'detalles': {
            'paso': 'empece',
            'motivo': 'Hora confirmada',
            'hora_anterior': null,
            'hora_nueva': '2026-12-02T13:14:00Z',
          },
        }
      ],
      'revisiones': [],
    });
    expect(eventos.single.tipo, TipoActividadSolicitud.horaOperativa);
    expect(eventos.single.autor, 'Web Admin · Admin de prueba');
    expect(eventos.single.motivo, 'Hora confirmada');
    expect(eventos.single.cambios.single, (
      campo: 'Empecé',
      anterior: 'Sin hora registrada',
      nuevo: '02/12/2026 08:14:00',
    ));
  });
}
