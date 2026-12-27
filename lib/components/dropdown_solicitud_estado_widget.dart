import '/flutter_flow/solicitud_status_helpers.dart';
import '/backend/api_requests/api_calls.dart';
import '/backend/supabase/supabase.dart';
import '/components/finalizar_servicio2_widget.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'dropdown_solicitud_estado_model.dart';
export 'dropdown_solicitud_estado_model.dart';

class DropdownSolicitudEstadoWidget extends StatefulWidget {
  const DropdownSolicitudEstadoWidget({
    super.key,
    required this.estadoActual,
    this.estadoVisible,
    required this.index,
    required this.solicitudId,
    required this.actionnavegacion,
    this.userid,
  });

  final String? estadoActual;
  final String? estadoVisible;
  final int? index;
  final String? solicitudId;
  final Future Function()? actionnavegacion;
  final String? userid;

  @override
  State<DropdownSolicitudEstadoWidget> createState() =>
      _DropdownSolicitudEstadoWidgetState();
}

class _DropdownSolicitudEstadoWidgetState
    extends State<DropdownSolicitudEstadoWidget> {
  late DropdownSolicitudEstadoModel _model;
  bool _cambiandoEstado = false;

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => DropdownSolicitudEstadoModel());

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.maybeDispose();

    super.dispose();
  }

  Future<void> _cambiarEstadoDesdeAdmin(String estado) async {
    final id = widget.solicitudId;
    if (_cambiandoEstado || id == null) return;

    setState(() => _cambiandoEstado = true);
    try {
      await SupaFlow.client.functions.invoke('solicitudes-finanzas', body: {
        'accion': estado == 'en camino' ? 'activar_admin' : 'iniciar_admin',
        'id': id,
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No se pudo marcar la solicitud como ${solicitudStatusLabel(estado)}.',
          ),
        ),
      );
      return;
    } finally {
      if (mounted) setState(() => _cambiandoEstado = false);
    }
    if (mounted) await widget.actionnavegacion?.call();
  }

  @override
  Widget build(BuildContext context) {
    final estadoVisible = widget.estadoVisible ?? widget.estadoActual;
    return Container(
      width: 160.0,
      decoration: BoxDecoration(
        color: Color(0xFFF6F5F3),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(
          color: FlutterFlowTheme.of(context).tertiary,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            splashColor: Colors.transparent,
            focusColor: Colors.transparent,
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            onTap: () async {
              Navigator.pop(context);
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(
                  Icons.keyboard_arrow_down_sharp,
                  color: FlutterFlowTheme.of(context).primaryText,
                  size: 24.0,
                ),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: solicitudStatusBackgroundColor(estadoVisible),
                      borderRadius: BorderRadius.circular(24.0),
                      shape: BoxShape.rectangle,
                      border: Border.all(
                        color: solicitudStatusForegroundColor(estadoVisible),
                      ),
                    ),
                    alignment: AlignmentDirectional(0.0, 0.0),
                    child: Padding(
                      padding:
                          EdgeInsetsDirectional.fromSTEB(8.0, 2.0, 8.0, 2.0),
                      child: Text(
                        solicitudStatusLabel(estadoVisible),
                        maxLines: 2,
                        style: FlutterFlowTheme.of(context).bodyMedium.override(
                              font: GoogleFonts.inter(
                                fontWeight: FontWeight.w500,
                                fontStyle: FlutterFlowTheme.of(context)
                                    .bodyMedium
                                    .fontStyle,
                              ),
                              color: solicitudStatusForegroundColor(estadoVisible),
                              fontSize: 16.0,
                              letterSpacing: 0.0,
                              fontWeight: FontWeight.w500,
                              fontStyle: FlutterFlowTheme.of(context)
                                  .bodyMedium
                                  .fontStyle,
                            ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Builder(
            builder: (context) {
              final estadoActual =
                  estadoSolicitudParaFiltro(widget.estadoActual);
              final listaOpciones = usaEstadosSprint3
                  ? [
                      if (estadoActual == 'aceptadas')
                        'en camino',
                      if (const {
                        'entrantes',
                        'aceptadas',
                        'en camino',
                        'canceladas',
                      }.contains(estadoActual))
                        'en proceso',
                      'finalizadas',
                      if (estadoActual != 'finalizadas') 'canceladas',
                      'reagendadas',
                    ]
                  : _model.opciones.toList();

              return Column(
                mainAxisSize: MainAxisSize.max,
                children:
                    List.generate(listaOpciones.length, (listaOpcionesIndex) {
                  final listaOpcionesItem = listaOpciones[listaOpcionesIndex];
                  return Visibility(
                    visible: estadoActual != listaOpcionesItem &&
                        listaOpcionesItem != 'iniciadas' &&
                        (usaEstadosSprint3 || listaOpcionesItem != 'en camino'),
                    child: Builder(
                      builder: (context) => Padding(
                        padding:
                            EdgeInsetsDirectional.fromSTEB(0.0, 4.0, 0.0, 4.0),
                        child: InkWell(
                          splashColor: Colors.transparent,
                          focusColor: Colors.transparent,
                          hoverColor: Colors.transparent,
                          highlightColor: Colors.transparent,
                          onTap: () async {
                            if (_cambiandoEstado) return;
                            if (listaOpcionesItem == 'en camino' ||
                                (usaEstadosSprint3 &&
                                    listaOpcionesItem == 'en proceso')) {
                              await _cambiarEstadoDesdeAdmin(listaOpcionesItem);
                              return;
                            }
                            final solicitudId = widget.solicitudId;
                            final userId = widget.userid;
                            final onGuardado = widget.actionnavegacion;

                            if (listaOpcionesItem == 'finalizadas') {
                              final finalizada = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) {
                                  return Dialog(
                                    elevation: 0,
                                    insetPadding: EdgeInsets.zero,
                                    backgroundColor: Colors.transparent,
                                    alignment: AlignmentDirectional(0.0, 0.0)
                                        .resolve(Directionality.of(context)),
                                    child: FinalizarServicio2Widget(
                                      servicioId: solicitudId!,
                                    ),
                                  );
                                },
                              );
                              if (finalizada != true) return;
                            } else {
                              await SolicitudesServicioTable().update(
                                data: {
                                  'estado': listaOpcionesItem,
                                },
                                matchingRows: (rows) => rows.eqOrNull(
                                  'id',
                                  solicitudId,
                                ),
                              );
                            }

                            await onGuardado?.call();

                            await SenNotificationUserHulpCall.call(
                              userIdSupabase: userId,
                              title: 'Estado de tu solicitud: ${solicitudStatusLabel(listaOpcionesItem)}',
                              message: 'Haga click aqui para entrar',
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.max,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 10.0,
                                height: 10.0,
                                decoration: BoxDecoration(
                                  color: solicitudStatusBackgroundColor(listaOpcionesItem),
                                  borderRadius: BorderRadius.circular(24.0),
                                  border: Border.all(
                                    color: solicitudStatusForegroundColor(listaOpcionesItem),
                                  ),
                                ),
                              ),
                              Flexible(child: Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    0.0, 4.0, 0.0, 4.0),
                                child: Text(
                                  solicitudStatusLabel(listaOpcionesItem),
                                  style: FlutterFlowTheme.of(context)
                                      .bodyMedium
                                      .override(
                                        font: GoogleFonts.inter(
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .bodyMedium
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .bodyMedium
                                                  .fontStyle,
                                        ),
                                        letterSpacing: 0.0,
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .bodyMedium
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .bodyMedium
                                            .fontStyle,
                                      ),
                                ),
                              )),
                            ].divide(SizedBox(width: 10.0)),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ],
      ),
    );
  }
}
