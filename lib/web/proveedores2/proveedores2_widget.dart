import '/backend/supabase/profesionales_query.dart';
import '/backend/supabase/supabase.dart';
import '/components/editar_proveedor_widget.dart';
import '/components/historial_servicios_widget.dart';
import '/components/notificacion2_widget.dart';
import '/components/responsive_layout_rows.dart';
import '/app_state.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/flutter_flow_data_table.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/form_field_controller.dart';
import '/web/menu/menu_widget.dart';
import '/web/shared/admin_loading_skeleton.dart';
import '/web/shared/admin_page_spacing.dart';
import '/custom_code/actions/index.dart' as actions;
import '/index.dart';
import 'dart:async';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:data_table_2/data_table_2.dart' show ColumnSize;
import 'package:flutter/material.dart';
import '/components/hulp_input_decoration.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'proveedores2_model.dart';
export 'proveedores2_model.dart';

class Proveedores2Widget extends StatefulWidget {
  const Proveedores2Widget({
    super.key,
    required this.categoriaid,
    required this.categorianombre,
  });

  final String? categoriaid;
  final String? categorianombre;

  static String routeName = 'Proveedores2';
  static String routePath = '/proveedores2';

  @override
  State<Proveedores2Widget> createState() => _Proveedores2WidgetState();
}

class _Proveedores2WidgetState extends State<Proveedores2Widget> {
  static const _todasCiudades = '__todas_ciudades__';
  static const _sinCiudad = '__sin_ciudad__';
  static const _todosEstados = '__todos_estados__';
  static const _todasResenas = '__todas_resenas__';
  static const _sinResenas = '__sin_resenas__';

  late Proveedores2Model _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  Future<List<VwProfesionalesCompletoRow>> _consultarProveedoresCategoria() {
    return _model.listaCompletaRequest ??= consultarProfesionales(
      verificado: 'verificado',
      categoriaId: widget.categoriaid,
    );
  }

  List<String> _ciudadesDisponibles(
    List<VwProfesionalesCompletoRow> proveedores,
  ) {
    final ciudades = <String>{};
    final tieneProveedorSinCiudad = proveedores.any(
      (proveedor) => proveedor.ciudad?.trim().isNotEmpty != true,
    );
    for (final proveedor in proveedores) {
      final ciudad = proveedor.ciudad?.trim();
      if (ciudad != null && ciudad.isNotEmpty) ciudades.add(ciudad);
    }
    final resultado = ciudades.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (tieneProveedorSinCiudad) resultado.insert(0, _sinCiudad);
    return resultado;
  }

  List<VwProfesionalesCompletoRow> _aplicarFiltrosProveedor(
    List<VwProfesionalesCompletoRow> proveedores,
  ) {
    final ciudad = _model.ciudadFiltroValue ?? _todasCiudades;
    final estado = _model.estadoFiltroValue ?? _todosEstados;
    final resenas = _model.resenasFiltroValue ?? _todasResenas;
    return proveedores.where((proveedor) {
      final ciudadProveedor = proveedor.ciudad?.trim();
      final coincideCiudad = ciudad == _todasCiudades ||
          (ciudad == _sinCiudad
              ? ciudadProveedor == null || ciudadProveedor.isEmpty
              : ciudadProveedor?.toLowerCase() == ciudad.toLowerCase());
      final estadoProveedor = proveedor.estado?.trim().toLowerCase() == 'activo'
          ? 'activo'
          : 'inactivo';
      final coincideEstado = estado == _todosEstados || estadoProveedor == estado;
      final promedioResenas = proveedor.promedioResenas;
      final totalResenas = proveedor.totalResenas ?? 0;
      final umbralResenas = double.tryParse(resenas);
      final coincideResenas = resenas == _todasResenas ||
          (resenas == _sinResenas
              ? totalResenas == 0
              : umbralResenas != null &&
                  totalResenas > 0 &&
                  promedioResenas != null &&
                  promedioResenas >= umbralResenas);
      return coincideCiudad && coincideEstado && coincideResenas;
    }).toList();
  }

  Widget _buildProveedoresFilterDropdown({
    required FormFieldController<String>? controller,
    required List<String> options,
    List<String>? optionLabels,
    required ValueChanged<String?> onChanged,
    required String hintText,
    bool isSearchable = false,
    String? searchHintText,
  }) {
    return FlutterFlowDropDown<String>(
      controller: controller,
      options: options,
      optionLabels: optionLabels,
      onChanged: onChanged,
      width: 200.0,
      height: 48.0,
      textStyle: FlutterFlowTheme.of(context).bodyMedium.override(
            font: GoogleFonts.inter(),
            fontSize: 16.0,
            letterSpacing: 0.0,
          ),
      hintText: hintText,
      searchHintText: searchHintText,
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
      margin: const EdgeInsetsDirectional.fromSTEB(12.0, 0.0, 12.0, 0.0),
      hidesUnderline: true,
      isOverButton: false,
      isSearchable: isSearchable,
      isMultiSelect: false,
    );
  }

  void _resetearPaginacionProveedores() {
    final paginador =
        _model.paginatedDataTableController.paginatorController;
    if (paginador.isAttached) paginador.goToFirstPage();
  }

  List<DataColumn> _buildProviderColumns() {
    final estilo = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(fontWeight: FontWeight.w600),
          fontSize: 16.0,
          letterSpacing: 0.0,
          fontWeight: FontWeight.w600,
        );

    return [
      DataColumn2(
        label: Text('Foto', style: estilo),
        fixedWidth: 80.0,
      ),
      DataColumn2(
        label: Text('Nombre', style: estilo),
        size: ColumnSize.L,
      ),
      DataColumn2(
        label: Text('Ciudad', style: estilo),
      ),
      DataColumn2(
        label: Text('Estado', style: estilo),
      ),
      DataColumn2(
        label: Text('Solicitudes completadas', style: estilo),
        size: ColumnSize.L,
      ),
      DataColumn2(
        label: Text('Reseñas', style: estilo),
      ),
      DataColumn2(
        label: Text('Acciones', style: estilo),
        fixedWidth: 150.0,
      ),
    ];
  }

  DataRow _buildProviderRow(VwProfesionalesCompletoRow item, int index) {
    final bodyStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(),
          color: const Color(0xFF4A4A4A),
          fontSize: 16.0,
          letterSpacing: 0.0,
        );
    final estado = item.estado?.trim() ?? '';
    final activo = estado.toLowerCase() == 'activo';
    final ciudad = item.ciudad?.trim();
    final totalResenas = item.totalResenas ?? 0;

    return DataRow(
      key: ValueKey(item.profesionalId ?? index),
      color: WidgetStateProperty.all(
        FlutterFlowTheme.of(context).secondaryBackground,
      ),
      cells: [
        DataCell(_fotoProveedor(item.fotoPerfilUrl)),
        DataCell(
          InkWell(
            onTap: () async {
              context.pushNamed(
                DetalleProveedorWidget.routeName,
                queryParameters: {
                  'proveedorId': serializeParam(
                    item.profesionalId,
                    ParamType.String,
                  ),
                  'categoriaid': serializeParam(
                    widget.categoriaid,
                    ParamType.String,
                  ),
                  'categorianombre': serializeParam(
                    widget.categorianombre,
                    ParamType.String,
                  ),
                }.withoutNulls,
                extra: <String, dynamic>{
                  '__transition_info__': TransitionInfo(
                    hasTransition: true,
                    transitionType: PageTransitionType.fade,
                    duration: const Duration(milliseconds: 0),
                  ),
                },
              );
            },
            child: Text(
              valueOrDefault<String>(item.nombreCompleto, '-'),
              style: bodyStyle.copyWith(
                color: const Color(0xFF0D70E7),
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
        DataCell(
          Text(
            ciudad?.isNotEmpty == true ? ciudad! : 'Sin ciudad',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: bodyStyle,
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 5.0),
            decoration: BoxDecoration(
              color: activo
                  ? const Color(0xFFD9F3DC)
                  : const Color(0xFFF1E9E7),
              borderRadius: BorderRadius.circular(20.0),
            ),
            child: Text(
              estado.isEmpty
                  ? 'Sin estado'
                  : '${estado[0].toUpperCase()}${estado.substring(1)}',
              style: GoogleFonts.inter(
                color: activo
                    ? const Color(0xFF17652E)
                    : const Color(0xFF795548),
                fontSize: 12.0,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        DataCell(
          InkWell(
            onTap: () => _mostrarHistorialProveedor(item),
            child: Text(
              valueOrDefault<String>(item.serviciosRealizados?.toString(), '0'),
              style: bodyStyle.copyWith(decoration: TextDecoration.underline),
            ),
          ),
        ),
        DataCell(
          totalResenas == 0
              ? Text(
                  'Sin reseñas',
                  style: bodyStyle.copyWith(
                    color: FlutterFlowTheme.of(context).secondaryText,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      valueOrDefault<String>(
                        formatNumber(
                          item.promedioResenas,
                          formatType: FormatType.decimal,
                          decimalType: DecimalType.automatic,
                        ),
                        '0',
                      ),
                      style: bodyStyle,
                    ),
                    const SizedBox(width: 4.0),
                    Icon(
                      Icons.star,
                      color: FlutterFlowTheme.of(context).warning,
                      size: 24.0,
                    ),
                  ],
                ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildProviderActionButton(
                color: FlutterFlowTheme.of(context).warning,
                icon: Icons.edit,
                onTap: () => _editarProveedor(item),
              ),
              const SizedBox(width: 10.0),
              _buildProviderActionButton(
                color: const Color(0xFFB81C2C),
                icon: Icons.close,
                onTap: () => _confirmarEliminarProveedor(item),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _avatarProveedorFallback() => Container(
        width: 52.0,
        height: 52.0,
        decoration: BoxDecoration(
          color: const Color(0xFFE8F2EC),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFD7E5DC)),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.person_outline_rounded,
          color: FlutterFlowTheme.of(context).primary,
          size: 28.0,
        ),
      );

  Widget _fotoProveedor(String? fotoPerfilUrl) {
    final url = fotoPerfilUrl?.trim();
    if (url == null || url.isEmpty) return _avatarProveedorFallback();

    return Container(
      width: 52.0,
      height: 52.0,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFD7E5DC)),
      ),
      child: ClipOval(
        child: Image.network(
          url,
          width: 52.0,
          height: 52.0,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) =>
              loadingProgress == null ? child : _avatarProveedorFallback(),
          errorBuilder: (context, error, stackTrace) =>
              _avatarProveedorFallback(),
        ),
      ),
    );
  }

  Widget _buildProviderActionButton({
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.0),
      child: Container(
        width: 35.0,
        height: 35.0,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10.0),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          color: FlutterFlowTheme.of(context).info,
          size: 18.0,
        ),
      ),
    );
  }

  Future<void> _mostrarHistorialProveedor(
    VwProfesionalesCompletoRow item,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16.0),
        backgroundColor: Colors.transparent,
        alignment: AlignmentDirectional(0.0, 0.0)
            .resolve(Directionality.of(context)),
        child: GestureDetector(
          onTap: () {
            FocusScope.of(dialogContext).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: HistorialServiciosWidget(
            userId: item.profesionalId!,
            proveedor: item,
            isProveedor: true,
          ),
        ),
      ),
    );
  }

  Future<void> _editarProveedor(VwProfesionalesCompletoRow item) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16.0),
        backgroundColor: Colors.transparent,
        alignment: AlignmentDirectional(0.0, 0.0)
            .resolve(Directionality.of(context)),
        child: GestureDetector(
          onTap: () {
            FocusScope.of(dialogContext).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: EditarProveedorWidget(
            idproveedor: item,
            onGuardado: _actualizarProveedorEditado,
          ),
        ),
      ),
    );
  }

  Future<void> _confirmarEliminarProveedor(
    VwProfesionalesCompletoRow item,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.all(16.0),
        backgroundColor: Colors.transparent,
        alignment: AlignmentDirectional(0.0, 0.0)
            .resolve(Directionality.of(context)),
        child: GestureDetector(
          onTap: () {
            FocusScope.of(dialogContext).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Notificacion2Widget(
            titulo: 'Proveedores',
            texto: '¿Seguro quieres eliminar este proveedor?',
            boton: 'Eliminar',
            succes: false,
            action: () async {
              await actions.deleteUserByEmail(item.correoElectronico!);
              if (!mounted) return;
              await showDialog<void>(
                context: context,
                builder: (successContext) => Dialog(
                  elevation: 0,
                  insetPadding: const EdgeInsets.all(16.0),
                  backgroundColor: Colors.transparent,
                  alignment: AlignmentDirectional(0.0, 0.0)
                      .resolve(Directionality.of(context)),
                  child: GestureDetector(
                    onTap: () {
                      FocusScope.of(successContext).unfocus();
                      FocusManager.instance.primaryFocus?.unfocus();
                    },
                    child: Notificacion2Widget(
                      titulo: 'Proveedor',
                      texto: 'Proveedor eliminado correctamente',
                      boton: 'Aceptar',
                      succes: true,
                      action: () async {
                        if (Navigator.of(context).canPop()) context.pop();
                        context.pushNamed(
                          Proveedores2Widget.routeName,
                          queryParameters: {
                            'categoriaid': serializeParam(
                              widget.categoriaid,
                              ParamType.String,
                            ),
                            'categorianombre': serializeParam(
                              widget.categorianombre,
                              ParamType.String,
                            ),
                          }.withoutNulls,
                          extra: <String, dynamic>{
                            '__transition_info__': TransitionInfo(
                              hasTransition: true,
                              transitionType: PageTransitionType.fade,
                              duration: const Duration(milliseconds: 0),
                            ),
                          },
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPaginatedProvidersTable(
    List<VwProfesionalesCompletoRow> searchResults,
  ) {
    return FutureBuilder<List<VwProfesionalesCompletoRow>>(
      future: _consultarProveedoresCategoria(),
      builder: (context, snapshot) {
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

        final resultados = _model.textFieldbuscarTextController!.text.isNotEmpty
            ? searchResults
            : snapshot.data!;
        final rows = _aplicarFiltrosProveedor(
          resultados.unique((provider) => provider.profesionalId!).toList(),
        );

        return LayoutBuilder(
          builder: (context, constraints) =>
              FlutterFlowDataTable<VwProfesionalesCompletoRow>(
            controller: _model.paginatedDataTableController,
            data: rows,
            columnsBuilder: (_) => _buildProviderColumns(),
            dataRowBuilder: (item, index, selected, onSelectChanged) =>
                _buildProviderRow(item, index),
            emptyBuilder: () => Center(
              child: Text(
                'No hay proveedores que coincidan con los filtros.',
                style: FlutterFlowTheme.of(context).bodyMedium,
              ),
            ),
            paginated: true,
            selectable: false,
            hidePaginator: false,
            showFirstLastButtons: true,
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            minWidth: 1200.0,
            headingRowHeight: 60.0,
            dataRowHeight: 90.0,
            columnSpacing: 16.0,
            headingRowColor: const Color(0xFFFBFAF9),
            borderRadius: BorderRadius.circular(16.0),
            addHorizontalDivider: true,
            hideDefaultHorizontalDivider: true,
            horizontalDividerColor: const Color(0xFFD9D4D2),
            horizontalDividerThickness: 0.8,
          ),
        );
      },
    );
  }

  void _actualizarProveedorEditado() {
    if (!mounted) return;
    setState(_model.invalidarConsultas);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Proveedor editado correctamente')),
    );
  }

  Widget _buildRecentFilterPanel(
    List<VwProfesionalesCompletoRow> searchResults,
  ) {
    final textStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(),
          color: const Color(0xFF4A4A4A),
          fontSize: 16.0,
          letterSpacing: 0.0,
        );

    return FutureBuilder<List<VwProfesionalesCompletoRow>>(
      future: _consultarProveedoresCategoria(),
      builder: (context, snapshot) {
        final proveedoresBase =
            _model.textFieldbuscarTextController!.text.isNotEmpty
                ? searchResults
                : snapshot.data ?? <VwProfesionalesCompletoRow>[];
        final totalRegistrados = _aplicarFiltrosProveedor(
          proveedoresBase
              .unique((provider) => provider.profesionalId!)
              .toList(),
        ).length;
        final ciudades = snapshot.hasData
            ? _ciudadesDisponibles(snapshot.data!)
            : <String>[];
        final opcionesCiudad = <String>[_todasCiudades, ...ciudades];
        final etiquetasCiudad = <String>[
          'Ciudad: Todas',
          ...ciudades
              .map((ciudad) => ciudad == _sinCiudad ? 'Sin ciudad' : ciudad),
        ];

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
                _buildProveedoresFilterDropdown(
                  controller: _model.dropDownValueController ??=
                      FormFieldController<String>(null),
                  options: const ['Ultimos 7 dias', 'Ultimos 30 dias'],
                  onChanged: (val) =>
                      safeSetState(() => _model.dropDownValue = val),
                  hintText: 'Recientes',
                ),
                _buildProveedoresFilterDropdown(
                  controller: _model.ciudadFiltroValueController ??=
                      FormFieldController<String>(_todasCiudades),
                  options: opcionesCiudad,
                  optionLabels: etiquetasCiudad,
                  onChanged: (val) {
                    safeSetState(
                      () => _model.ciudadFiltroValue = val ?? _todasCiudades,
                    );
                    _resetearPaginacionProveedores();
                  },
                  hintText: 'Ciudad: Todas',
                  searchHintText: 'Buscar ciudad...',
                  isSearchable: true,
                ),
                _buildProveedoresFilterDropdown(
                  controller: _model.estadoFiltroValueController ??=
                      FormFieldController<String>(_todosEstados),
                  options: const [_todosEstados, 'activo', 'inactivo'],
                  optionLabels: const [
                    'Estado: Todos',
                    'Activo',
                    'Inactivo',
                  ],
                  onChanged: (val) {
                    safeSetState(
                      () => _model.estadoFiltroValue = val ?? _todosEstados,
                    );
                    _resetearPaginacionProveedores();
                  },
                  hintText: 'Estado: Todos',
                ),
                _buildProveedoresFilterDropdown(
                  controller: _model.resenasFiltroValueController ??=
                      FormFieldController<String>(_todasResenas),
                  options: const [
                    _todasResenas,
                    '5',
                    '4',
                    '3',
                    '2',
                    '1',
                    _sinResenas,
                  ],
                  optionLabels: const [
                    'Reseñas: Todas',
                    '5 estrellas',
                    '4 estrellas o más',
                    '3 estrellas o más',
                    '2 estrellas o más',
                    '1 estrella o más',
                    'Sin reseñas',
                  ],
                  onChanged: (val) {
                    safeSetState(
                      () => _model.resenasFiltroValue = val ?? _todasResenas,
                    );
                    _resetearPaginacionProveedores();
                  },
                  hintText: 'Reseñas: Todas',
                ),
              ],
              summary: RichText(
                textScaler: MediaQuery.of(context).textScaler,
                text: TextSpan(
                  style: textStyle.copyWith(color: const Color(0xFF0B6244)),
                  children: [
                    const TextSpan(text: 'Total registrados: '),
                    TextSpan(
                      text: totalRegistrados.toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 20.0,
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

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => Proveedores2Model());

    _model.textFieldbuscarTextController ??= TextEditingController();
    _model.textFieldbuscarFocusNode ??= FocusNode();

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  Widget _buildBreadcrumb(BuildContext context) {
    return ResponsiveToolbarRow(
  breakpoint: 980.0,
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
            'Proveedores',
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
              Proveedores2Widget.routeName,
              queryParameters: {
                'categoriaid':
                    serializeParam(
                  widget!.categoriaid,
                  ParamType.String,
                ),
                'categorianombre':
                    serializeParam(
                  widget!.categorianombre,
                  ParamType.String,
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
              widget!.categorianombre,
              'Categoria',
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
                            if (MenuWidget.breadcrumbEnBarraSuperior(context)) ...[
                              Padding(
                                padding: const EdgeInsetsDirectional.only(start: 24.0),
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
                                  controller:
                                      _model.textFieldbuscarTextController,
                                  focusNode: _model.textFieldbuscarFocusNode,
                                  onChanged: (_) => EasyDebounce.debounce(
                                    '_model.textFieldbuscarTextController',
                                    Duration(milliseconds: 2000),
                                    () async {
                                      safeSetState(
                                          () => _model.requestCompleter = null);
                                      _resetearPaginacionProveedores();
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
                                    hintText: 'Buscar proveedor',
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
                                  validator: _model
                                      .textFieldbuscarTextControllerValidator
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
                        child: FutureBuilder<List<VwProfesionalesCompletoRow>>(
                          future: (_model.requestCompleter ??=
                                  Completer<List<VwProfesionalesCompletoRow>>()
                                    ..complete(consultarProfesionales(
                                      verificado: 'verificado',
                                      categoriaId: widget!.categoriaid,
                                      busqueda: _model
                                          .textFieldbuscarTextController.text,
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
                            List<VwProfesionalesCompletoRow>
                                containerbusquedaVwProfesionalesCompletoRowList =
                                snapshot.data!;

                            return Container(
                              decoration: BoxDecoration(),
                              child: Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    pagePadding, 16.0, pagePadding, 0.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.max,
                                  children: [
                                    if (!MenuWidget.breadcrumbEnBarraSuperior(context)) _buildBreadcrumb(context),
                                    _buildRecentFilterPanel(
                                      containerbusquedaVwProfesionalesCompletoRowList,
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsetsDirectional.fromSTEB(
                                            0.0, 20.0, 0.0, 16.0),
                                        child: _buildPaginatedProvidersTable(
                                          containerbusquedaVwProfesionalesCompletoRowList,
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
