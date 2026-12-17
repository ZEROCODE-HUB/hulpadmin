import '/backend/supabase/supabase.dart';
import '/components/crear_categoria_widget.dart';
import '/components/editar_categoria_widget.dart';
import '/components/notificacion2_widget.dart';
import '/components/notificacioneliminar_widget.dart';
import '/components/responsive_layout_rows.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import '/web/menu/menu_widget.dart';
import '/web/shared/admin_loading_skeleton.dart';
import '/web/shared/admin_page_spacing.dart';
import '/index.dart';
import 'dart:async';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/material.dart';
import '/components/hulp_input_decoration.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'categorias_model.dart';
export 'categorias_model.dart';

class CategoriasWidget extends StatefulWidget {
  const CategoriasWidget({super.key});

  static String routeName = 'Categorias';
  static String routePath = '/categorias';

  @override
  State<CategoriasWidget> createState() => _CategoriasWidgetState();
}

class _CategoriasWidgetState extends State<CategoriasWidget> {
  late CategoriasModel _model;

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

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String? _trimOrNull(String? s) {
    if (s == null) return null;
    final t = s.trim();
    return t.isEmpty ? null : t;
  }

  static String _normEstado(String? s) {
    var t = _trimOrNull(s) ?? '';
    t = t.toLowerCase();
    for (final p in const [
      ['á', 'a'],
      ['é', 'e'],
      ['í', 'i'],
      ['ó', 'o'],
      ['ú', 'u'],
      ['ü', 'u'],
      ['ñ', 'n'],
    ]) {
      t = t.replaceAll(p[0], p[1]);
    }
    return t;
  }

  /// Opciones de estado: todas las vistas en datos actuales, una etiqueta por valor normalizado.
  List<String> _estadoOpcionesDesde(List<VwResumenCategoriasRow> todas) {
    final porClave = <String, String>{};
    for (final r in todas) {
      final raw = r.estado;
      if (raw == null || raw.trim().isEmpty) continue;
      final label = raw.trim();
      porClave.putIfAbsent(_normEstado(label), () => label);
    }
    final out = porClave.values.toList();
    out.sort((a, b) => _normEstado(a).compareTo(_normEstado(b)));
    return out;
  }

  /// Fechas distintas (día calendario), orden reciente primero; etiqueta como en la columna de la tabla.
  List<String> _fechaOpcionesDesde(List<VwResumenCategoriasRow> todas) {
    final porDia = <DateTime, DateTime>{};
    for (final r in todas) {
      if (r.creadoEn == null) continue;
      final dia = _dateOnly(r.creadoEn!);
      porDia.putIfAbsent(dia, () => r.creadoEn!);
    }
    final ordenados = porDia.keys.toList()..sort((a, b) => b.compareTo(a));
    return ordenados
        .map((dia) => dateTimeFormat('yMMMd', porDia[dia]!))
        .toList();
  }

  List<VwResumenCategoriasRow> _filtrarTabla(
    List<VwResumenCategoriasRow> porBusqueda,
  ) {
    var list = porBusqueda;
    final est = _trimOrNull(_model.dropDownValue1);
    if (est != null) {
      final clave = _normEstado(est);
      list =
          list.where((e) => _normEstado(e.estado) == clave).toList();
    }
    final fechaSel = _trimOrNull(_model.dropDownValue2);
    if (fechaSel != null) {
      list = list.where((e) {
        if (e.creadoEn == null) return false;
        return dateTimeFormat('yMMMd', e.creadoEn!) == fechaSel;
      }).toList();
    }
    return list;
  }

  Widget _buildCategoryFilters(
    List<VwResumenCategoriasRow> rows, {
    required int total,
  }) {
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
                  controller: _model.dropDownValueController1 ??=
                      FormFieldController<String>(null),
                  options: _estadoOpcionesDesde(rows),
                  onChanged: (value) => safeSetState(() {
                    _model.dropDownValue1 = value;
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
                clearAction: _model.dropDownValue1 == null ||
                        _model.dropDownValue1 == ''
                    ? null
                    : _buildClearFilter(() => safeSetState(() {
                          _model.dropDownValueController1?.reset();
                          _model.dropDownValue1 = null;
                          _currentPage = 0;
                        })),
              ),
              ResponsiveFilterField(
                selector: FlutterFlowDropDown<String>(
                  controller: _model.dropDownValueController2 ??=
                      FormFieldController<String>(null),
                  options: _fechaOpcionesDesde(rows),
                  onChanged: (value) => safeSetState(() {
                    _model.dropDownValue2 = value;
                    _currentPage = 0;
                  }),
                  width: 200.0,
                  height: 48.0,
                  textStyle: textStyle,
                  hintText: 'Fecha',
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
                clearAction: _model.dropDownValue2 == null ||
                        _model.dropDownValue2 == ''
                    ? null
                    : _buildClearFilter(() => safeSetState(() {
                          _model.dropDownValueController2?.reset();
                          _model.dropDownValue2 = null;
                          _currentPage = 0;
                        })),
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

  Widget _buildClearFilter(VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4.0),
      child: InkWell(
        onTap: onPressed,
        child: const Icon(Icons.close, color: Color(0xFFE20E0E), size: 24.0),
      ),
    );
  }

  Widget _buildCategoryGrid(List<VwResumenCategoriasRow> rows) {
    final pageCount = rows.isEmpty ? 1 : (rows.length / _rowsPerPage).ceil();
    final pageIndex = _currentPage >= pageCount ? pageCount - 1 : _currentPage;
    final firstIndex = pageIndex * _rowsPerPage;
    final pageRows = rows.skip(firstIndex).take(_rowsPerPage).toList();

    return Column(
      children: [
        Expanded(
          child: pageRows.isEmpty
              ? Center(
                  child: Text(
                    'No se encontraron categorías.',
                    style: FlutterFlowTheme.of(context).bodyMedium.override(
                          font: GoogleFonts.inter(),
                          color: FlutterFlowTheme.of(context).secondaryText,
                        ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 1320
                        ? 4
                        : constraints.maxWidth >= 980
                            ? 3
                            : constraints.maxWidth >= 620
                                ? 2
                                : 1;

                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 176,
                      ),
                      itemCount: pageRows.length,
                      itemBuilder: (context, index) =>
                          _buildCategoryCard(pageRows[index]),
                    );
                  },
                ),
        ),
        _buildCategoryPagination(rows.length, pageIndex),
      ],
    );
  }

  Widget _buildCategoryCard(VwResumenCategoriasRow category) {
    final status = _trimOrNull(category.estado) ?? 'Sin estado';
    final isActive = _normEstado(status) == 'activo';
    final statusColor =
        isActive ? const Color(0xFFD9F3DC) : const Color(0xFFF1E9E7);
    final statusTextColor =
        isActive ? const Color(0xFF17652E) : const Color(0xFF795548);
    final createdLabel = category.creadoEn == null
        ? '—'
        : dateTimeFormat('yMMMd', category.creadoEn!);
    final imageUrl = valueOrDefault<String>(
      category.imagenUrl,
      'https://storage.googleapis.com/flutterflow-io-6f20.appspot.com/projects/hulp-web-92cm9v/assets/g9fip9i3wzih/plomeria.png',
    );

    return Material(
      color: FlutterFlowTheme.of(context).secondaryBackground,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openCategory(category),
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F7F6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Image.network(
                        imageUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(
                          Icons.category_outlined,
                          color: Color(0xFF66716B),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        valueOrDefault<String>(category.nombre, 'Sin nombre'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FlutterFlowTheme.of(context).titleMedium.override(
                              font: GoogleFonts.inter(),
                              color: const Color(0xFF075E43),
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status.isEmpty
                            ? status
                            : '${status[0].toUpperCase()}${status.substring(1)}',
                        style: GoogleFonts.inter(
                          color: statusTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildCategoryMetric(
                          'Subcategorías',
                          category.totalSubcategorias ?? 0,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 38,
                        margin: const EdgeInsets.symmetric(horizontal: 14),
                        color: const Color(0xFFD5D8D5),
                      ),
                      Expanded(
                        child: _buildCategoryMetric(
                          'Solicitudes',
                          category.totalSolicitudes ?? 0,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.only(top: 8),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFE8E9E7))),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 17,
                        color: Color(0xFF777D79),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          createdLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: const Color(0xFF303633),
                            fontSize: 14,
                          ),
                        ),
                      ),
                      _buildCategoryAction(
                        icon: Icons.edit,
                        color: const Color(0xFFFFC949),
                        tooltip: 'Editar categoría',
                        onPressed: () => _editCategory(category),
                      ),
                      const SizedBox(width: 8),
                      _buildCategoryAction(
                        icon: Icons.delete_outline,
                        color: const Color(0xFFBD1E2D),
                        tooltip: 'Eliminar categoría',
                        onPressed: () => _deleteCategory(category),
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

  Widget _buildCategoryMetric(String label, int value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            color: const Color(0xFF4D5350),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value.toString(),
          style: GoogleFonts.inter(
            color: const Color(0xFF073E2D),
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryAction({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: Colors.white, size: 19),
        ),
      ),
    );
  }

  Widget _buildCategoryPagination(int totalRows, int pageIndex) {
    final pageCount = totalRows == 0 ? 1 : (totalRows / _rowsPerPage).ceil();
    final firstRow = totalRows == 0 ? 0 : pageIndex * _rowsPerPage + 1;
    final lastRow =
        (pageIndex * _rowsPerPage + _rowsPerPage).clamp(0, totalRows);
    final muted = const Color(0xFF9AA09D);
    final compact = MediaQuery.sizeOf(context).width < 700;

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
          const SizedBox(width: 18),
          Text(
            '$firstRow–$lastRow de $totalRows',
            style:
                GoogleFonts.inter(fontSize: 13, color: const Color(0xFF666C68)),
          ),
          const SizedBox(width: 12),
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

  void _openCategory(VwResumenCategoriasRow category) {
    context.pushNamed(
      SubcategoriaWidget.routeName,
      queryParameters: {
        'categoria': serializeParam(category, ParamType.SupabaseRow),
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

  Future<void> _editCategory(VwResumenCategoriasRow category) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.transparent,
        child: EditarCategoriaWidget(
          categoriarow: category,
          onGuardado: _actualizarListado,
        ),
      ),
    );
  }

  Future<void> _deleteCategory(VwResumenCategoriasRow category) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.transparent,
        child: NotificacioneliminarWidget(
          titulo: 'Eliminar categoria',
          texto: '¿Seguro de borrar esta categoria?',
          succes: false,
          action: () async {
            await CategoriasTable().delete(
              matchingRows: (rows) => rows.eqOrNull('id', category.id),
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
                  titulo: 'Categoria',
                  texto: 'Categoria eliminada exitosamente',
                  boton: 'Aceptar',
                  succes: true,
                  action: () => context.pushNamed(
                    CategoriasWidget.routeName,
                    extra: <String, dynamic>{
                      '__transition_info__': TransitionInfo(
                        hasTransition: true,
                        transitionType: PageTransitionType.fade,
                        duration: const Duration(milliseconds: 0),
                      ),
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => CategoriasModel());

    _model.textController ??= TextEditingController();
    _model.textFieldFocusNode ??= FocusNode();

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  Widget _buildLoadingHeaderBar(BuildContext context) => AdminPageHeaderBar(
        routeTitle: 'Categorías',
        searchHint: 'Buscar categoría',
        controller: _model.textController,
        focusNode: _model.textFieldFocusNode,
        onChanged: (_) => EasyDebounce.debounce(
          '_model.textController',
          const Duration(milliseconds: 2000),
          () async {
            safeSetState(() {
              _model.requestCompleter = null;
              _currentPage = 0;
            });
            await _model.waitForRequestCompleted();
          },
        ),
      );

  Widget _buildBreadcrumb(BuildContext context) {
    return Row(
  mainAxisSize: MainAxisSize.max,
  children: [
    InkWell(
      splashColor:
          Colors.transparent,
      focusColor:
          Colors.transparent,
      hoverColor:
          Colors.transparent,
      highlightColor:
          Colors.transparent,
      onTap: () async {
        context.pushNamed(
          DashboardWidget
              .routeName,
          extra: <String,
              dynamic>{
            '__transition_info__':
                TransitionInfo(
              hasTransition: true,
              transitionType:
                  PageTransitionType
                      .fade,
              duration: Duration(
                  milliseconds:
                      0),
            ),
          },
        );
      },
      child: Text(
        'Inicio',
        style: FlutterFlowTheme
                .of(context)
            .bodyMedium
            .override(
              font: GoogleFonts
                  .inter(
                fontWeight:
                    FontWeight
                        .w500,
                fontStyle:
                    FontStyle
                        .italic,
              ),
              color: Color(
                  0xFF5E252B),
              fontSize: 16.0,
              letterSpacing: 0.0,
              fontWeight:
                  FontWeight.w500,
              fontStyle: FontStyle
                  .italic,
            ),
      ),
    ),
    Padding(
      padding:
          EdgeInsetsDirectional
              .fromSTEB(8.0, 0.0,
                  4.0, 0.0),
      child: Icon(
        Icons.chevron_right,
        color: Color(0xFF5E252B),
        size: 24.0,
      ),
    ),
    InkWell(
      splashColor:
          Colors.transparent,
      focusColor:
          Colors.transparent,
      hoverColor:
          Colors.transparent,
      highlightColor:
          Colors.transparent,
      onTap: () async {
        context.pushNamed(
            CategoriasWidget
                .routeName);
      },
      child: Text(
        'Categorías',
        style: FlutterFlowTheme
                .of(context)
            .bodyMedium
            .override(
              font: GoogleFonts
                  .inter(
                fontWeight:
                    FontWeight
                        .w500,
                fontStyle:
                    FontStyle
                        .italic,
              ),
              color: Color(
                  0xFF5E252B),
              fontSize: 16.0,
              letterSpacing: 0.0,
              fontWeight:
                  FontWeight.w500,
              fontStyle: FontStyle
                  .italic,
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
    final searchWidth =
        (contentWidth - searchPadding * 2 - 68.0)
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
                  child: StreamBuilder<List<VwResumenCategoriasRow>>(
                    stream: _model.containerSupabaseStream ??= SupaFlow.client
                        .from("vw_resumen_categorias")
                        .stream(primaryKey: ['id']).map((list) => list
                            .map((item) => VwResumenCategoriasRow(item))
                            .toList()),
                    builder: (context, snapshot) {
                      // Customize what your widget looks like when it's loading.
                      if (!snapshot.hasData) {
                        return AdminPageLoadingSkeleton(
                          topBar: _buildLoadingHeaderBar(context),
                          filterCount: 2,
                          filterSummaryPlaceholder:
                              const _CategoryTotalLoadingSkeleton(),
                          resultsPlaceholder:
                              const _CategoryCardsLoadingSkeleton(),
                        );
                      }
                      List<VwResumenCategoriasRow>
                          containerVwResumenCategoriasRowList = snapshot.data!;

                      return Container(
                        decoration: BoxDecoration(),
                        child: FutureBuilder<List<VwResumenCategoriasRow>>(
                          future: (_model.requestCompleter ??= Completer<
                                  List<VwResumenCategoriasRow>>()
                                ..complete(VwResumenCategoriasTable().queryRows(
                                  queryFn: (q) => q.ilike(
                                    'nombre',
                                    '%${_model.textController.text}%',
                                  ),
                                )))
                              .future,
                          builder: (context, snapshot) {
                            // Customize what your widget looks like when it's loading.
                            if (!snapshot.hasData) {
                              return AdminPageLoadingSkeleton(
                                topBar: _buildLoadingHeaderBar(context),
                                filterCount: 2,
                                filterSummaryPlaceholder:
                                    const _CategoryTotalLoadingSkeleton(),
                                resultsPlaceholder:
                                    const _CategoryCardsLoadingSkeleton(),
                              );
                            }
                            List<VwResumenCategoriasRow>
                                containerfillVwResumenCategoriasRowList =
                                snapshot.data!;
                            final categoriasFiltradas = _filtrarTabla(
                              containerfillVwResumenCategoriasRowList,
                            );

                            return Container(
                              decoration: BoxDecoration(),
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
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        if (MenuWidget.breadcrumbEnBarraSuperior(context)) ...[
                                          Padding(
                                            padding: const EdgeInsetsDirectional.only(start: 24.0),
                                            child: _buildBreadcrumb(context),
                                          ),
                                        ],
                                        const Spacer(),
                                        Padding(
                                          padding:
                                              EdgeInsetsDirectional.fromSTEB(
                                                  searchPadding, 0.0, 12.0, 0.0),
                                          child: Container(
                                            width: searchWidth,
                                            child: TextFormField(
                                              controller: _model.textController,
                                              focusNode:
                                                  _model.textFieldFocusNode,
                                              onChanged: (_) =>
                                                  EasyDebounce.debounce(
                                                '_model.textController',
                                                Duration(milliseconds: 2000),
                                                () async {
                                                  safeSetState(() => _model
                                                      .requestCompleter = null);
                                                  await _model
                                                      .waitForRequestCompleted();
                                                },
                                              ),
                                              autofocus: false,
                                              obscureText: false,
                                              decoration: decorarInputHulp(context, InputDecoration(
                                                isDense: true,
                                                labelStyle:
                                                    FlutterFlowTheme.of(context)
                                                        .labelMedium
                                                        .override(
                                                          font:
                                                              GoogleFonts.inter(
                                                            fontWeight:
                                                                FlutterFlowTheme.of(
                                                                        context)
                                                                    .labelMedium
                                                                    .fontWeight,
                                                            fontStyle:
                                                                FlutterFlowTheme.of(
                                                                        context)
                                                                    .labelMedium
                                                                    .fontStyle,
                                                          ),
                                                          fontSize: 14.0,
                                                          letterSpacing: 0.0,
                                                          fontWeight:
                                                              FlutterFlowTheme.of(
                                                                      context)
                                                                  .labelMedium
                                                                  .fontWeight,
                                                          fontStyle:
                                                              FlutterFlowTheme.of(
                                                                      context)
                                                                  .labelMedium
                                                                  .fontStyle,
                                                        ),
                                                hintText: 'Buscar categoría',
                                                hintStyle: FlutterFlowTheme.of(
                                                        context)
                                                    .labelMedium
                                                    .override(
                                                      font: GoogleFonts.inter(
                                                        fontWeight:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .labelMedium
                                                                .fontWeight,
                                                        fontStyle:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .labelMedium
                                                                .fontStyle,
                                                      ),
                                                      color:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .secondary,
                                                      fontSize: 16.0,
                                                      letterSpacing: 0.0,
                                                      fontWeight:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .labelMedium
                                                              .fontWeight,
                                                      fontStyle:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .labelMedium
                                                              .fontStyle,
                                                    ),
                                                enabledBorder:
                                                    OutlineInputBorder(
                                                  borderSide: BorderSide(
                                                    color: Color(0xFF8A8A8A),
                                                    width: 0.5,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          8.0),
                                                ),
                                                focusedBorder:
                                                    OutlineInputBorder(
                                                  borderSide: BorderSide(
                                                    color: Color(0x00000000),
                                                    width: 0.5,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          8.0),
                                                ),
                                                errorBorder: OutlineInputBorder(
                                                  borderSide: BorderSide(
                                                    color: FlutterFlowTheme.of(
                                                            context)
                                                        .error,
                                                    width: 0.5,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          8.0),
                                                ),
                                                focusedErrorBorder:
                                                    OutlineInputBorder(
                                                  borderSide: BorderSide(
                                                    color: FlutterFlowTheme.of(
                                                            context)
                                                        .error,
                                                    width: 0.5,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          8.0),
                                                ),
                                                filled: true,
                                                fillColor:
                                                    FlutterFlowTheme.of(context)
                                                        .secondaryBackground,
                                              )),
                                              style:
                                                  FlutterFlowTheme.of(context)
                                                      .bodyMedium
                                                      .override(
                                                        font: GoogleFonts.inter(
                                                          fontWeight:
                                                              FlutterFlowTheme.of(
                                                                      context)
                                                                  .bodyMedium
                                                                  .fontWeight,
                                                          fontStyle:
                                                              FlutterFlowTheme.of(
                                                                      context)
                                                                  .bodyMedium
                                                                  .fontStyle,
                                                        ),
                                                        letterSpacing: 0.0,
                                                        fontWeight:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .bodyMedium
                                                                .fontWeight,
                                                        fontStyle:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .bodyMedium
                                                                .fontStyle,
                                                      ),
                                              cursorColor:
                                                  FlutterFlowTheme.of(context)
                                                      .primaryText,
                                              validator: _model
                                                  .textControllerValidator
                                                  .asValidator(context),
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding:
                                              EdgeInsetsDirectional.fromSTEB(
                                                  16.0, 12.0, searchPadding, 12.0),
                                          child: Icon(
                                            Icons.notifications_none,
                                            color: FlutterFlowTheme.of(context)
                                                .accent3,
                                            size: 24.0,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Flexible(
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
                                            padding:
                                                EdgeInsetsDirectional.fromSTEB(
                                                    0.0, 16.0, 0.0, 0.0),
                                            child: ResponsiveHeadingActionRow(
                                              mainAxisSize: MainAxisSize.max,
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  'Categorías',
                                                  style: FlutterFlowTheme.of(
                                                          context)
                                                      .bodyMedium
                                                      .override(
                                                        font: GoogleFonts.inter(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontStyle:
                                                              FlutterFlowTheme.of(
                                                                      context)
                                                                  .bodyMedium
                                                                  .fontStyle,
                                                        ),
                                                        color:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .primary,
                                                        fontSize: 28.0,
                                                        letterSpacing: 0.0,
                                                        fontWeight:
                                                            FontWeight.bold,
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
                                                        builder:
                                                            (dialogContext) {
                                                          return Dialog(
                                                            elevation: 0,
                                                            insetPadding:
                                                                const EdgeInsets.all(16.0),
                                                            backgroundColor:
                                                                Colors
                                                                    .transparent,
                                                            alignment: AlignmentDirectional(
                                                                    0.0, 0.0)
                                                                .resolve(
                                                                    Directionality.of(
                                                                        context)),
                                                            child:
                                                                GestureDetector(
                                                              onTap: () {
                                                                FocusScope.of(
                                                                        dialogContext)
                                                                    .unfocus();
                                                                FocusManager
                                                                    .instance
                                                                    .primaryFocus
                                                                    ?.unfocus();
                                                              },
                                                              child:
                                                                  CrearCategoriaWidget(),
                                                            ),
                                                          );
                                                        },
                                                      );
                                                    },
                                                    text: 'Agregar categoría',
                                                    icon: Icon(
                                                      Icons.add,
                                                      size: 15.0,
                                                    ),
                                                    options: FFButtonOptions(
                                                      width: 200.0,
                                                      height: 48.0,
                                                      padding:
                                                          EdgeInsetsDirectional
                                                              .fromSTEB(
                                                                  16.0,
                                                                  0.0,
                                                                  16.0,
                                                                  0.0),
                                                      iconPadding:
                                                          EdgeInsetsDirectional
                                                              .fromSTEB(
                                                                  0.0,
                                                                  0.0,
                                                                  0.0,
                                                                  0.0),
                                                      color:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .primary,
                                                      textStyle:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .titleSmall
                                                              .override(
                                                                font: GoogleFonts
                                                                    .interTight(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500,
                                                                  fontStyle: FlutterFlowTheme.of(
                                                                          context)
                                                                      .titleSmall
                                                                      .fontStyle,
                                                                ),
                                                                color: Colors
                                                                    .white,
                                                                letterSpacing:
                                                                    0.0,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                fontStyle: FlutterFlowTheme.of(
                                                                        context)
                                                                    .titleSmall
                                                                    .fontStyle,
                                                              ),
                                                      elevation: 0.0,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.0),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          _buildCategoryFilters(
                                            containerVwResumenCategoriasRowList,
                                            total: categoriasFiltradas.length,
                                          ),
                                          Expanded(
                                            child: Padding(
                                              padding: EdgeInsetsDirectional
                                                  .fromSTEB(0.0, 8.0, 0.0, 0.0),
                                              child: Container(
                                                decoration: BoxDecoration(),
                                                child: Container(
                                                  decoration: BoxDecoration(),
                                                  child: Padding(
                                                    padding:
                                                        EdgeInsetsDirectional
                                                            .fromSTEB(0.0, 20.0,
                                                                0.0, 16.0),
                                                    child: Builder(
                                                      builder: (context) {
                                                        return _buildCategoryGrid(
                                                          categoriasFiltradas,
                                                        );
                                                      },
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      );
                    },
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

class _CategoryTotalLoadingSkeleton extends StatelessWidget {
  const _CategoryTotalLoadingSkeleton();

  @override
  Widget build(BuildContext context) => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminSkeletonBlock(width: 116, height: 14),
          SizedBox(width: 8),
          AdminSkeletonBlock(width: 30, height: 20),
        ],
      );
}

class _CategoryCardsLoadingSkeleton extends StatelessWidget {
  const _CategoryCardsLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final panelHeight =
        (MediaQuery.sizeOf(context).height - 330).clamp(360.0, 650.0).toDouble();

    return SizedBox(
      height: panelHeight,
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 1320
                    ? 4
                    : constraints.maxWidth >= 980
                        ? 3
                        : constraints.maxWidth >= 620
                            ? 2
                            : 1;

                return GridView.builder(
                  padding: EdgeInsets.zero,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 176,
                  ),
                  itemCount: 10,
                  itemBuilder: (context, index) =>
                      const _CategoryCardLoadingSkeleton(),
                );
              },
            ),
          ),
          const SizedBox(height: 48, child: _CategoryPaginationLoadingSkeleton()),
        ],
      ),
    );
  }
}

class _CategoryCardLoadingSkeleton extends StatelessWidget {
  const _CategoryCardLoadingSkeleton();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE3E5E3)),
        ),
        child: Column(
          children: [
            const Row(
              children: [
                AdminSkeletonBlock(width: 42, height: 42),
                SizedBox(width: 10),
                Expanded(
                  child: AdminSkeletonBlock(width: 118, height: 17),
                ),
                SizedBox(width: 8),
                AdminSkeletonBlock(
                  width: 62,
                  height: 24,
                  color: Color(0xFFE9F4EC),
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AdminSkeletonBlock(width: 92, height: 13),
                        SizedBox(height: 5),
                        AdminSkeletonBlock(width: 28, height: 18),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 38,
                    child: VerticalDivider(
                      width: 1,
                      color: Color(0xFFD5D8D5),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: 14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AdminSkeletonBlock(width: 78, height: 13),
                          SizedBox(height: 5),
                          AdminSkeletonBlock(width: 28, height: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFE8E9E7))),
              ),
              child: const Row(
                children: [
                  AdminSkeletonBlock(width: 17, height: 17),
                  SizedBox(width: 8),
                  Expanded(child: AdminSkeletonBlock(width: 96, height: 15)),
                  AdminSkeletonBlock(
                    width: 36,
                    height: 36,
                    color: Color(0xFFFFE6A6),
                    borderRadius: BorderRadius.all(Radius.circular(9)),
                  ),
                  SizedBox(width: 8),
                  AdminSkeletonBlock(
                    width: 36,
                    height: 36,
                    color: Color(0xFFF3D5D8),
                    borderRadius: BorderRadius.all(Radius.circular(9)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _CategoryPaginationLoadingSkeleton extends StatelessWidget {
  const _CategoryPaginationLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 700;

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        AdminSkeletonBlock(width: compact ? 40 : 96, height: 14),
        const SizedBox(width: 8),
        const AdminSkeletonBlock(
          width: 70,
          height: 36,
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        const SizedBox(width: 18),
        const AdminSkeletonBlock(width: 82, height: 14),
        const SizedBox(width: 12),
        if (!compact) ...[
          const AdminSkeletonBlock(width: 24, height: 24),
          const SizedBox(width: 12),
        ],
        const AdminSkeletonBlock(width: 24, height: 24),
        const SizedBox(width: 12),
        const AdminSkeletonBlock(width: 24, height: 24),
        if (!compact) ...[
          const SizedBox(width: 12),
          const AdminSkeletonBlock(width: 24, height: 24),
        ],
      ],
    );
  }
}
