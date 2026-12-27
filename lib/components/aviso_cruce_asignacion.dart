import 'dart:convert';

import 'package:flutter/material.dart';
import '/backend/agenda_solicitudes.dart';
import '/backend/supabase/supabase.dart';
import '/environment_values.dart';
import '/flutter_flow/flutter_flow_theme.dart';

typedef HorarioAsignacion = ({
  DateTime fecha,
  TimeOfDay hora,
  String servicioId,
});

class AvisoCruceAsignacion extends StatefulWidget {
  const AvisoCruceAsignacion({
    super.key,
    required this.profesionalId,
    required this.horarios,
    this.solicitudId,
  });

  final String? profesionalId;
  final String? solicitudId;
  final List<HorarioAsignacion> horarios;

  @override
  State<AvisoCruceAsignacion> createState() => _AvisoCruceAsignacionState();
}

class _AvisoCruceAsignacionState extends State<AvisoCruceAsignacion> {
  String? _clave;
  Future<dynamic>? _consulta;

  @override
  void initState() {
    super.initState();
    _consultar();
  }

  @override
  void didUpdateWidget(covariant AvisoCruceAsignacion oldWidget) {
    super.didUpdateWidget(oldWidget);
    _consultar();
  }

  void _consultar() {
    final profesional = widget.profesionalId;
    if (FFDevEnvironmentValues.currentEnvironment != 'Test' ||
        profesional == null ||
        profesional.isEmpty ||
        widget.horarios.isEmpty) {
      _clave = null;
      _consulta = null;
      return;
    }
    final params = {
      'p_profesional': profesional,
      'p_solicitud': widget.solicitudId,
      'p_ocurrencias': [
        for (final horario in widget.horarios)
          {
            'fecha': claveDiaAgenda(horario.fecha),
            'hora':
                '${horario.hora.hour.toString().padLeft(2, '0')}:${horario.hora.minute.toString().padLeft(2, '0')}',
            'servicio_id': horario.servicioId,
          },
      ],
    };
    final clave = jsonEncode(params);
    if (clave == _clave) return;
    _clave = clave;
    _consulta =
        SupaFlow.client.rpc('solicitud_cruces_admin_v1', params: params);
  }

  @override
  Widget build(BuildContext context) {
    if (_consulta == null) return const SizedBox.shrink();
    return FutureBuilder(
      key: ValueKey(_clave),
      future: _consulta,
      builder: (context, snapshot) {
        String? mensaje;
        if (snapshot.hasError) {
          mensaje =
              'No se pudo comprobar si el profesional tiene otro servicio en ese horario.';
        } else if (snapshot.data case final List<dynamic> cruces
            when cruces.isNotEmpty) {
          final primero = cruces.first as Map;
          final inicio = DateTime.parse(primero['inicio'] as String);
          final fin = DateTime.parse(primero['fin'] as String);
          final franja = primero['duracion_desconocida'] == true
              ? 'el ${claveDiaAgenda(relojBogota(inicio))} con duración sin confirmar'
              : 'de ${horaBogotaAgenda(inicio, incluirFecha: true)} a ${horaBogotaAgenda(fin, incluirFecha: true)}';
          mensaje = 'El profesional tiene un cruce de horario $franja'
              '${cruces.length > 1 ? ' y ${cruces.length - 1} más' : ''}. Puedes guardar la asignación.';
        }
        if (mensaje == null) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFAEB),
            border: Border.all(color: const Color(0xFFD7B163)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(mensaje, style: FlutterFlowTheme.of(context).bodySmall),
        );
      },
    );
  }
}
