import '/components/texto_tabla_completo.dart';
import '/backend/supabase/supabase.dart';
import '/components/crear_servicio_widget.dart';
import '/components/editar_servicio_widget.dart';
import '/components/notificacion2_widget.dart';
import '/components/notificacioneliminar_widget.dart';
import '/components/ver_servicio_widget.dart';
import '/components/responsive_layout_rows.dart';
import '/app_state.dart';
import '/flutter_flow/flutter_flow_data_table.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/dialog_helpers.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import '/web/menu/menu_widget.dart';
import '/web/shared/admin_loading_skeleton.dart';
import '/web/shared/admin_page_spacing.dart';
import 'dart:ui';
import '/index.dart';
import 'dart:async';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/material.dart';
import '/components/hulp_input_decoration.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:provider/provider.dart';
import 'servicios_model.dart';
export 'servicios_model.dart';

class ServiciosWidget extends StatefulWidget {
  const ServiciosWidget({
    super.key,
    required this.subcategoria,
    required this.categoria,
  });

  final VwResumenSubcategoriasRow? subcategoria;
  final VwResumenCategoriasRow? categoria;

  static String routeName = 'Servicios';
  static String routePath = '/servicios';

  @override
  State<ServiciosWidget> createState() => _ServiciosWidgetState();
}

class _ServiciosWidgetState extends State<ServiciosWidget> {
  late ServiciosModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  Future<void> _confirmarEliminacionServicio(String? servicioId) async {
    if (servicioId == null) return;

    String? mensaje;
    var eliminado = false;
    await showCenteredDialog(
      context,
      NotificacioneliminarWidget(
        titulo: 'Eliminar servicio',
        texto: '¿Seguro de borrar este servicio?',
        succes: false,
        action: () async {
          try {
            await ServiciosTable().delete(
              matchingRows: (rows) => rows.eq('id', servicioId),
            );
            eliminado = true;
            mensaje = 'Servicio eliminado exitosamente';
          } on PostgrestException catch (error) {
            mensaje = switch (error.code) {
              '23503'
                  when error.message
                      .contains('solicitudes_servicio_servicio_id_fkey') =>
                'No puedes eliminar este servicio porque tiene solicitudes vinculadas.',
              '23503' =>
                'No puedes eliminar este servicio porque tiene registros vinculados.',
              _ => 'No se pudo eliminar el servicio. Inténtalo de nuevo.',
            };
          }
        },
      ),
    );

    if (!mounted || mensaje == null) return;
    await showCenteredDialog(
      context,
      Notificacion2Widget(
        titulo: 'Servicio',
        texto: mensaje,
        boton: 'Aceptar',
        succes: eliminado,
        action: eliminado
            ? () async {
                context.pushNamed(
                  ServiciosWidget.routeName,
                  queryParameters: {
                    'subcategoria': serializeParam(
                      widget.subcategoria,
                      ParamType.SupabaseRow,
                    ),
                    'categoria':
                        serializeParam(widget.categoria, ParamType.SupabaseRow),
                  }.withoutNulls,
                );
              }
            : null,
      ),
    );
  }

  void _actualizarServiciosTrasEditar() {
    if (!mounted) return;
    setState(() {
      _model.requestCompleter = null;
      _model.containerSupabaseStream = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Servicio editado exitosamente')),
    );
  }

  Future<void> _mostrarDetalleServicio(VwResumenServiciosRow servicio) async {
    final servicioId = servicio.id;
    if (servicioId == null) return;

    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: EdgeInsets.zero,
        backgroundColor: Colors.transparent,
        alignment: AlignmentDirectional(0.0, 0.0)
            .resolve(Directionality.of(context)),
        child: GestureDetector(
          onTap: () {
            FocusScope.of(dialogContext).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: VerServicioWidget(servicioId: servicioId),
        ),
      ),
    );
  }

  Widget _buildServiceStatus(String? value) {
    final status = value?.trim() ?? '';
    final isActive = status.toLowerCase() == 'activo';
    final backgroundColor = isActive
        ? const Color(0xFFD9F3DC)
        : const Color(0xFFF1E9E7);
    final textColor = isActive
        ? const Color(0xFF17652E)
        : const Color(0xFF795548);
    final label = status.isEmpty
        ? 'Sin estado'
        : '${status[0].toUpperCase()}${status.substring(1)}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildServiceFilters(List<VwResumenServiciosRow> rows) {
    final selectedStatus = _model.dropDownValue;
    final total = selectedStatus == null || selectedStatus.isEmpty
        ? rows.length
        : rows.where((row) => row.estado == selectedStatus).length;
    final textStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(),
          fontSize: 16.0,
          letterSpacing: 0.0,
        );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0.0, 24.0, 0.0, 0.0),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFFBFAF9),
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(color: const Color(0x7C766C4D), width: 0.5),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6.0),
          child: ResponsiveProviderFilterLayout(
            label: Text('Filtrar por:', style: textStyle),
            filters: [
              ResponsiveFilterField(
                selector: FlutterFlowDropDown<String>(
                  controller: _model.dropDownValueController ??=
                      FormFieldController<String>(null),
                  options: rows
                      .unique((row) => row.estado!)
                      .map((row) => row.estado)
                      .withoutNulls
                      .toList(),
                  onChanged: (value) => safeSetState(
                    () => _model.dropDownValue = value,
                  ),
                  width: 200.0,
                  height: 48.0,
                  textStyle: textStyle,
                  hintText: 'Estado',
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: FlutterFlowTheme.of(context).secondaryText,
                    size: 24.0,
                  ),
                  fillColor: const Color(0xFFFBFAF9),
                  elevation: 2.0,
                  borderColor: const Color(0xFFDFDFDF),
                  borderWidth: 1.0,
                  borderRadius: 8.0,
                  margin: const EdgeInsetsDirectional.fromSTEB(
                    12.0,
                    0.0,
                    12.0,
                    0.0,
                  ),
                  hidesUnderline: true,
                  isOverButton: false,
                  isSearchable: false,
                  isMultiSelect: false,
                ),
                clearAction: _model.dropDownValue == null ||
                        _model.dropDownValue == ''
                    ? null
                    : Padding(
                        padding:
                            const EdgeInsetsDirectional.only(start: 4.0),
                        child: InkWell(
                          onTap: () => safeSetState(() {
                            _model.dropDownValueController?.reset();
                            _model.dropDownValue = null;
                          }),
                          child: const Icon(
                            Icons.close,
                            color: Color(0xFFE20E0E),
                            size: 24.0,
                          ),
                        ),
                      ),
              ),
            ],
            summary: RichText(
              textScaler: MediaQuery.of(context).textScaler,
              text: TextSpan(
                style: FlutterFlowTheme.of(context).bodyMedium.override(
                      font: GoogleFonts.inter(),
                      color: const Color(0xFF0B6244),
                      fontSize: 16.0,
                    ),
                children: [
                  const TextSpan(text: 'Total registrados: '),
                  TextSpan(
                    text: total.toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 20.0,
                    ),
                  ),
                ],
              ),
            ),
            breakpoint: 900.0,
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => ServiciosModel());

    _model.textController ??= TextEditingController();
    _model.textFieldFocusNode ??= FocusNode();

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  Widget _buildBreadcrumb(BuildContext context) {
    return ResponsiveToolbarRow(
  breakpoint: 980,
  children: [
        InkWell(
          splashColor: Colors.transparent,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          highlightColor:
              Colors.transparent,
          onTap: () async {
            context.pushNamed(
              DashboardWidget.routeName,
              extra: <String, dynamic>{
                '__transition_info__':
                    TransitionInfo(
                  hasTransition: true,
                  transitionType:
                      PageTransitionType
                          .fade,
                  duration: Duration(
                      milliseconds: 0),
                ),
              },
            );
          },
          child: Text(
            'Inicio',
            style: FlutterFlowTheme.of(
                    context)
                .bodyMedium
                .override(
                  font: GoogleFonts.inter(
                    fontWeight:
                        FontWeight.w500,
                    fontStyle:
                        FontStyle.italic,
                  ),
                  color: Color(0xFF5E252B),
                  fontSize: 16.0,
                  letterSpacing: 0.0,
                  fontWeight:
                      FontWeight.w500,
                  fontStyle:
                      FontStyle.italic,
                ),
          ),
        ),
        Padding(
          padding: EdgeInsetsDirectional
              .fromSTEB(8.0, 0.0, 4.0, 0.0),
          child: Icon(
            Icons.chevron_right,
            color: Color(0xFF5E252B),
            size: 24.0,
          ),
        ),
        InkWell(
          splashColor: Colors.transparent,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          highlightColor:
              Colors.transparent,
          onTap: () async {
            context.pushNamed(
              CategoriasWidget.routeName,
              extra: <String, dynamic>{
                '__transition_info__':
                    TransitionInfo(
                  hasTransition: true,
                  transitionType:
                      PageTransitionType
                          .fade,
                  duration: Duration(
                      milliseconds: 0),
                ),
              },
            );
          },
          child: Text(
            'Categorías',
            style: FlutterFlowTheme.of(
                    context)
                .bodyMedium
                .override(
                  font: GoogleFonts.inter(
                    fontWeight:
                        FontWeight.w500,
                    fontStyle:
                        FontStyle.italic,
                  ),
                  color: Color(0xFF5E252B),
                  fontSize: 16.0,
                  letterSpacing: 0.0,
                  fontWeight:
                      FontWeight.w500,
                  fontStyle:
                      FontStyle.italic,
                ),
          ),
        ),
        Padding(
          padding: EdgeInsetsDirectional
              .fromSTEB(8.0, 0.0, 4.0, 0.0),
          child: Icon(
            Icons.chevron_right,
            color: Color(0xFF5E252B),
            size: 24.0,
          ),
        ),
        InkWell(
          splashColor: Colors.transparent,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          highlightColor:
              Colors.transparent,
          onTap: () async {
            context.pushNamed(
              SubcategoriaWidget.routeName,
              queryParameters: {
                'categoria': serializeParam(
                  widget!.categoria,
                  ParamType.SupabaseRow,
                ),
              }.withoutNulls,
              extra: <String, dynamic>{
                '__transition_info__':
                    TransitionInfo(
                  hasTransition: true,
                  transitionType:
                      PageTransitionType
                          .fade,
                  duration: Duration(
                      milliseconds: 0),
                ),
              },
            );
          },
          child: Text(
            valueOrDefault<String>(
              widget!.subcategoria?.nombre,
              'Subcategoría',
            ),
            style: FlutterFlowTheme.of(
                    context)
                .bodyMedium
                .override(
                  font: GoogleFonts.inter(
                    fontWeight:
                        FontWeight.w500,
                    fontStyle:
                        FontStyle.italic,
                  ),
                  color: Color(0xFF5E252B),
                  fontSize: 16.0,
                  letterSpacing: 0.0,
                  fontWeight:
                      FontWeight.w500,
                  fontStyle:
                      FontStyle.italic,
                ),
          ),
        ),
        Padding(
          padding: EdgeInsetsDirectional
              .fromSTEB(8.0, 0.0, 4.0, 0.0),
          child: Icon(
            Icons.chevron_right,
            color: Color(0xFF5E252B),
            size: 24.0,
          ),
        ),
        InkWell(
          splashColor: Colors.transparent,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          highlightColor:
              Colors.transparent,
          onTap: () async {
            context.pushNamed(
              ServiciosWidget.routeName,
              queryParameters: {
                'subcategoria':
                    serializeParam(
                  widget!.subcategoria,
                  ParamType.SupabaseRow,
                ),
                'categoria': serializeParam(
                  widget!.categoria,
                  ParamType.SupabaseRow,
                ),
              }.withoutNulls,
              extra: <String, dynamic>{
                '__transition_info__':
                    TransitionInfo(
                  hasTransition: true,
                  transitionType:
                      PageTransitionType
                          .fade,
                  duration: Duration(
                      milliseconds: 0),
                ),
              },
            );
          },
          child: Text(
            'Servicios',
            style: FlutterFlowTheme.of(
                    context)
                .bodyMedium
                .override(
                  font: GoogleFonts.inter(
                    fontWeight:
                        FontWeight.w500,
                    fontStyle:
                        FontStyle.italic,
                  ),
                  color: Color(0xFF5E252B),
                  fontSize: 16.0,
                  letterSpacing: 0.0,
                  fontWeight:
                      FontWeight.w500,
                  fontStyle:
                      FontStyle.italic,
                ),
          ),
        ),
  ],
);
  }


  @override
  Widget build(BuildContext context) {
    context.watch<FFAppState>();
    final screenSize = MediaQuery.sizeOf(context);
    final contentWidth = screenSize.width -
        (MenuWidget.esMovil(context)
            ? 0.0
            : (FFAppState().MenuAbierto ? 280.0 : 112.0));
    final contentPadding = AdminPageSpacing.contentHorizontal(context);
    final searchPadding = AdminPageSpacing.headerHorizontal(context);
    final searchWidth = (contentWidth - searchPadding * 2 - 68.0)
        .clamp(160.0, AdminHeaderSearchWidth.standardWidth)
        .toDouble();
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        appBar: MenuWidget.barraMovil(context),
        drawer: MenuWidget.menuMovil(context),
        key: scaffoldKey,
        backgroundColor: FlutterFlowTheme.of(context).secondaryBackground,
        body: SafeArea(
          top: true,
          child: Align(
            alignment: AlignmentDirectional(0.0, -1.0),
            child: Row(
              mainAxisSize: MainAxisSize.max,
              children: [
                wrapWithModel(
                  model: _model.menuModel,
                  updateCallback: () => safeSetState(() {}),
                  child: MenuWidget(),
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      Container(
                        width: double.infinity,
                        height: 72.0,
                        decoration: BoxDecoration(
                          color: Color(0xFFEEECE8),
                          border: Border.all(
                            color: Color(0xFFD9C19C),
                            width: 0.5,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.max,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (MenuWidget.breadcrumbEnBarraSuperior(context)) ...[
                              Padding(
                                padding: const EdgeInsetsDirectional.only(start: 24.0),
                                child: _buildBreadcrumb(context),
                              ),
                            ],
                            const Spacer(),
                            Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                  searchPadding, 0.0, 12.0, 0.0),
                              child: Container(
                                width: searchWidth,
                                child: TextFormField(
                                  controller: _model.textController,
                                  focusNode: _model.textFieldFocusNode,
                                  onChanged: (_) => EasyDebounce.debounce(
                                    '_model.textController',
                                    Duration(milliseconds: 2000),
                                    () async {
                                      safeSetState(
                                          () => _model.requestCompleter = null);
                                      await _model.waitForRequestCompleted();
                                    },
                                  ),
                                  autofocus: false,
                                  obscureText: false,
                                  decoration: decorarInputHulp(context, InputDecoration(
                                    isDense: true,
                                    labelStyle: FlutterFlowTheme.of(context)
                                        .labelMedium
                                        .override(
                                          font: GoogleFonts.inter(
                                            fontWeight:
                                                FlutterFlowTheme.of(context)
                                                    .labelMedium
                                                    .fontWeight,
                                            fontStyle:
                                                FlutterFlowTheme.of(context)
                                                    .labelMedium
                                                    .fontStyle,
                                          ),
                                          fontSize: 14.0,
                                          letterSpacing: 0.0,
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelMedium
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelMedium
                                                  .fontStyle,
                                        ),
                                    hintText: 'Buscar servicio',
                                    hintStyle: FlutterFlowTheme.of(context)
                                        .labelMedium
                                        .override(
                                          font: GoogleFonts.inter(
                                            fontWeight:
                                                FlutterFlowTheme.of(context)
                                                    .labelMedium
                                                    .fontWeight,
                                            fontStyle:
                                                FlutterFlowTheme.of(context)
                                                    .labelMedium
                                                    .fontStyle,
                                          ),
                                          color: FlutterFlowTheme.of(context)
                                              .secondary,
                                          fontSize: 16.0,
                                          letterSpacing: 0.0,
                                          fontWeight:
                                              FlutterFlowTheme.of(context)
                                                  .labelMedium
                                                  .fontWeight,
                                          fontStyle:
                                              FlutterFlowTheme.of(context)
                                                  .labelMedium
                                                  .fontStyle,
                                        ),
                                    enabledBorder: OutlineInputBorder(
                                      borderSide: BorderSide(
                                        color: Color(0xFF8A8A8A),
                                        width: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(8.0),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderSide: BorderSide(
                                        color: Color(0x00000000),
                                        width: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(8.0),
                                    ),
                                    errorBorder: OutlineInputBorder(
                                      borderSide: BorderSide(
                                        color:
                                            FlutterFlowTheme.of(context).error,
                                        width: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(8.0),
                                    ),
                                    focusedErrorBorder: OutlineInputBorder(
                                      borderSide: BorderSide(
                                        color:
                                            FlutterFlowTheme.of(context).error,
                                        width: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(8.0),
                                    ),
                                    filled: true,
                                    fillColor: FlutterFlowTheme.of(context)
                                        .secondaryBackground,
                                  )),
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
                                  cursorColor:
                                      FlutterFlowTheme.of(context).primaryText,
                                  validator: _model.textControllerValidator
                                      .asValidator(context),
                                ),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                            16.0, 12.0, searchPadding, 12.0),
                              child: Icon(
                                Icons.notifications_none,
                                color: FlutterFlowTheme.of(context).accent3,
                                size: 24.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: FutureBuilder<List<VwResumenServiciosRow>>(
                          future: (_model.requestCompleter ??= Completer<
                                  List<VwResumenServiciosRow>>()
                                ..complete(VwResumenServiciosTable().queryRows(
                                  queryFn: (q) => q
                                      .ilike(
                                        'nombre',
                                        '%${_model.textController.text}%',
                                      )
                                      .eqOrNull(
                                        'subcategoria_id',
                                        widget!.subcategoria?.id,
                                      ),
                                )))
                              .future,
                          builder: (context, snapshot) {
                            // Customize what your widget looks like when it's loading.
                            if (!snapshot.hasData) {
                              return Center(
                                child: SizedBox(
                                  width: 50.0,
                                  height: 50.0,
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      FlutterFlowTheme.of(context).primary,
                                    ),
                                  ),
                                ),
                              );
                            }
                            List<VwResumenServiciosRow>
                                containerfiltroVwResumenServiciosRowList =
                                snapshot.data!;

                            return Container(
                              decoration: BoxDecoration(),
                              child: Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    contentPadding, 16.0, contentPadding, 0.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.max,
                                  children: [
                                    if (!MenuWidget.breadcrumbEnBarraSuperior(context)) _buildBreadcrumb(context),
                                    Padding(
                                      padding: EdgeInsetsDirectional.fromSTEB(
                                          0.0, 16.0, 0.0, 0.0),
                                      child: ResponsiveHeadingActionRow(
                                        mainAxisSize: MainAxisSize.max,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Servicios de ${widget!.subcategoria?.nombre}',
                                            style: FlutterFlowTheme.of(context)
                                                .bodyMedium
                                                .override(
                                                  font: GoogleFonts.inter(
                                                    fontWeight: FontWeight.bold,
                                                    fontStyle:
                                                        FlutterFlowTheme.of(
                                                                context)
                                                            .bodyMedium
                                                            .fontStyle,
                                                  ),
                                                  color: FlutterFlowTheme.of(
                                                          context)
                                                      .primary,
                                                  fontSize: 28.0,
                                                  letterSpacing: 0.0,
                                                  fontWeight: FontWeight.bold,
                                                  fontStyle:
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .bodyMedium
                                                          .fontStyle,
                                                ),
                                          ),
                                          Builder(
                                            builder: (context) =>
                                                FFButtonWidget(
                                              onPressed: () async {
                                                await showDialog(
                                                  context: context,
                                                  builder: (dialogContext) {
                                                    return Dialog(
                                                      elevation: 0,
                                                      insetPadding:
                                                          const EdgeInsets.all(16.0),
                                                      backgroundColor:
                                                          Colors.transparent,
                                                      alignment:
                                                          AlignmentDirectional(
                                                                  0.0, 0.0)
                                                              .resolve(
                                                                  Directionality.of(
                                                                      context)),
                                                      child: GestureDetector(
                                                        onTap: () {
                                                          FocusScope.of(
                                                                  dialogContext)
                                                              .unfocus();
                                                          FocusManager.instance
                                                              .primaryFocus
                                                              ?.unfocus();
                                                        },
                                                        child:
                                                            CrearServicioWidget(
                                                          subcategoriaid:
                                                              widget!
                                                                  .subcategoria
                                                                  ?.id,
                                                          categoria: widget!
                                                              .categoria!,
                                                          subcategoria: widget!
                                                              .subcategoria!,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                );
                                              },
                                              text: 'Agregar Servicios',
                                              icon: Icon(
                                                Icons.add,
                                                size: 15.0,
                                              ),
                                              options: FFButtonOptions(
                                                height: 48.0,
                                                padding: EdgeInsetsDirectional
                                                    .fromSTEB(
                                                        16.0, 0.0, 16.0, 0.0),
                                                iconPadding:
                                                    EdgeInsetsDirectional
                                                        .fromSTEB(
                                                            0.0, 0.0, 0.0, 0.0),
                                                color:
                                                    FlutterFlowTheme.of(context)
                                                        .primary,
                                                textStyle:
                                                    FlutterFlowTheme.of(context)
                                                        .titleSmall
                                                        .override(
                                                          font: GoogleFonts
                                                              .interTight(
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            fontStyle:
                                                                FlutterFlowTheme.of(
                                                                        context)
                                                                    .titleSmall
                                                                    .fontStyle,
                                                          ),
                                                          color: Colors.white,
                                                          letterSpacing: 0.0,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          fontStyle:
                                                              FlutterFlowTheme.of(
                                                                      context)
                                                                  .titleSmall
                                                                  .fontStyle,
                                                        ),
                                                elevation: 0.0,
                                                borderRadius:
                                                    BorderRadius.circular(8.0),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    _buildServiceFilters(
                                      containerfiltroVwResumenServiciosRowList,
                                    ),
                                    Expanded(
                                      child: Container(
                                        decoration: BoxDecoration(),
                                        child: StreamBuilder<
                                            List<VwResumenServiciosRow>>(
                                          stream: _model
                                                  .containerSupabaseStream ??=
                                              SupaFlow.client
                                                  .from("vw_resumen_servicios")
                                                  .stream(primaryKey: ['id'])
                                                  .eqOrNull(
                                                    'subcategoria_id',
                                                    widget!.subcategoria?.id,
                                                  )
                                                  .map((list) => list
                                                      .map((item) =>
                                                          VwResumenServiciosRow(
                                                              item))
                                                      .toList()),
                                          builder: (context, snapshot) {
                                            // Customize what your widget looks like when it's loading.
                                            if (!snapshot.hasData) {
                                              return Center(
                                                child: SizedBox(
                                                  width: 50.0,
                                                  height: 50.0,
                                                  child:
                                                      CircularProgressIndicator(
                                                    valueColor:
                                                        AlwaysStoppedAnimation<
                                                            Color>(
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .primary,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }
                                            List<VwResumenServiciosRow>
                                                containerVwResumenServiciosRowList =
                                                snapshot.data!;

                                            return Container(
                                              decoration: BoxDecoration(),
                                              child: Padding(
                                                padding: EdgeInsetsDirectional
                                                    .fromSTEB(
                                                        0.0, 20.0, 0.0, 16.0),
                                                child: Builder(
                                                  builder: (context) {
                                                    final subcategorias = () {
                                                      if ((_model.textController
                                                                      .text !=
                                                                  null &&
                                                              _model.textController
                                                                      .text !=
                                                                  '') &&
                                                          (_model.dropDownValue !=
                                                                  null &&
                                                              _model.dropDownValue !=
                                                                  '')) {
                                                        return containerfiltroVwResumenServiciosRowList
                                                            .where((e) =>
                                                                _model
                                                                    .dropDownValue ==
                                                                e.estado)
                                                            .toList();
                                                      } else if (_model
                                                                  .dropDownValue !=
                                                              null &&
                                                          _model.dropDownValue !=
                                                              '') {
                                                        return containerfiltroVwResumenServiciosRowList
                                                            .where((e) =>
                                                                _model
                                                                    .dropDownValue ==
                                                                e.estado)
                                                            .toList();
                                                      } else if (_model
                                                                  .textController
                                                                  .text !=
                                                              null &&
                                                          _model.textController
                                                                  .text !=
                                                              '') {
                                                        return containerfiltroVwResumenServiciosRowList;
                                                      } else {
                                                        return containerVwResumenServiciosRowList;
                                                      }
                                                    }()
                                                        .toList();

                                                    return FlutterFlowDataTable<
                                                        VwResumenServiciosRow>(
                                                      controller: _model
                                                          .paginatedDataTableController,
                                                      data: subcategorias,
                                                      minWidth: 1000.0,
                                                      columnsBuilder:
                                                          (onSortChanged) => [
                                                        DataColumn2(
                                                          label:
                                                              DefaultTextStyle
                                                                  .merge(
                                                            softWrap: true,
                                                            child: Text(
                                                              'Nombre',
                                                              style: FlutterFlowTheme
                                                                      .of(context)
                                                                  .bodyMedium
                                                                  .override(
                                                                    font: GoogleFonts
                                                                        .inter(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w500,
                                                                      fontStyle: FlutterFlowTheme.of(
                                                                              context)
                                                                          .bodyMedium
                                                                          .fontStyle,
                                                                    ),
                                                                    color: Color(
                                                                        0xFF4A4A4A),
                                                                    fontSize:
                                                                        16.0,
                                                                    letterSpacing:
                                                                        0.0,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                        DataColumn2(
                                                          label:
                                                              DefaultTextStyle
                                                                  .merge(
                                                            softWrap: true,
                                                            child: Text(
                                                              'Precio base',
                                                              textAlign:
                                                                  TextAlign
                                                                      .center,
                                                              style: FlutterFlowTheme
                                                                      .of(context)
                                                                  .bodyMedium
                                                                  .override(
                                                                    font: GoogleFonts
                                                                        .inter(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w500,
                                                                      fontStyle: FlutterFlowTheme.of(
                                                                              context)
                                                                          .bodyMedium
                                                                          .fontStyle,
                                                                    ),
                                                                    color: Color(
                                                                        0xFF4A4A4A),
                                                                    fontSize:
                                                                        16.0,
                                                                    letterSpacing:
                                                                        0.0,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                        DataColumn2(
                                                          label:
                                                              DefaultTextStyle
                                                                  .merge(
                                                            softWrap: true,
                                                            child: Text(
                                                              'Solicitudes',
                                                              style: FlutterFlowTheme
                                                                      .of(context)
                                                                  .bodyMedium
                                                                  .override(
                                                                    font: GoogleFonts
                                                                        .inter(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w500,
                                                                      fontStyle: FlutterFlowTheme.of(
                                                                              context)
                                                                          .bodyMedium
                                                                          .fontStyle,
                                                                    ),
                                                                    color: Color(
                                                                        0xFF4A4A4A),
                                                                    fontSize:
                                                                        16.0,
                                                                    letterSpacing:
                                                                        0.0,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                        DataColumn2(
                                                          label:
                                                              DefaultTextStyle
                                                                  .merge(
                                                            softWrap: true,
                                                            child: Text(
                                                              'Estado',
                                                              style: FlutterFlowTheme
                                                                      .of(context)
                                                                  .bodyMedium
                                                                  .override(
                                                                    font: GoogleFonts
                                                                        .inter(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w500,
                                                                      fontStyle: FlutterFlowTheme.of(
                                                                              context)
                                                                          .bodyMedium
                                                                          .fontStyle,
                                                                    ),
                                                                    color: Color(
                                                                        0xFF4A4A4A),
                                                                    fontSize:
                                                                        16.0,
                                                                    letterSpacing:
                                                                        0.0,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                        DataColumn2(
                                                          label: Text(
                                                            'Fecha de creación',
                                                            style: FlutterFlowTheme
                                                                    .of(context)
                                                                .bodyMedium
                                                                .override(
                                                                  font: GoogleFonts
                                                                      .inter(),
                                                                  color: const Color(
                                                                      0xFF4A4A4A),
                                                                  fontSize: 16.0,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500,
                                                                ),
                                                          ),
                                                        ),
                                                        DataColumn2(
                                                          label:
                                                              DefaultTextStyle
                                                                  .merge(
                                                            softWrap: true,
                                                            child: Text(
                                                              'Acciones',
                                                              style: FlutterFlowTheme
                                                                      .of(context)
                                                                  .labelLarge
                                                                  .override(
                                                                    font: GoogleFonts
                                                                        .inter(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w500,
                                                                      fontStyle: FlutterFlowTheme.of(
                                                                              context)
                                                                          .labelLarge
                                                                          .fontStyle,
                                                                    ),
                                                                    color: Color(
                                                                        0xFF4A4A4A),
                                                                    letterSpacing:
                                                                        0.0,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .labelLarge
                                                                        .fontStyle,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                      dataRowBuilder:
                                                          (subcategoriasItem,
                                                                  subcategoriasIndex,
                                                                  selected,
                                                                  onSelectChanged) =>
                                                              DataRow(
                                                        color: MaterialStateProperty
                                                            .all(FlutterFlowTheme
                                                                    .of(context)
                                                                .secondaryBackground),
                                                        cells: [
                                                          TextoTablaCompleto(
                                                            subcategoriasItem
                                                                .nombre!,
                                                            style: FlutterFlowTheme
                                                                    .of(context)
                                                                .bodyMedium
                                                                .override(
                                                                  font: GoogleFonts
                                                                      .inter(
                                                                    fontWeight: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontWeight,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                                  fontSize:
                                                                      16.0,
                                                                  letterSpacing:
                                                                      0.0,
                                                                  fontWeight: FlutterFlowTheme.of(
                                                                          context)
                                                                      .bodyMedium
                                                                      .fontWeight,
                                                                  fontStyle: FlutterFlowTheme.of(
                                                                          context)
                                                                      .bodyMedium
                                                                      .fontStyle,
                                                                ),
                                                          ),
                                                          TextoTablaCompleto(
                                                            'Desde \$${valueOrDefault<String>(
                                                              formatNumber(
                                                                subcategoriasItem
                                                                    .precio,
                                                                formatType:
                                                                    FormatType
                                                                        .decimal,
                                                                decimalType:
                                                                    DecimalType
                                                                        .periodDecimal,
                                                              ),
                                                              '0',
                                                            )}',
                                                            style: FlutterFlowTheme
                                                                    .of(context)
                                                                .bodyMedium
                                                                .override(
                                                                  font:
                                                                      GoogleFonts
                                                                          .inter(
                                                                    fontWeight: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontWeight,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                                  fontSize:
                                                                      14.0,
                                                                  letterSpacing:
                                                                      0.0,
                                                                  fontWeight: FlutterFlowTheme.of(
                                                                          context)
                                                                      .bodyMedium
                                                                      .fontWeight,
                                                                  fontStyle: FlutterFlowTheme.of(
                                                                          context)
                                                                      .bodyMedium
                                                                      .fontStyle,
                                                                ),
                                                          ),
                                                          TextoTablaCompleto(
                                                            valueOrDefault<
                                                                String>(
                                                              subcategoriasItem
                                                                  .totalSolicitudes
                                                                  ?.toString(),
                                                              '0',
                                                            ),
                                                            style: FlutterFlowTheme
                                                                    .of(context)
                                                                .bodyMedium
                                                                .override(
                                                                  font:
                                                                      GoogleFonts
                                                                          .inter(
                                                                    fontWeight: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontWeight,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                                  fontSize:
                                                                      16.0,
                                                                  letterSpacing:
                                                                      0.0,
                                                                  fontWeight: FlutterFlowTheme.of(
                                                                          context)
                                                                      .bodyMedium
                                                                      .fontWeight,
                                                                  fontStyle: FlutterFlowTheme.of(
                                                                          context)
                                                                      .bodyMedium
                                                                      .fontStyle,
                                                                ),
                                                          ),
                                                          _buildServiceStatus(
                                                            subcategoriasItem
                                                                .estado,
                                                          ),
                                                          TextoTablaCompleto(
                                                            subcategoriasItem
                                                                        .creadoEn ==
                                                                    null
                                                                ? 'Sin fecha'
                                                                : dateTimeFormat(
                                                                    'd/M/y',
                                                                    subcategoriasItem
                                                                        .creadoEn!,
                                                                  ),
                                                            style: FlutterFlowTheme
                                                                    .of(context)
                                                                .bodyMedium
                                                                .override(
                                                                  font: GoogleFonts
                                                                      .inter(),
                                                                  fontSize:
                                                                      16.0,
                                                                ),
                                                          ),
                                                          Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .max,
                                                            children: [
                                                              Builder(
                                                                builder:
                                                                    (context) =>
                                                                        InkWell(
                                                                  splashColor:
                                                                      Colors
                                                                          .transparent,
                                                                  focusColor: Colors
                                                                      .transparent,
                                                                  hoverColor: Colors
                                                                      .transparent,
                                                                  highlightColor:
                                                                      Colors
                                                                          .transparent,
                                                                  onTap:
                                                                      () async {
                                                                    await showDialog(
                                                                      context:
                                                                          context,
                                                                      builder:
                                                                          (dialogContext) {
                                                                        return Dialog(
                                                                          elevation:
                                                                              0,
                                                                          insetPadding:
                                                                              const EdgeInsets.all(16.0),
                                                                          backgroundColor:
                                                                              Colors.transparent,
                                                                          alignment:
                                                                              AlignmentDirectional(0.0, 0.0).resolve(Directionality.of(context)),
                                                                          child:
                                                                              GestureDetector(
                                                                            onTap:
                                                                                () {
                                                                              FocusScope.of(dialogContext).unfocus();
                                                                              FocusManager.instance.primaryFocus?.unfocus();
                                                                            },
                                                                            child:
                                                                                EditarServicioWidget(
                                                                              servicioId: subcategoriasItem.id!,
                                                                              categria: widget!.categoria!,
                                                                              subcategria: widget!.subcategoria!,
                                                                              onGuardado: _actualizarServiciosTrasEditar,
                                                                            ),
                                                                          ),
                                                                        );
                                                                      },
                                                                    );
                                                                  },
                                                                  child: Container(
                                                                    width: 34.0,
                                                                    height: 34.0,
                                                                    decoration: BoxDecoration(
                                                                      color: FlutterFlowTheme.of(context).warning,
                                                                      borderRadius: BorderRadius.circular(10.0),
                                                                    ),
                                                                    child: Icon(Icons.edit,
                                                                        color: FlutterFlowTheme.of(context).info,
                                                                        size: 18.0),
                                                                  ),
                                                                ),
                                                              ),
                                                              Builder(
                                                                builder:
                                                                    (context) =>
                                                                        InkWell(
                                                                  splashColor:
                                                                      Colors
                                                                          .transparent,
                                                                  focusColor: Colors
                                                                      .transparent,
                                                                  hoverColor: Colors
                                                                      .transparent,
                                                                  highlightColor:
                                                                      Colors
                                                                          .transparent,
                                                                  onTap: () =>
                                                                      _confirmarEliminacionServicio(
                                                                    subcategoriasItem.id,
                                                                  ),
                                                                  child: Container(
                                                                    width: 35.0,
                                                                    height: 35.0,
                                                                    decoration: BoxDecoration(
                                                                      color: const Color(0xFFB81C2C),
                                                                      borderRadius: BorderRadius.circular(10.0),
                                                                    ),
                                                                    child: Icon(Icons.close,
                                                                        color: FlutterFlowTheme.of(context).info,
                                                                        size: 18.0),
                                                                  ),
                                                                ),
                                                              ),
                                                            Tooltip(
                                                              message:
                                                                  'Ver servicio',
                                                              child: InkWell(
                                                                onTap: () =>
                                                                    _mostrarDetalleServicio(
                                                                  subcategoriasItem,
                                                                ),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                  10.0,
                                                                ),
                                                                child:
                                                                    Container(
                                                                  width: 35.0,
                                                                  height: 35.0,
                                                                  decoration:
                                                                      BoxDecoration(
                                                                    color: const Color(
                                                                        0xFF606060),
                                                                    borderRadius:
                                                                        BorderRadius
                                                                            .circular(
                                                                      10.0,
                                                                    ),
                                                                  ),
                                                                  child: Icon(
                                                                    Icons
                                                                        .search_rounded,
                                                                    color: FlutterFlowTheme.of(
                                                                            context)
                                                                        .info,
                                                                    size: 18.0,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                            ].divide(SizedBox(
                                                                width: 10.0)),
                                                          ),
                                                        ]
                                                            .map((c) =>
                                                                DataCell(c))
                                                            .toList(),
                                                      ),
                                                      paginated: true,
                                                      selectable: false,
                                                      hidePaginator: false,
                                                      showFirstLastButtons:
                                                          true,
                                                      headingRowHeight: 56.0,
                                                      dataRowHeight: 90.0,
                                                      columnSpacing: 20.0,
                                                      headingRowColor:
                                                          Color(0xFFFBFAF9),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.0),
                                                      addHorizontalDivider:
                                                          true,
                                                      addTopAndBottomDivider:
                                                          false,
                                                      hideDefaultHorizontalDivider:
                                                          false,
                                                      horizontalDividerColor:
                                                          Color(0x075E594E),
                                                      horizontalDividerThickness:
                                                          0.5,
                                                      addVerticalDivider: false,
                                                    );
                                                  },
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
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
  }
}
