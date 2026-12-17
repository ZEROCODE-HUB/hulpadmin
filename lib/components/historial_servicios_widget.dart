import '/components/modal_con_encabezado_fijo.dart';
import '/components/texto_tabla_completo.dart';
import '/backend/supabase/supabase.dart';
import '/components/hulp_avatar.dart';
import '/components/notificacioneliminar_widget.dart';
import '/components/responsive_layout_rows.dart';
import '/components/hulp_modal_actions.dart';
import '/flutter_flow/flutter_flow_data_table.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'historial_servicios_model.dart';
export 'historial_servicios_model.dart';

class HistorialServiciosWidget extends StatefulWidget {
  const HistorialServiciosWidget({
    super.key,
    required this.userId,
    this.proveedor,
    bool? isProveedor,
  }) : this.isProveedor = isProveedor ?? false;

  final String? userId;
  final VwProfesionalesCompletoRow? proveedor;
  final bool isProveedor;

  @override
  State<HistorialServiciosWidget> createState() =>
      _HistorialServiciosWidgetState();
}

class _HistorialServiciosWidgetState extends State<HistorialServiciosWidget> {
  late HistorialServiciosModel _model;

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => HistorialServiciosModel());

    // On component load action.
    SchedulerBinding.instance.addPostFrameCallback((_) async {
      if (widget!.isProveedor == true) {
        _model.listaProveedores =
            await VwSolicitudesServiciosCompletaTable().queryRows(
          queryFn: (q) => q.eqOrNull(
            'profesional_id',
            widget!.userId,
          ),
        );
        _model.listaHistorial = _model.listaProveedores!
            .toList()
            .cast<VwSolicitudesServiciosCompletaRow>();
        safeSetState(() {});
      } else {
        _model.listaUsuarios =
            await VwSolicitudesServiciosCompletaTable().queryRows(
          queryFn: (q) => q.eqOrNull(
            'usuario_id',
            widget!.userId,
          ),
        );
        _model.listaHistorial = _model.listaUsuarios!
            .toList()
            .cast<VwSolicitudesServiciosCompletaRow>();
        safeSetState(() {});
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.maybeDispose();

    super.dispose();
  }

  String? _primerTexto(List<String?> valores) {
    for (final valor in valores) {
      final texto = valor?.trim();
      if (texto != null && texto.isNotEmpty) return texto;
    }
    return null;
  }

  String _textoDato(String? valor) => _primerTexto([valor]) ?? 'Sin dato';

  String _valorCalificacion(double? valor) =>
      valor == null ? '—' : valor.toStringAsFixed(1);

  Widget _filaContactoProveedor(
    IconData icono,
    String etiqueta,
    String valor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 16.0, color: const Color(0xFF0D5639)),
          const SizedBox(width: 7.0),
          SizedBox(
            width: 58.0,
            child: Text(
              etiqueta,
              style: GoogleFonts.inter(
                fontSize: 12.0,
                color: const Color(0xFF68736D),
              ),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF202925),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricaProveedor({
    required IconData icono,
    required String valor,
    required String etiqueta,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 19.0, color: const Color(0xFF0D5639)),
        const SizedBox(height: 3.0),
        Text(
          valor,
          style: GoogleFonts.inter(
            fontSize: 16.0,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0D5639),
          ),
        ),
        Text(
          etiqueta,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style:
              GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF68736D)),
        ),
      ],
    );
  }

  Widget _buildPerfilProveedor(BuildContext context) {
    final historial = _model.listaHistorial.firstOrNull;
    final nombre = _primerTexto([
          widget.proveedor?.nombreCompleto,
          historial?.proveedorNombreCompleto,
          '${widget.proveedor?.nombres ?? historial?.proveedorNombres ?? ''} '
              '${widget.proveedor?.apellidos ?? historial?.proveedorApellidos ?? ''}',
        ]) ??
        'Proveedor';
    final idUsuario = historial?.proveedorIdUsuario ??
        widget.proveedor?.getField<int>('id_usuario');
    final telefono = _primerTexto([
      widget.proveedor?.telefono,
      historial?.proveedorTelefono,
    ]);
    final correo = _primerTexto([
      widget.proveedor?.correoElectronico,
      historial?.proveedorCorreo,
    ]);
    final foto = _primerTexto([
      widget.proveedor?.fotoPerfilUrl,
      historial?.proveedorFotoPerfil,
    ]);
    final calificacion = widget.proveedor?.promedioResenas ??
        historial?.proveedorCalificacionPromedio;
    final resenas =
        widget.proveedor?.totalResenas ?? historial?.proveedorTotalResenas;
    final completados = widget.proveedor?.serviciosRealizados ??
        historial?.proveedorServiciosCompletados;
    final detallesProveedor = <Widget>[
      _filaContactoProveedor(
        Icons.phone_outlined,
        'Teléfono',
        _textoDato(telefono),
      ),
      _filaContactoProveedor(
        Icons.mail_outline_rounded,
        'Correo',
        _textoDato(correo),
      ),
    ];

    Widget construirIdentidad() => Row(
          children: [
            HulpAvatar(
              photoUrl: foto,
              name: nombre,
              size: 64.0,
              backgroundColor: const Color(0xFFDCEADF),
              foregroundColor: const Color(0xFF0D5639),
            ),
            const SizedBox(width: 12.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombre,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 17.0,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF202925),
                    ),
                  ),
                  const SizedBox(height: 5.0),
                  Text(
                    'ID usuario: ${idUsuario?.toString() ?? '—'}',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      color: const Color(0xFF68736D),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

    Widget construirMetricas() => Row(
          children: [
            Expanded(
              child: _metricaProveedor(
                icono: Icons.star_outline_rounded,
                valor: _valorCalificacion(calificacion),
                etiqueta: 'Calificación promedio',
              ),
            ),
            Expanded(
              child: _metricaProveedor(
                icono: Icons.rate_review_outlined,
                valor: resenas?.toString() ?? '0',
                etiqueta: 'Total de reseñas',
              ),
            ),
            Expanded(
              child: _metricaProveedor(
                icono: Icons.layers_outlined,
                valor: completados?.toString() ?? '0',
                etiqueta: 'Servicios completados',
              ),
            ),
          ],
        );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0.0, 18.0, 0.0, 0.0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final esAncho = constraints.maxWidth >= 1000.0;
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14.0),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F8F4),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: const Color(0xFFE0EAE2)),
            ),
            child: esAncho
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 3, child: construirIdentidad()),
                      Container(
                        height: 64.0,
                        width: 1.0,
                        color: const Color(0xFFD9E2DC),
                      ),
                      const SizedBox(width: 12.0),
                      Expanded(
                        flex: 4,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: detallesProveedor,
                        ),
                      ),
                      const SizedBox(width: 12.0),
                      Container(
                        height: 64.0,
                        width: 1.0,
                        color: const Color(0xFFD9E2DC),
                      ),
                      const SizedBox(width: 12.0),
                      Expanded(flex: 4, child: construirMetricas()),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      construirIdentidad(),
                      const Divider(
                        height: 24.0,
                        color: Color(0xFFD9E2DC),
                      ),
                      ...detallesProveedor,
                      const Divider(
                        height: 24.0,
                        color: Color(0xFFD9E2DC),
                      ),
                      construirMetricas(),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _celdaAccionesProveedor(
    VwSolicitudesServiciosCompletaRow solicitud,
  ) {
    if (solicitud.estadoSolicitud == 'canceladas' ||
        solicitud.estadoSolicitud == 'finalizadas') {
      return Text('—', style: GoogleFonts.inter(fontSize: 12.0));
    }
    return Tooltip(
      message: 'Cancelar solicitud',
      child: FlutterFlowIconButton(
        borderRadius: 6.0,
        buttonSize: 32.0,
        fillColor: const Color(0xFFB81C2C),
        icon: Icon(
          Icons.close_sharp,
          color: FlutterFlowTheme.of(context).info,
          size: 18.0,
        ),
        onPressed: () => _confirmarCancelacionProveedor(solicitud),
      ),
    );
  }

  Future<void> _confirmarCancelacionProveedor(
    VwSolicitudesServiciosCompletaRow solicitud,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16.0),
        backgroundColor: Colors.transparent,
        child: NotificacioneliminarWidget(
          titulo: 'Advertencia',
          texto: '¿Estas seguro de cancelar esta solicitud?',
          succes: false,
          action: () async {
            await SolicitudesServicioTable().update(
              data: {'estado': 'canceladas'},
              matchingRows: (rows) =>
                  rows.eqOrNull('id', solicitud.solicitudId),
            );
            solicitud.estadoSolicitud = 'canceladas';
            safeSetState(() {});
            Navigator.pop(dialogContext);
          },
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional(0.0, 0.0),
      child: Container(
        width: double.infinity,
        height: widget.isProveedor
            ? (MediaQuery.sizeOf(context).height < 760.0
                ? MediaQuery.sizeOf(context).height * 0.9
                : 680.0)
            : (MediaQuery.sizeOf(context).height < 840.0
                ? MediaQuery.sizeOf(context).height * 0.9
                : 750.0),
        constraints: BoxConstraints(
          maxWidth: widget.isProveedor ? 1160.0 : 980.0,
        ),
        decoration: BoxDecoration(
          color: FlutterFlowTheme.of(context).secondaryBackground,
          borderRadius: BorderRadius.circular(20.0),
        ),
        child: Form(
          key: _model.formKey,
          autovalidateMode: AutovalidateMode.disabled,
          child: Padding(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600.0 ? 12.0 : 24.0,
            ),
            child: ModalConEncabezadoFijo(
              encabezado: EncabezadoModal(
                alinearTituloIzquierda: widget.isProveedor,
                titulo: widget.isProveedor
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Historial de servicios',
                            style: FlutterFlowTheme.of(context)
                                .bodyMedium
                                .override(
                                  font: GoogleFonts.inter(
                                    fontWeight: FontWeight.w500,
                                    fontStyle: FlutterFlowTheme.of(context)
                                        .bodyMedium
                                        .fontStyle,
                                  ),
                                  fontSize: 22.0,
                                  letterSpacing: 0.0,
                                  fontWeight: FontWeight.w500,
                                  fontStyle: FlutterFlowTheme.of(context)
                                      .bodyMedium
                                      .fontStyle,
                                ),
                          ),
                          const SizedBox(width: 8.0),
                          const Icon(
                            Icons.event_note_rounded,
                            size: 20.0,
                            color: Color(0xFF0D5639),
                          ),
                        ],
                      )
                    : Text(
                        'Historial de servicios',
                        textAlign: TextAlign.center,
                        style: FlutterFlowTheme.of(context).bodyMedium.override(
                              font: GoogleFonts.inter(
                                fontWeight: FontWeight.w500,
                                fontStyle: FlutterFlowTheme.of(context)
                                    .bodyMedium
                                    .fontStyle,
                              ),
                              fontSize: 22.0,
                              letterSpacing: 0.0,
                              fontWeight: FontWeight.w500,
                              fontStyle: FlutterFlowTheme.of(context)
                                  .bodyMedium
                                  .fontStyle,
                            ),
                ),
              ),
              fijarPie: widget.isProveedor,
              cuerpo: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (widget.isProveedor) _buildPerfilProveedor(context),
                  if (!widget.isProveedor)
                    Padding(
                    padding:
                        EdgeInsetsDirectional.fromSTEB(0.0, 24.0, 0.0, 0.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ID usuario *',
                          style:
                              FlutterFlowTheme.of(context).bodyMedium.override(
                                    font: GoogleFonts.inter(
                                      fontWeight: FontWeight.w500,
                                      fontStyle: FlutterFlowTheme.of(context)
                                          .bodyMedium
                                          .fontStyle,
                                    ),
                                    fontSize: 16.0,
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.w500,
                                    fontStyle: FlutterFlowTheme.of(context)
                                        .bodyMedium
                                        .fontStyle,
                                  ),
                        ),
                        Container(
                          width: double.infinity,
                          height: 40.0,
                          decoration: BoxDecoration(
                            color: Color(0xFFFBFAF9),
                            borderRadius: BorderRadius.circular(6.0),
                            border: Border.all(
                              color: FlutterFlowTheme.of(context).alternate,
                            ),
                          ),
                          child: Align(
                            alignment: AlignmentDirectional(-1.0, 0.0),
                            child: Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                  8.0, 0.0, 0.0, 0.0),
                              child: Text(
                                valueOrDefault<String>(
                                  _model.listaHistorial.firstOrNull
                                      ?.clienteIdUsuario
                                      ?.toString(),
                                  'Sin datos',
                                ),
                                style: FlutterFlowTheme.of(context)
                                    .bodyMedium
                                    .override(
                                      font: GoogleFonts.inter(
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .bodyMedium
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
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
                            ),
                          ),
                        ),
                      ].divide(SizedBox(height: 8.0)),
                    ),
                  ),
                  if (!widget.isProveedor)
                    Padding(
                      padding:
                          EdgeInsetsDirectional.fromSTEB(0.0, 16.0, 0.0, 16.0),
                    child: ResponsiveToolbarRow(
                      breakpoint: 760.0,
                      wrapAlignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          'Resumen',
                          style:
                              FlutterFlowTheme.of(context).bodyMedium.override(
                                    font: GoogleFonts.inter(
                                      fontWeight: FlutterFlowTheme.of(context)
                                          .bodyMedium
                                          .fontWeight,
                                      fontStyle: FlutterFlowTheme.of(context)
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
                        Flexible(
                          child: Text(
                            'Activos actuales: ${_model.listaHistorial.where((e) => (e.estadoSolicitud != 'finalizadas') && (e.estadoSolicitud != 'canceladas')).toList().length.toString()}- Total completados:${_model.listaHistorial.where((e) => e.estadoSolicitud == 'finalizadas').toList().length.toString()}',
                            style: FlutterFlowTheme.of(context)
                                .bodyMedium
                                .override(
                                  font: GoogleFonts.inter(
                                    fontWeight: FlutterFlowTheme.of(context)
                                        .bodyMedium
                                        .fontWeight,
                                    fontStyle: FlutterFlowTheme.of(context)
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
                        ),
                      ],
                    ),
                  ),
                  if (widget.isProveedor) const SizedBox(height: 18.0),
                  Container(
                    height: MediaQuery.sizeOf(context).width < 600.0
                        ? 320.0
                        : (widget.isProveedor ? 390.0 : 450.0),
                    child: Builder(
                      builder: (context) {
                        final historialServicios =
                            _model.listaHistorial.toList();

                        return FlutterFlowDataTable<
                            VwSolicitudesServiciosCompletaRow>(
                          controller: _model.paginatedDataTableController,
                          data: historialServicios,
                          columnsBuilder: (onSortChanged) => [
                            DataColumn2(
                              label: DefaultTextStyle.merge(
                                softWrap: true,
                                child: Text(
                                  'Ticket',
                                  style: FlutterFlowTheme.of(context)
                                      .labelLarge
                                      .override(
                                        font: GoogleFonts.inter(
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontStyle,
                                        ),
                                        letterSpacing: 0.0,
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontStyle,
                                      ),
                                ),
                              ),
                            ),
                            DataColumn2(
                              label: DefaultTextStyle.merge(
                                softWrap: true,
                                child: Text(
                                  'Fecha y hora',
                                  style: FlutterFlowTheme.of(context)
                                      .labelLarge
                                      .override(
                                        font: GoogleFonts.inter(
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontStyle,
                                        ),
                                        letterSpacing: 0.0,
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontStyle,
                                      ),
                                ),
                              ),
                            ),
                            DataColumn2(
                              label: DefaultTextStyle.merge(
                                softWrap: true,
                                child: Text(
                                  'Servicio',
                                  style: FlutterFlowTheme.of(context)
                                      .labelLarge
                                      .override(
                                        font: GoogleFonts.inter(
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontStyle,
                                        ),
                                        letterSpacing: 0.0,
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontStyle,
                                      ),
                                ),
                              ),
                            ),
                            if (!widget.isProveedor)
                              DataColumn2(
                                label: DefaultTextStyle.merge(
                                  softWrap: true,
                                  child: Text(
                                    'ID proveedor',
                                  style: FlutterFlowTheme.of(context)
                                      .labelLarge
                                      .override(
                                        font: GoogleFonts.inter(
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontStyle,
                                        ),
                                        letterSpacing: 0.0,
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontStyle,
                                      ),
                                ),
                              ),
                            ),
                            DataColumn2(
                              label: DefaultTextStyle.merge(
                                softWrap: true,
                                child: Text(
                                  'Costo',
                                  style: FlutterFlowTheme.of(context)
                                      .labelLarge
                                      .override(
                                        font: GoogleFonts.inter(
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontStyle,
                                        ),
                                        letterSpacing: 0.0,
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontStyle,
                                      ),
                                ),
                              ),
                            ),
                            DataColumn2(
                              label: DefaultTextStyle.merge(
                                softWrap: true,
                                child: Text(
                                  'Estado',
                                  style: FlutterFlowTheme.of(context)
                                      .labelLarge
                                      .override(
                                        font: GoogleFonts.inter(
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontStyle,
                                        ),
                                        letterSpacing: 0.0,
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontStyle,
                                      ),
                                ),
                              ),
                            ),
                            DataColumn2(
                              label: DefaultTextStyle.merge(
                                softWrap: true,
                                child: Text(
                                  'Acciones',
                                  style: FlutterFlowTheme.of(context)
                                      .labelLarge
                                      .override(
                                        font: GoogleFonts.inter(
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelLarge
                                                  .fontStyle,
                                        ),
                                        letterSpacing: 0.0,
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .labelLarge
                                            .fontStyle,
                                      ),
                                ),
                              ),
                            ),
                          ],
                          dataRowBuilder: (historialServiciosItem,
                                  historialServiciosIndex,
                                  selected,
                                  onSelectChanged) =>
                              DataRow(
                            color: MaterialStateProperty.all(
                                FlutterFlowTheme.of(context)
                                    .secondaryBackground),
                            cells: [
                              TextoTablaCompleto(
                                '#${valueOrDefault<String>(
                                  historialServiciosItem.ticket?.toString(),
                                  '000',
                                )}',
                                style: FlutterFlowTheme.of(context)
                                    .bodyMedium
                                    .override(
                                      font: GoogleFonts.inter(
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .bodyMedium
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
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
                              TextoTablaCompleto(
                                '${dateTimeFormat("d/M/y", historialServiciosItem.fecha)} - ${dateTimeFormat("Hm", historialServiciosItem.hora?.time)}',
                                style: FlutterFlowTheme.of(context)
                                    .bodyMedium
                                    .override(
                                      font: GoogleFonts.inter(
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .bodyMedium
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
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
                              TextoTablaCompleto(
                                valueOrDefault<String>(
                                  historialServiciosItem.servicioNombre,
                                  'Sin datos',
                                ),
                                style: FlutterFlowTheme.of(context)
                                    .bodyMedium
                                    .override(
                                      font: GoogleFonts.inter(
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .bodyMedium
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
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
                              if (!widget.isProveedor)
                                TextoTablaCompleto(
                                  valueOrDefault<String>(
                                    historialServiciosItem.proveedorIdUsuario
                                      ?.toString(),
                                  '0',
                                ),
                                style: FlutterFlowTheme.of(context)
                                    .bodyMedium
                                    .override(
                                      font: GoogleFonts.inter(
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .bodyMedium
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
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
                              TextoTablaCompleto(
                                '\$${historialServiciosItem.precioTotal?.toString()}',
                                style: FlutterFlowTheme.of(context)
                                    .bodyMedium
                                    .override(
                                      font: GoogleFonts.inter(
                                        fontWeight: FlutterFlowTheme.of(context)
                                            .bodyMedium
                                            .fontWeight,
                                        fontStyle: FlutterFlowTheme.of(context)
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
                              Container(
                                height: 32.0,
                                decoration: BoxDecoration(
                                  color: historialServiciosItem
                                              .estadoSolicitud ==
                                          'entrantes'
                                      ? Color(0xFFE9EBEC)
                                      : (historialServiciosItem
                                                  .estadoSolicitud ==
                                              'aceptadas'
                                          ? Color(0xFFD6EAFF)
                                          : (historialServiciosItem
                                                      .estadoSolicitud ==
                                                  'finalizadas'
                                              ? Color(0xFFDFF9D2)
                                              : (historialServiciosItem
                                                          .estadoSolicitud ==
                                                      'canceladas'
                                                  ? Color(0xFFF9DCDF)
                                                  : Color(0xFFFFF5D6)))),
                                  borderRadius: BorderRadius.circular(24.0),
                                  shape: BoxShape.rectangle,
                                  border: Border.all(
                                    color: historialServiciosItem
                                                .estadoSolicitud ==
                                            'entrantes'
                                        ? Color(0xFF6C757D)
                                        : (historialServiciosItem
                                                    .estadoSolicitud ==
                                                'aceptadas'
                                            ? Color(0xFF007BFF)
                                            : (historialServiciosItem
                                                        .estadoSolicitud ==
                                                    'finalizadas'
                                                ? Color(0xFF388212)
                                                : (historialServiciosItem
                                                            .estadoSolicitud ==
                                                        'canceladas'
                                                    ? Color(0xFFDC3545)
                                                    : Color(0xFFD6A100)))),
                                  ),
                                ),
                                alignment: AlignmentDirectional(0.0, 0.0),
                                child: Padding(
                                  padding: EdgeInsetsDirectional.fromSTEB(
                                      8.0, 2.0, 8.0, 2.0),
                                  child: TextoTablaCompleto(
                                    historialServiciosItem.estadoSolicitud ==
                                            'entrantes'
                                        ? 'Pendiente'
                                        : (historialServiciosItem
                                                    .estadoSolicitud ==
                                                'aceptadas'
                                            ? 'Activo'
                                            : (historialServiciosItem
                                                        .estadoSolicitud ==
                                                    'canceladas'
                                                ? 'Cancelado'
                                                : (historialServiciosItem
                                                            .estadoSolicitud ==
                                                        'finalizadas'
                                                    ? 'Finalizado'
                                                    : 'En curso'))),
                                    style: FlutterFlowTheme.of(context)
                                        .bodyMedium
                                        .override(
                                          font: GoogleFonts.inter(
                                            fontWeight: FontWeight.w500,
                                            fontStyle:
                                                FlutterFlowTheme.of(context)
                                                    .bodyMedium
                                                    .fontStyle,
                                          ),
                                          color: historialServiciosItem
                                                      .estadoSolicitud ==
                                                  'entrantes'
                                              ? Color(0xFF6C757D)
                                              : (historialServiciosItem
                                                          .estadoSolicitud ==
                                                      'aceptadas'
                                                  ? Color(0xFF007BFF)
                                                  : (historialServiciosItem
                                                              .estadoSolicitud ==
                                                          'finalizadas'
                                                      ? Color(0xFF388212)
                                                      : (historialServiciosItem
                                                                  .estadoSolicitud ==
                                                              'canceladas'
                                                          ? Color(0xFFDC3545)
                                                          : Color(
                                                              0xFFD6A100)))),
                                          fontSize: 16.0,
                                          letterSpacing: 0.0,
                                          fontWeight: FontWeight.w500,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .bodyMedium
                                                  .fontStyle,
                                        ),
                                  ),
                                ),
                              ),
                              if (widget.isProveedor)
                                _celdaAccionesProveedor(historialServiciosItem)
                              else
                                Visibility(
                                  visible: (historialServiciosItem
                                            .estadoSolicitud !=
                                        'finalizadas') &&
                                    (historialServiciosItem.estadoSolicitud !=
                                        'canceladas'),
                                child: Builder(
                                  builder: (context) => FlutterFlowIconButton(
                                    borderRadius: 6.0,
                                    buttonSize: 32.0,
                                    fillColor: Color(0xFFB81C2C),
                                    icon: Icon(
                                      Icons.close_sharp,
                                      color: FlutterFlowTheme.of(context).info,
                                      size: 18.0,
                                    ),
                                    onPressed: () async {
                                      await showDialog(
                                        context: context,
                                        builder: (dialogContext) {
                                          return Dialog(
                                            elevation: 0,
                                            insetPadding:
                                                const EdgeInsets.all(16.0),
                                            backgroundColor: Colors.transparent,
                                            alignment: AlignmentDirectional(
                                                    0.0, 0.0)
                                                .resolve(
                                                    Directionality.of(context)),
                                            child: NotificacioneliminarWidget(
                                              titulo: 'Advertencia',
                                              texto:
                                                  '¿Estas seguro de cancelar esta solicitud?',
                                              succes: false,
                                              action: () async {
                                                await SolicitudesServicioTable()
                                                    .update(
                                                  data: {
                                                    'estado': 'canceladas',
                                                  },
                                                  matchingRows: (rows) =>
                                                      rows.eqOrNull(
                                                    'id',
                                                    historialServiciosItem
                                                        .solicitudId,
                                                  ),
                                                );
                                                Navigator.pop(context);
                                              },
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ].map((c) => DataCell(c)).toList(),
                          ),
                          paginated: true,
                          selectable: false,
                          hidePaginator: false,
                          showFirstLastButtons: false,
                          minWidth: widget.isProveedor ? 1040.0 : 1100.0,
                          headingRowHeight: 56.0,
                          dataRowHeight: 48.0,
                          columnSpacing: 20.0,
                          headingRowColor: Color(0xFFFBFAF9),
                          borderRadius: BorderRadius.circular(8.0),
                          addHorizontalDivider: true,
                          addTopAndBottomDivider: false,
                          hideDefaultHorizontalDivider: true,
                          horizontalDividerColor:
                              FlutterFlowTheme.of(context).secondaryBackground,
                          horizontalDividerThickness: 1.0,
                          addVerticalDivider: false,
                        );
                      },
                    ),
                  ),
                  Align(
                    key: widget.isProveedor ? modalFixedFooterKey : null,
                    alignment: AlignmentDirectional(1.0, -1.0),
                    child: Padding(
                      padding:
                          EdgeInsetsDirectional.fromSTEB(
                        0.0,
                        widget.isProveedor ? 0.0 : 18.0,
                        0.0,
                        0.0,
                      ),
                      child: hulpModalCloseButton(
                        text: 'Cerrar',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
