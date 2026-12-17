import '/backend/supabase/supabase.dart';
import '/components/crear_subcategoria_widget.dart';
import '/components/editar_subcategoria_widget.dart';
import '/components/detalle_subcategoria_widget.dart';
import '/components/notificacion2_widget.dart';
import '/components/notificacioneliminar_widget.dart';
import '/components/responsive_layout_rows.dart';
import '/app_state.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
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
import 'package:provider/provider.dart';
import 'subcategoria_model.dart';
export 'subcategoria_model.dart';

class SubcategoriaWidget extends StatefulWidget {
  const SubcategoriaWidget({
    super.key,
    required this.categoria,
  });

  final VwResumenCategoriasRow? categoria;

  static String routeName = 'Subcategoria';
  static String routePath = '/subcategoria';

  @override
  State<SubcategoriaWidget> createState() => _SubcategoriaWidgetState();
}

class _SubcategoriaWidgetState extends State<SubcategoriaWidget> {
  late SubcategoriaModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentPage = 0;
  int _rowsPerPage = 10;

  void _actualizarListado() {
    safeSetState(() {
      _model.requestCompleter = null;
      _model.containerSupabaseStream = null;
      _currentPage = 0;
    });
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => SubcategoriaModel());

    _model.textController ??= TextEditingController();
    _model.textFieldFocusNode ??= FocusNode();
    _model.textFieldFocusNode!.addListener(
      () async {
        safeSetState(() {
          _model.requestCompleter = null;
          _currentPage = 0;
        });
        await _model.waitForRequestCompleted();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  Widget _buildSubcategoryFilters(
    List<VwResumenSubcategoriasRow> rows,
  ) {
    final total = _filterSubcategories(rows, rows).length;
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
                  onChanged: (value) => safeSetState(() {
                    _model.dropDownValue = value;
                    _currentPage = 0;
                  }),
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
                            _currentPage = 0;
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
                  const TextSpan(text: 'Total registradas: '),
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

  Widget _buildBreadcrumb(BuildContext context) {
    return Row(
  mainAxisSize: MainAxisSize.max,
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
          ProveedoresWidget.routeName,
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
          widget.categoria?.nombre,
          'subcategoria',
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
                                          () {
                                            _model.requestCompleter = null;
                                            _currentPage = 0;
                                          });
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
                                    hintText: 'Buscar subcategoría',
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
                        child: FutureBuilder<List<VwResumenSubcategoriasRow>>(
                          future: (_model.requestCompleter ??=
                                  Completer<List<VwResumenSubcategoriasRow>>()
                                    ..complete(
                                        VwResumenSubcategoriasTable().queryRows(
                                      queryFn: (q) => q
                                          .eqOrNull(
                                            'categoria_id',
                                            widget.categoria?.id,
                                          )
                                          .ilike(
                                            'nombre',
                                            '%${_model.textController.text}%',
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
                            List<VwResumenSubcategoriasRow>
                                containerfiltroVwResumenSubcategoriasRowList =
                                snapshot.data!;

                            return Container(
                              decoration: BoxDecoration(),
                              child: Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    contentPadding, 16.0, contentPadding, 0.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.max,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.max,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        if (!MenuWidget.breadcrumbEnBarraSuperior(context)) _buildBreadcrumb(context),
                                      ],
                                    ),
                                    Padding(
                                      padding: EdgeInsetsDirectional.fromSTEB(
                                          0.0, 16.0, 0.0, 0.0),
                                      child: ResponsiveHeadingActionRow(
                                        mainAxisSize: MainAxisSize.max,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Subcategorías de ${widget.categoria?.nombre}',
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
                                                            CrearSubcategoriaWidget(
                                                          categoriaid: widget
                                                              .categoria!,
                                                          onGuardado:
                                                              _actualizarListado,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                );
                                              },
                                              text: 'Agregar Subcategoría',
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
                                    _buildSubcategoryFilters(containerfiltroVwResumenSubcategoriasRowList),
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsetsDirectional.fromSTEB(
                                            0.0, 20.0, 0.0, 16.0),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.only(),
                                          ),
                                          child: StreamBuilder<
                                              List<VwResumenSubcategoriasRow>>(
                                            stream: _model
                                                    .containerSupabaseStream ??=
                                                SupaFlow.client
                                                    .from(
                                                        "vw_resumen_subcategorias")
                                                    .stream(primaryKey: ['id'])
                                                    .eqOrNull(
                                                      'categoria_id',
                                                      widget.categoria?.id,
                                                    )
                                                    .map((list) => list
                                                        .map((item) =>
                                                            VwResumenSubcategoriasRow(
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
                                              List<VwResumenSubcategoriasRow>
                                                  containerVwResumenSubcategoriasRowList =
                                                  snapshot.data!;

                                              return Container(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.only(),
                                                ),
                                                child: Builder(
                                                  builder: (context) {
                                                    final subcategorias =
                                                        _filterSubcategories(
                                                      containerVwResumenSubcategoriasRowList,
                                                      containerfiltroVwResumenSubcategoriasRowList,
                                                    );
                                                    return _buildSubcategoryCards(
                                                      subcategorias,
                                                    );
                                                  },
                                                ),
                                              );
                                            },
                                          ),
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

  List<VwResumenSubcategoriasRow> _filterSubcategories(
    List<VwResumenSubcategoriasRow> streamRows,
    List<VwResumenSubcategoriasRow> searchedRows,
  ) {
    final isSearching = _model.textController?.text.isNotEmpty ?? false;
    final status = _model.dropDownValue;
    final rows = isSearching ? searchedRows : streamRows;

    if (status == null || status.isEmpty) return rows;
    return rows.where((row) => row.estado == status).toList();
  }

  Widget _buildSubcategoryCards(List<VwResumenSubcategoriasRow> rows) {
    final pageCount = rows.isEmpty ? 1 : (rows.length / _rowsPerPage).ceil();
    final pageIndex = _currentPage >= pageCount ? pageCount - 1 : _currentPage;
    final pageRows = rows
        .skip(pageIndex * _rowsPerPage)
        .take(_rowsPerPage)
        .toList();

    return Column(
      children: [
        Expanded(
          child: pageRows.isEmpty
              ? Center(
                  child: Text(
                    'No se encontraron subcategorías.',
                    style: FlutterFlowTheme.of(context).bodyMedium.override(
                          font: GoogleFonts.inter(),
                          color: FlutterFlowTheme.of(context).secondaryText,
                        ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 960 ? 2 : 1;
                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 8),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 164,
                      ),
                      itemCount: pageRows.length,
                      itemBuilder: (context, index) =>
                          _buildSubcategoryCard(pageRows[index]),
                    );
                  },
                ),
        ),
        _buildSubcategoryPagination(rows.length, pageIndex),
      ],
    );
  }

  Widget _buildSubcategoryCard(VwResumenSubcategoriasRow row) {
    final status = row.estado?.trim() ?? 'Sin estado';
    final isActive = status.toLowerCase() == 'activo';
    final imageUrl = row.imagenUrl?.trim();
    final createdLabel = row.creadoEn == null
        ? 'Sin fecha'
        : dateTimeFormat('d/M/y', row.creadoEn!);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth;
        final imageSide = cardWidth >= 600
            ? 140.0
            : cardWidth >= 420
                ? 112.0
                : 80.0;
        final actionSize = cardWidth < 420 ? 30.0 : 36.0;
        final activeColor = isActive
            ? const Color(0xFFD9F3DC)
            : const Color(0xFFF1E9E7);
        final activeTextColor = isActive
            ? const Color(0xFF17652E)
            : const Color(0xFF795548);

        return Material(
          color: FlutterFlowTheme.of(context).secondaryBackground,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openSubcategoryServices(row),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE3E5E3)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: imageSide,
                        height: imageSide,
                        child: imageUrl == null || imageUrl.isEmpty
                            ? _buildSubcategoryImageFallback()
                            : Image.network(
                                imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildSubcategoryImageFallback(),
                              ),
                      ),
                    ),
                    SizedBox(width: cardWidth < 420 ? 10 : 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  valueOrDefault<String>(
                                    row.nombre,
                                    'Sin nombre',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FlutterFlowTheme.of(context)
                                      .titleMedium
                                      .override(
                                        font: GoogleFonts.inter(),
                                        color: const Color(0xFF075E43),
                                        fontSize: cardWidth < 420 ? 16 : 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: activeColor,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  status.isEmpty
                                      ? status
                                      : '${status[0].toUpperCase()}${status.substring(1)}',
                                  style: GoogleFonts.inter(
                                    color: activeTextColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            valueOrDefault<String>(row.descripcion, 'Sin descripción.'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: const Color(0xFF303633),
                              fontSize: 13,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildSubcategoryMetric(
                                    Icons.build_outlined,
                                    'Servicios',
                                    row.totalServicios ?? 0,
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 36,
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 12),
                                  color: const Color(0xFFD5D8D5),
                                ),
                                Expanded(
                                  child: _buildSubcategoryMetric(
                                    Icons.assignment_outlined,
                                    'Solicitudes',
                                    row.totalSolicitudes ?? 0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            height: 36,
                            padding: const EdgeInsets.only(top: 4),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: Color(0xFFE8E9E7)),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Creado: $createdLabel',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: const Color(0xFF303633),
                                      fontSize: cardWidth < 420 ? 11 : 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _buildSubcategoryAction(
                                  icon: Icons.edit,
                                  color: const Color(0xFFFFC949),
                                  tooltip: 'Editar subcategoría',
                                  size: actionSize,
                                  onPressed: () => _editSubcategory(row),
                                ),
                                const SizedBox(width: 6),
                                _buildSubcategoryAction(
                                  icon: Icons.delete_outline,
                                  color: const Color(0xFFBD1E2D),
                                  tooltip: 'Eliminar subcategoría',
                                  size: actionSize,
                                  onPressed: () => _deleteSubcategory(row),
                                ),
                                const SizedBox(width: 6),
                                _buildSubcategoryAction(
                                  icon: Icons.search_rounded,
                                  color: const Color(0xFF606060),
                                  tooltip: 'Ver detalles',
                                  size: actionSize,
                                  onPressed: () => _showSubcategoryDetails(row),
                                ),
                              ],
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
      },
    );
  }

  Widget _buildSubcategoryImageFallback() => Container(
        color: const Color(0xFFF5F7F5),
        child: const Center(
          child: Icon(
            Icons.home_repair_service_outlined,
            size: 34,
            color: Color(0xFF7A8981),
          ),
        ),
      );

  Widget _buildSubcategoryMetric(IconData icon, String label, int value) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: const Color(0xFF075E43)),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: const Color(0xFF303633),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 1),
        Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Text(
            value.toString(),
            style: GoogleFonts.inter(
              color: const Color(0xFF073E2D),
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubcategoryAction({
    required IconData icon,
    required Color color,
    required String tooltip,
    required double size,
    required VoidCallback onPressed,
  }) => Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: size,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: Colors.white, size: 17),
          ),
        ),
      );

  Widget _buildSubcategoryPagination(int totalRows, int pageIndex) {
    final pageCount = totalRows == 0 ? 1 : (totalRows / _rowsPerPage).ceil();
    final firstRow = totalRows == 0 ? 0 : pageIndex * _rowsPerPage + 1;
    final lastRow =
        (pageIndex * _rowsPerPage + _rowsPerPage).clamp(0, totalRows);
    final compact = MediaQuery.sizeOf(context).width < 700;
    const muted = Color(0xFF9AA09D);

    return SizedBox(
      height: 48,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            compact ? 'Filas:' : 'Filas por página:',
            style:
                GoogleFonts.inter(fontSize: 13, color: const Color(0xFF666C68)),
          ),
          const SizedBox(width: 8),
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFD9DEDA)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _rowsPerPage,
                items: const [5, 10, 20, 50]
                    .map(
                      (size) => DropdownMenuItem<int>(
                        value: size,
                        child: Text(size.toString()),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  safeSetState(() {
                    _rowsPerPage = value;
                    _currentPage = 0;
                  });
                },
              ),
            ),
          ),
          const SizedBox(width: 16),
          Text(
            '$firstRow–$lastRow de $totalRows',
            style:
                GoogleFonts.inter(fontSize: 13, color: const Color(0xFF666C68)),
          ),
          const SizedBox(width: 8),
          if (!compact)
            IconButton(
              tooltip: 'Primera página',
              onPressed: pageIndex > 0
                  ? () => safeSetState(() => _currentPage = 0)
                  : null,
              icon: const Icon(Icons.first_page),
              color: const Color(0xFF626966),
              disabledColor: muted,
            ),
          IconButton(
            tooltip: 'Página anterior',
            constraints: compact
                ? const BoxConstraints.tightFor(width: 36, height: 40)
                : null,
            onPressed: pageIndex > 0
                ? () => safeSetState(() => _currentPage = pageIndex - 1)
                : null,
            icon: const Icon(Icons.chevron_left),
            color: const Color(0xFF626966),
            disabledColor: muted,
          ),
          IconButton(
            tooltip: 'Página siguiente',
            constraints: compact
                ? const BoxConstraints.tightFor(width: 36, height: 40)
                : null,
            onPressed: pageIndex + 1 < pageCount
                ? () => safeSetState(() => _currentPage = pageIndex + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
            color: const Color(0xFF626966),
            disabledColor: muted,
          ),
          if (!compact)
            IconButton(
              tooltip: 'Última página',
              onPressed: pageIndex + 1 < pageCount
                  ? () => safeSetState(() => _currentPage = pageCount - 1)
                  : null,
              icon: const Icon(Icons.last_page),
              color: const Color(0xFF626966),
              disabledColor: muted,
            ),
        ],
      ),
    );
  }

  Future<void> _editSubcategory(VwResumenSubcategoriasRow row) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.transparent,
        child: EditarSubcategoriaWidget(
          subcategoriaid: row,
          ver: false,
          onGuardado: _actualizarListado,
          categoriaId: widget.categoria!,
        ),
      ),
    );
  }

  void _openSubcategoryServices(VwResumenSubcategoriasRow row) {
    context.pushNamed(
      ServiciosWidget.routeName,
      queryParameters: {
        'subcategoria': serializeParam(row, ParamType.SupabaseRow),
        'categoria': serializeParam(widget.categoria, ParamType.SupabaseRow),
      }.withoutNulls,
      extra: <String, dynamic>{
        '__transition_info__': TransitionInfo(
          hasTransition: true,
          transitionType: PageTransitionType.fade,
          duration: const Duration(milliseconds: 0),
        ),
      },
    );
  }

  Future<void> _showSubcategoryDetails(VwResumenSubcategoriasRow row) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.transparent,
        child: DetalleSubcategoriaWidget(
          subcategoria: row,
          categoria: widget.categoria,
        ),
      ),
    );
  }

  Future<void> _deleteSubcategory(VwResumenSubcategoriasRow row) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.transparent,
        child: NotificacioneliminarWidget(
          titulo: 'Eliminar subcategoria',
          texto: '¿Seguro de borrar esta subcategoria?',
          succes: false,
          action: () async {
            await SubcategoriasTable().delete(
              matchingRows: (rows) => rows.eqOrNull('id', row.id),
            );
            if (!mounted) return;
            _actualizarListado();
            await showDialog(
              context: context,
              builder: (dialogContext) => Dialog(
                elevation: 0,
                insetPadding: const EdgeInsets.all(16),
                backgroundColor: Colors.transparent,
                child: Notificacion2Widget(
                  titulo: 'Subcategoria',
                  texto: 'Subcategoria eliminada exitosamente',
                  boton: 'Aceptar',
                  succes: true,
                  action: () async => context.pushNamed(
                    SubcategoriaWidget.routeName,
                    queryParameters: {
                      'categoria': serializeParam(
                        widget.categoria,
                        ParamType.SupabaseRow,
                      ),
                    }.withoutNulls,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
