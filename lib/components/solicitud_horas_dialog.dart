import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '/backend/agenda_solicitudes.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'fecha_hora_solicitud_widget.dart';
import 'hulp_modal_actions.dart';
import 'modal_con_encabezado_fijo.dart';

class SolicitudHorasDialog extends StatefulWidget {
  const SolicitudHorasDialog({
    super.key,
    required this.solicitudId,
    required this.paso,
  });

  final String solicitudId;
  final PasoAgenda paso;

  @override
  State<SolicitudHorasDialog> createState() => _SolicitudHorasDialogState();
}

class _SolicitudHorasDialogState extends State<SolicitudHorasDialog> {
  final _repo = const AgendaSolicitudesRepository();
  final _formulario = GlobalKey<FormState>();
  final _fechaHora = GlobalKey<FechaHoraSolicitudWidgetState>();
  final _motivo = TextEditingController();
  late final Future<CicloAgenda?> _ciclo;
  bool _asignacionCambio = false;
  DateTime? _fecha;
  DateTime? _hora;
  String? _error;
  bool _guardando = false;
  ({
    DateTime instante,
    String motivo,
    String ciclo,
    PasoAgenda paso
  })? _ultimoIntento;
  String? _operacion;

  @override
  void initState() {
    super.initState();
    _ciclo = _leer();
  }

  Future<CicloAgenda?> _leer() async {
    final ciclo = await _repo.leerCicloVigente(widget.solicitudId);
    if (!mounted || ciclo == null) return null;

    final hora = ciclo.pasos[widget.paso]?.hora;
    _fecha = hora == null ? null : diaBogota(hora);
    _hora = hora == null ? null : relojBogota(hora);
    _error = null;
    return ciclo;
  }

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _guardar(CicloAgenda ciclo) async {
    if (_guardando) return;
    final fechaHoraValida = _fechaHora.currentState?.validate() ?? false;
    final motivoValido = _formulario.currentState?.validate() ?? false;
    final fecha = _fecha;
    final hora = _hora;
    if (!fechaHoraValida || !motivoValido || fecha == null || hora == null) {
      return;
    }
    final registrada = ciclo.pasos[widget.paso]?.hora;
    final original = registrada == null ? null : relojBogota(registrada);
    final mismaHora =
        original?.hour == hora.hour && original?.minute == hora.minute;
    final instante = DateTime.utc(
      fecha.year,
      fecha.month,
      fecha.day,
      hora.hour,
      hora.minute,
      mismaHora ? original!.second : 0,
      mismaHora ? original!.millisecond : 0,
      mismaHora ? original!.microsecond : 0,
    ).add(desfaseBogota);
    final datos = (
      instante: instante,
      motivo: _motivo.text.trim(),
      ciclo: ciclo.clave,
      paso: widget.paso
    );
    if (_ultimoIntento != datos) {
      _ultimoIntento = datos;
      _operacion = const Uuid().v4();
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final vigente = await _repo.leerCicloVigente(widget.solicitudId);
      if (!mounted) return;
      if (vigente?.clave != ciclo.clave) {
        setState(() => _asignacionCambio = true);
        return;
      }
      await _repo.guardarHora(
          id: widget.solicitudId,
          ciclo: ciclo,
          paso: datos.paso,
          instante: datos.instante,
          motivo: datos.motivo,
          operacion: _operacion!);
      if (mounted) Navigator.of(context).pop(true);
    } on FunctionException catch (e) {
      if (!mounted) return;
      final mensaje =
          (e.details is Map ? (e.details as Map)['message'] : null) as String?;
      setState(() =>
          _error = mensaje ?? 'No se pudo guardar la hora. Intenta de nuevo.');
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'No se pudo confirmar el guardado. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CicloAgenda?>(
        future: _ciclo,
        builder: (context, datos) {
          final ciclo = _asignacionCambio ? null : datos.data;
          final cargando = datos.connectionState == ConnectionState.waiting;
          final tema = FlutterFlowTheme.of(context);
          final cerrar = _guardando ? null : () => Navigator.of(context).pop();
          return PopScope(
            canPop: !_guardando,
            child: Dialog(
              backgroundColor: tema.secondaryBackground,
              surfaceTintColor: Colors.transparent,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              constraints: const BoxConstraints(maxWidth: 895),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: ModalConEncabezadoFijo(
                  encabezado: Column(
                    children: [
                      EncabezadoModal(
                        habilitado: !_guardando,
                        onCerrar: cerrar,
                        titulo: Text(
                          'Registrar o corregir horas',
                          textAlign: TextAlign.center,
                          style: tema.bodyMedium.copyWith(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Divider(height: 12, thickness: .5, color: tema.alternate),
                    ],
                  ),
                  fijarPie: true,
                  cuerpo: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 24),
                        child: switch ((cargando, datos.hasError, ciclo)) {
                          (true, _, _) => const LinearProgressIndicator(),
                          (_, true, _) =>
                            const Text('No se pudieron cargar las horas.'),
                          (_, _, null) => Text(_asignacionCambio
                              ? 'La asignación cambió. Cierra el formulario y vuelve a abrir la hora desde la Agenda.'
                              : 'No se encontró la asignación vigente.'),
                          (_, _, final vigente?) => _campos(tema, vigente),
                        },
                      ),
                      KeyedSubtree(
                        key: modalFixedFooterKey,
                        child: hulpModalActionRow(
                          actions: [
                            hulpModalCloseButton(
                                text: 'Cerrar', onPressed: cerrar),
                            if (!cargando && !datos.hasError && ciclo != null)
                              hulpModalPrimaryButton(
                                context: context,
                                onPressed:
                                    _guardando ? null : () => _guardar(ciclo),
                                text:
                                    _guardando ? 'Guardando…' : 'Guardar hora',
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _campos(FlutterFlowTheme tema, CicloAgenda ciclo) {
    final registrado = ciclo.pasos[widget.paso]?.hora;
    final civil = registrado == null ? null : relojBogota(registrado);
    return Form(
      key: _formulario,
      child: FechaHoraSolicitudWidget(
        key: _fechaHora,
        initialDate: civil,
        initialTime: civil,
        lastDate: diaBogota(DateTime.now()),
        timeLabel: 'Hora *',
        showInstructions: false,
        calendarioCompacto: true,
        habilitado: !_guardando,
        onDateChanged: (fecha) => _fecha = fecha,
        onTimeChanged: (hora) => _hora = hora,
        layoutBuilder: (context, calendario, hora) => LayoutBuilder(
          builder: (context, limites) {
            final izquierda = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [_etiqueta(tema, 'Fecha *'), calendario],
            );
            final derecha = _datosHora(tema, civil, hora);
            if (limites.maxWidth < 620) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [izquierda, derecha],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 28,
              children: [
                Expanded(flex: 46, child: izquierda),
                Expanded(flex: 54, child: derecha),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _datosHora(FlutterFlowTheme tema, DateTime? civil, Widget hora) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _etiqueta(tema, 'Paso'),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: _estiloCampo(tema),
          child: Text(widget.paso.etiqueta, style: tema.bodyLarge),
        ),
        const SizedBox(height: 6),
        Text(
          civil == null
              ? 'Sin hora registrada'
              : 'Hora registrada · ${DateFormat('dd/MM/yyyy').format(civil)} ${formatHoraSolicitud(civil)}',
          style: tema.bodyMedium.copyWith(color: tema.secondaryText),
        ),
        const SizedBox(height: 20),
        hora,
        const SizedBox(height: 20),
        _etiqueta(tema, 'Motivo de la corrección (opcional)'),
        const SizedBox(height: 8),
        TextFormField(
          controller: _motivo,
          enabled: !_guardando,
          style: tema.bodyLarge,
          decoration:
              _estiloCampo(tema).copyWith(hintText: 'Escribe el motivo'),
          minLines: 4,
          maxLines: 4,
          maxLength: 500,
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 8),
          Text(error, style: tema.bodyMedium.copyWith(color: tema.error)),
        ],
      ],
    );
  }

  Widget _etiqueta(FlutterFlowTheme tema, String texto) =>
      Text(texto, style: tema.bodyMedium.copyWith(fontWeight: FontWeight.w600));

  InputDecoration _estiloCampo(FlutterFlowTheme tema) {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: tema.alternate),
    );
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: tema.primaryBackground,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      border: borde,
      enabledBorder: borde,
      focusedBorder: borde.copyWith(
        borderSide: BorderSide(color: tema.primary, width: 1.5),
      ),
    );
  }
}
