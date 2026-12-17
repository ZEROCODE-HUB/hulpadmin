import '/components/responsive_layout_rows.dart';
import '/app_state.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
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
import 'proveedores_model.dart';
export 'proveedores_model.dart';

class ProveedoresWidget extends StatefulWidget {
  const ProveedoresWidget({super.key});

  static String routeName = 'Proveedores';
  static String routePath = '/proveedores';

  @override
  State<ProveedoresWidget> createState() => _ProveedoresWidgetState();
}

class _ProveedoresWidgetState extends State<ProveedoresWidget> {
  late ProveedoresModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentPage = 0;
  int _rowsPerPage = 10;

  Widget _buildRecentFilterPanel() {
    final textStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(),
          color: const Color(0xFF4A4A4A),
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
        padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8.0),
        child: ResponsiveProviderFilterLayout(
          breakpoint: 900.0,
          label: Text('Filtrar por:', style: textStyle),
          filters: [
            FlutterFlowDropDown<String>(
              controller: _model.dropDownValueController ??=
                  FormFieldController<String>(null),
              options: const ['Ultimos 7 dias', 'Ultimos 30 dias'],
              onChanged: (val) =>
                  safeSetState(() => _model.dropDownValue = val),
              width: 200.0,
              height: 48.0,
              textStyle: FlutterFlowTheme.of(context).bodyMedium.override(
                    font: GoogleFonts.inter(),
                    fontSize: 16.0,
                    letterSpacing: 0.0,
                  ),
              hintText: 'Recientes',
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
              margin:
                  const EdgeInsetsDirectional.fromSTEB(12.0, 0.0, 12.0, 0.0),
              hidesUnderline: true,
              isOverButton: false,
              isSearchable: false,
              isMultiSelect: false,
            ),
          ],
          summary: const SizedBox.shrink(),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => ProveedoresModel());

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
    return Row(
      mainAxisSize: MainAxisSize.max,
      children: [
        InkWell(
          splashColor: Colors.transparent,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          highlightColor: Colors.transparent,
          onTap: () async {
            context.pushNamed(
              DashboardWidget.routeName,
              extra: <String, dynamic>{
                '__transition_info__': TransitionInfo(
                  hasTransition: true,
                  transitionType: PageTransitionType.fade,
                  duration: Duration(milliseconds: 0),
                ),
              },
            );
          },
          child: Text(
            'Inicio',
            style: FlutterFlowTheme.of(context).bodyMedium.override(
                  font: GoogleFonts.inter(
                    fontWeight: FontWeight.w500,
                    fontStyle: FontStyle.italic,
                  ),
                  color: Color(0xFF5E252B),
                  fontSize: 16.0,
                  letterSpacing: 0.0,
                  fontWeight: FontWeight.w500,
                  fontStyle: FontStyle.italic,
                ),
          ),
        ),
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(8.0, 0.0, 4.0, 0.0),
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
          highlightColor: Colors.transparent,
          onTap: () async {
            context.pushNamed(
              ProveedoresWidget.routeName,
              extra: <String, dynamic>{
                '__transition_info__': TransitionInfo(
                  hasTransition: true,
                  transitionType: PageTransitionType.fade,
                  duration: Duration(milliseconds: 0),
                ),
              },
            );
          },
          child: Text(
            'Proveedores',
            style: FlutterFlowTheme.of(context).bodyMedium.override(
                  font: GoogleFonts.inter(
                    fontWeight: FontWeight.w500,
                    fontStyle: FontStyle.italic,
                  ),
                  color: Color(0xFF5E252B),
                  fontSize: 16.0,
                  letterSpacing: 0.0,
                  fontWeight: FontWeight.w500,
                  fontStyle: FontStyle.italic,
                ),
          ),
        ),
      ],
    );
  }

  Widget _buildProviderCategoryGrid(
    List<VwCategoriasProveedoresRow> categories,
  ) {
    final pageCount =
        categories.isEmpty ? 1 : (categories.length / _rowsPerPage).ceil();
    final pageIndex = _currentPage >= pageCount ? pageCount - 1 : _currentPage;
    final pageRows =
        categories.skip(pageIndex * _rowsPerPage).take(_rowsPerPage).toList();

    return Column(
      children: [
        Expanded(
          child: pageRows.isEmpty
              ? Center(
                  child: Text(
                    _model.textController?.text.trim().isNotEmpty == true
                        ? 'No se encontraron categorías.'
                        : 'No hay categorías disponibles.',
                    style: GoogleFonts.inter(
                      color: const Color(0xFF66716B),
                      fontSize: 14,
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 1100 ? 2 : 1;
                    final compact = constraints.maxWidth < 560;

                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 8),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 14,
                        mainAxisExtent: compact ? 184 : 124,
                      ),
                      itemCount: pageRows.length,
                      itemBuilder: (context, index) =>
                          _buildProviderCategoryCard(pageRows[index]),
                    );
                  },
                ),
        ),
        _buildProviderPagination(categories.length, pageIndex),
      ],
    );
  }

  Widget _buildProviderCardsLoadingSkeleton() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1100 ? 2 : 1;
        final compact = constraints.maxWidth < 560;
        final cardHeight = compact ? 184.0 : 124.0;
        final rowCount = (10 / columns).ceil();
        final gridHeight = rowCount * cardHeight + (rowCount - 1) * 14.0;

        return Column(
          children: [
            SizedBox(
              height: gridHeight,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 14,
                  mainAxisExtent: cardHeight,
                ),
                itemCount: 10,
                itemBuilder: (context, index) =>
                    _ProviderCategoryCardSkeleton(compact: compact),
              ),
            ),
            const SizedBox(height: 8),
            const _ProviderPaginationSkeleton(),
          ],
        );
      },
    );
  }

  Widget _buildProviderCategoryCard(VwCategoriasProveedoresRow category) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openProviderCategory(category),
            child: Container(
              padding: EdgeInsets.all(compact ? 12 : 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD9DEDA)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: compact
                  ? _buildCompactProviderCategoryCard(category)
                  : _buildWideProviderCategoryCard(category),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProviderCategoryImage(
    VwCategoriasProveedoresRow category, {
    required double size,
  }) {
    final imageUrl = category.imagenUrl?.trim();
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: const Color(0xFFF4F6F4),
          child: imageUrl != null && imageUrl.isNotEmpty
              ? Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.category_outlined,
                    color: Color(0xFF66716B),
                    size: 30,
                  ),
                )
              : const Icon(
                  Icons.category_outlined,
                  color: Color(0xFF66716B),
                  size: 30,
                ),
        ),
      ),
    );
  }

  Widget _buildWideProviderCategoryCard(
    VwCategoriasProveedoresRow category,
  ) {
    return Row(
      children: [
        _buildProviderCategoryImage(category, size: 96),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        valueOrDefault<String>(
                          category.categoriaNombre,
                          'Sin nombre',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: const Color(0xFF10231A),
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildActiveCategoryBadge(),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _buildProviderMetric(
                        'Proveedores activos',
                        category.proveedoresActivos ?? 0,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 42,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      color: const Color(0xFFD5D8D5),
                    ),
                    Expanded(
                      child: _buildProviderMetric(
                        'Proveedores verificados',
                        category.proveedoresTotales ?? 0,
                      ),
                    ),
                    const SizedBox(width: 12),
                    _buildSeeProvidersAction(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactProviderCategoryCard(
    VwCategoriasProveedoresRow category,
  ) {
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              _buildProviderCategoryImage(category, size: 76),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  valueOrDefault<String>(
                      category.categoriaNombre, 'Sin nombre'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF10231A),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildActiveCategoryBadge(),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 60,
          child: Row(
            children: [
              Expanded(
                child: _buildProviderMetric(
                  'Proveedores activos',
                  category.proveedoresActivos ?? 0,
                ),
              ),
              Container(
                width: 1,
                height: 42,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: const Color(0xFFD5D8D5),
              ),
              Expanded(
                child: _buildProviderMetric(
                  'Proveedores verificados',
                  category.proveedoresTotales ?? 0,
                ),
              ),
              const SizedBox(width: 8),
              _buildSeeProvidersAction(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActiveCategoryBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFD9F3DC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Activa',
        style: GoogleFonts.inter(
          color: const Color(0xFF17652E),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildProviderMetric(String label, int count) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: const Color(0xFF454B47),
            fontSize: 12,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          count.toString(),
          style: GoogleFonts.inter(
            color: const Color(0xFF17652E),
            fontSize: 22,
            height: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildSeeProvidersAction() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Ver proveedores',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            color: const Color(0xFF064F37),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 4),
        const Icon(
          Icons.arrow_forward,
          color: Color(0xFF064F37),
          size: 18,
        ),
      ],
    );
  }

  Widget _buildProviderPagination(int totalRows, int pageIndex) {
    final pageCount = totalRows == 0 ? 1 : (totalRows / _rowsPerPage).ceil();
    final firstRow = totalRows == 0 ? 0 : pageIndex * _rowsPerPage + 1;
    final lastRow =
        (pageIndex * _rowsPerPage + _rowsPerPage).clamp(0, totalRows);
    final compact = MediaQuery.sizeOf(context).width < 700;
    const muted = Color(0xFF9AA09D);

    return SizedBox(
      height: 48,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  compact ? 'Filas:' : 'Filas por página:',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF666C68),
                  ),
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
                          .map((size) => DropdownMenuItem<int>(
                                value: size,
                                child: Text(size.toString()),
                              ))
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
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF666C68),
                  ),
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
          ),
        ),
      ),
    );
  }

  void _openProviderCategory(VwCategoriasProveedoresRow category) {
    context.pushNamed(
      Proveedores2Widget.routeName,
      queryParameters: {
        'categoriaid': serializeParam(category.categoriaId, ParamType.String),
        'categorianombre':
            serializeParam(category.categoriaNombre, ParamType.String),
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

  @override
  Widget build(BuildContext context) {
    final menuAbierto = context.watch<FFAppState>().MenuAbierto;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final contentWidth = viewportWidth -
        (MenuWidget.esMovil(context) ? 0.0 : (menuAbierto ? 280.0 : 112.0));
    final pagePadding = AdminPageSpacing.contentHorizontal(context);
    final searchSidePadding = AdminPageSpacing.headerHorizontal(context);
    final searchFieldWidth = (contentWidth - searchSidePadding * 2 - 68.0)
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
                            if (MenuWidget.breadcrumbEnBarraSuperior(
                                context)) ...[
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                    start: 24.0),
                                child: _buildBreadcrumb(context),
                              ),
                            ],
                            const Spacer(),
                            Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                  searchSidePadding, 0.0, 12.0, 0.0),
                              child: Container(
                                width: searchFieldWidth,
                                child: TextFormField(
                                  controller: _model.textController,
                                  focusNode: _model.textFieldFocusNode,
                                  onChanged: (_) => EasyDebounce.debounce(
                                    '_model.textController',
                                    Duration(milliseconds: 2000),
                                    () async {
                                      safeSetState(() {
                                        _model.requestCompleter = null;
                                        _currentPage = 0;
                                      });
                                      await _model.waitForRequestCompleted();
                                    },
                                  ),
                                  autofocus: false,
                                  obscureText: false,
                                  decoration: decorarInputHulp(
                                      context,
                                      InputDecoration(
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
                                        hintText: 'Buscar categoría',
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
                                              color:
                                                  FlutterFlowTheme.of(context)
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
                                          borderRadius:
                                              BorderRadius.circular(8.0),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderSide: BorderSide(
                                            color: Color(0x00000000),
                                            width: 0.5,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8.0),
                                        ),
                                        errorBorder: OutlineInputBorder(
                                          borderSide: BorderSide(
                                            color: FlutterFlowTheme.of(context)
                                                .error,
                                            width: 0.5,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8.0),
                                        ),
                                        focusedErrorBorder: OutlineInputBorder(
                                          borderSide: BorderSide(
                                            color: FlutterFlowTheme.of(context)
                                                .error,
                                            width: 0.5,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8.0),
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
                                  16.0, 12.0, searchSidePadding, 12.0),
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
                        child: FutureBuilder<
                            List<List<VwCategoriasProveedoresRow>>>(
                          future: (_model.requestCompleter ??= Completer<
                                  List<List<VwCategoriasProveedoresRow>>>()
                                ..complete(Future.wait([
                                  VwCategoriasProveedoresTable().queryRows(
                                    queryFn: (q) => q
                                        .ilike(
                                          'categoria_nombre',
                                          '%${_model.textController.text}%',
                                        )
                                        .order('categoria_nombre'),
                                  ),
                                  VwCategoriasProveedoresTable().queryRows(
                                    queryFn: (q) => q.order('categoria_nombre'),
                                  ),
                                ])))
                              .future,
                          builder: (context, snapshot) {
                            // Customize what your widget looks like when it's loading.
                            if (!snapshot.hasData) {
                              return AdminPageLoadingSkeleton(
                                filterCount: 1,
                                actionCount: 0,
                                resultsPlaceholder:
                                    _buildProviderCardsLoadingSkeleton(),
                              );
                            }
                            final containerfiltroVwCategoriasProveedoresRowList =
                                snapshot.data![0];
                            final containerVwCategoriasProveedoresRowList =
                                snapshot.data![1];

                            return Container(
                              decoration: BoxDecoration(),
                              child: Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    pagePadding, 16.0, pagePadding, 0.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.max,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.max,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        if (!MenuWidget
                                            .breadcrumbEnBarraSuperior(context))
                                          _buildBreadcrumb(context),
                                      ],
                                    ),
                                    Padding(
                                      padding: EdgeInsetsDirectional.fromSTEB(
                                          0.0, 16.0, 0.0, 0.0),
                                      child: ResponsiveSpaceBetween(
                                        breakpoint: 720.0,
                                        leading: Text(
                                          'Proveedores',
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
                                                color:
                                                    FlutterFlowTheme.of(context)
                                                        .primary,
                                                fontSize: 28.0,
                                                letterSpacing: 0.0,
                                                fontWeight: FontWeight.bold,
                                                fontStyle:
                                                    FlutterFlowTheme.of(context)
                                                        .bodyMedium
                                                        .fontStyle,
                                              ),
                                        ),
                                      ),
                                    ),
                                    _buildRecentFilterPanel(),
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsetsDirectional.fromSTEB(
                                            0.0, 20.0, 0.0, 16.0),
                                        child: Builder(
                                          builder: (context) {
                                            final categories = _model
                                                        .textController?.text
                                                        .trim()
                                                        .isNotEmpty ==
                                                    true
                                                ? containerfiltroVwCategoriasProveedoresRowList
                                                : containerVwCategoriasProveedoresRowList;
                                            return _buildProviderCategoryGrid(
                                              categories.toList(),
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

class _ProviderCategoryCardSkeleton extends StatelessWidget {
  const _ProviderCategoryCardSkeleton({required this.compact});

  final bool compact;

  Widget _image(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFFE8ECE9),
          borderRadius: BorderRadius.circular(10),
        ),
      );

  Widget _statusBadge() => Container(
        width: 60,
        height: 24,
        decoration: BoxDecoration(
          color: const Color(0xFFE9F4EC),
          borderRadius: BorderRadius.circular(20),
        ),
      );

  Widget _metric() => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AdminSkeletonBlock(width: 104, height: 12),
          const SizedBox(height: 4),
          AdminSkeletonBlock(
            width: 24,
            height: 20,
            borderRadius: BorderRadius.circular(5),
          ),
        ],
      );

  Widget _seeProviders() => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminSkeletonBlock(width: 88, height: 13),
          SizedBox(width: 5),
          AdminSkeletonBlock(width: 16, height: 16),
        ],
      );

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(compact ? 12 : 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD9DEDA)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 5,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: compact
            ? Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        _image(76),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: AdminSkeletonBlock(width: 150, height: 19),
                        ),
                        const SizedBox(width: 8),
                        _statusBadge(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 60,
                    child: Row(
                      children: [
                        Expanded(child: _metric()),
                        Container(
                          width: 1,
                          height: 42,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          color: const Color(0xFFD5D8D5),
                        ),
                        Expanded(child: _metric()),
                        const SizedBox(width: 8),
                        _seeProviders(),
                      ],
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  _image(96),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: AdminSkeletonBlock(
                                    width: 150,
                                    height: 20,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _statusBadge(),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(child: _metric()),
                              Container(
                                width: 1,
                                height: 42,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                color: const Color(0xFFD5D8D5),
                              ),
                              Expanded(child: _metric()),
                              const SizedBox(width: 12),
                              _seeProviders(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      );
}

class _ProviderPaginationSkeleton extends StatelessWidget {
  const _ProviderPaginationSkeleton();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const AdminSkeletonBlock(width: 96, height: 13),
            const SizedBox(width: 8),
            Container(
              width: 64,
              height: 36,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFD9DEDA)),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: const AdminSkeletonBlock(width: 24, height: 14),
            ),
            const SizedBox(width: 18),
            const AdminSkeletonBlock(width: 70, height: 13),
            const SizedBox(width: 12),
            const Icon(Icons.first_page, color: Color(0xFFD3D8D5)),
            const Icon(Icons.chevron_left, color: Color(0xFFD3D8D5)),
            const Icon(Icons.chevron_right, color: Color(0xFFD3D8D5)),
            const Icon(Icons.last_page, color: Color(0xFFD3D8D5)),
          ],
        ),
      );
}
