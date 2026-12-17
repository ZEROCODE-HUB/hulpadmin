import '/components/texto_tabla_completo.dart';
import '/components/tooltip_sin_bloquear_scroll.dart';
import '/backend/supabase/supabase.dart';
import '/components/editar_cliente_modal.dart';
import '/flutter_flow/dialog_helpers.dart';
import '/components/crear_usuario_widget.dart';
import '/components/nombre_cliente_text.dart';
import '/flutter_flow/cliente_nombre_helpers.dart';
import '/flutter_flow/tipo_documento.dart';
import '/components/historial_servicios_widget.dart';
import '/components/responsive_layout_rows.dart';
import '/flutter_flow/flutter_flow_data_table.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import '/web/menu/menu_widget.dart';
import '/web/shared/admin_loading_skeleton.dart';
import '/web/shared/admin_page_spacing.dart';
import 'usuarios_loading_skeleton.dart';
import 'dart:ui';
import '/index.dart';
import 'dart:async';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '/components/hulp_input_decoration.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgresChangeEvent, RealtimeChannel, RealtimeSubscribeStatus;
import 'usuarios_model.dart';
export 'usuarios_model.dart';

class UsuariosWidget extends StatefulWidget {
  const UsuariosWidget({super.key});

  static String routeName = 'Usuarios';
  static String routePath = '/usuarios';

  @override
  State<UsuariosWidget> createState() => _UsuariosWidgetState();
}

class _UsuariosWidgetState extends State<UsuariosWidget> {
  static const String _todosOrigen = '__todos_origen__';
  static const String _origenExterno = 'Externo';
  static const String _origenAplicativo = 'Aplicativo';
  static const String _todosTiposDocumento = '__todos_tipos_documento__';
  static const String _sinTipoDocumento = '__sin_tipo_documento__';

  RealtimeChannel? _usuariosRealtimeChannel;
  Timer? _usuariosRefreshTimer;

  Widget _avatarUsuarioFallback() => Container(
        width: 52.0,
        height: 52.0,
        decoration: BoxDecoration(
          color: const Color(0xFFE8F2EC),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFD7E5DC)),
        ),
        child: Icon(
          Icons.person_outline_rounded,
          color: FlutterFlowTheme.of(context).primary,
          size: 28.0,
        ),
      );

  Widget _fotoUsuario(String? fotoPerfilUrl) {
    final url = fotoPerfilUrl?.trim();
    if (url == null || url.isEmpty) return _avatarUsuarioFallback();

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
              loadingProgress == null ? child : _avatarUsuarioFallback(),
          errorBuilder: (context, error, stackTrace) =>
              _avatarUsuarioFallback(),
        ),
      ),
    );
  }

  void _suscribirCambiosUsuarios() {
    _usuariosRealtimeChannel = SupaFlow.client
        .channel('admin-usuarios-${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'usuarios',
          callback: (_) => _programarActualizacionUsuarios(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'solicitudes_servicio',
          callback: (_) => _programarActualizacionUsuarios(),
        )
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            _programarActualizacionUsuarios();
          }
        });
  }

  void _programarActualizacionUsuarios() {
    _usuariosRefreshTimer?.cancel();
    _usuariosRefreshTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      safeSetState(() => _model.requestCompleter = null);
    });
  }

  Future<void> _editarPerfilCliente(VwListaUsuariosConServiciosRow usuario) async {
    final id = usuario.id;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo identificar al cliente.')));
      return;
    }
    try {
      final perfiles = await UsuariosTable().querySingleRow(queryFn: (q) => q.eqOrNull('id', id));
      if (!mounted) return;
      final perfil = perfiles.firstOrNull;
      if (perfil == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cliente no encontrado.')));
        return;
      }
      final cambiado = await showMapSafeDialog<bool>(context: context, barrierDismissible: false,
        builder: (_) => EditarClienteModal(perfil: perfil));
      if (mounted && cambiado == true) {
        safeSetState(() => _model.requestCompleter = null);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo cargar el perfil.')));
    }
  }

  late UsuariosModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  static DateTime _epochFallback(DateTime? d) =>
      d ?? DateTime.fromMillisecondsSinceEpoch(0);

  /// Filtra por ventana de registro según el dropdown (Recientes = sin recorte).
  List<VwListaUsuariosConServiciosRow> _applyFechaRegistroFilter(
    List<VwListaUsuariosConServiciosRow> base,
  ) {
    final sel = _model.dropDownValue?.trim();
    if (sel == null || sel.isEmpty || sel == 'Recientes') {
      return base;
    }

    final now = DateTime.now();
    late final DateTime desde;
    if (sel == 'Ultimos 7 dias') {
      desde = now.subtract(const Duration(days: 7));
    } else if (sel == 'Ultimos 30 dias') {
      desde = now.subtract(const Duration(days: 30));
    } else {
      return base;
    }

    return base.where((e) {
      final d = e.fechaRegistro;
      if (d == null) return false;
      return !d.isBefore(desde);
    }).toList();
  }

  List<VwListaUsuariosConServiciosRow> _usuariosParaTabla({
    required List<VwListaUsuariosConServiciosRow> filtroBusqueda,
    required List<VwListaUsuariosConServiciosRow> todos,
  }) {
    final hayTexto = _model.textController.text.trim().isNotEmpty;
    final base = hayTexto
        ? filtroBusqueda
        : todos
            .sortedList(
              keyOf: (e) => _epochFallback(e.fechaRegistro),
              desc: true,
            )
            .toList();
    final porFecha = _applyFechaRegistroFilter(base);
    final origen = _model.origenFiltroValue ?? _todosOrigen;
    final tipoDocumento =
        _model.tipoDocumentoFiltroValue ?? _todosTiposDocumento;

    return porFecha.where((usuario) {
      if (origen == _origenExterno && usuario.usuarioExterno != true) {
        return false;
      }
      if (origen == _origenAplicativo && usuario.usuarioExterno == true) {
        return false;
      }

      final documento = usuario.tipoDocumento?.trim();
      final documentoNormalizado =
          documento == null ? null : _normalizarTipoDocumento(documento);
      final sinDocumento = documentoNormalizado == null ||
          documentoNormalizado.isEmpty ||
          documentoNormalizado == 'sin documento';
      if (tipoDocumento == _sinTipoDocumento) return sinDocumento;
      if (tipoDocumento != _todosTiposDocumento &&
          (sinDocumento || documentoNormalizado != tipoDocumento)) {
        return false;
      }
      return true;
    }).toList();
  }

  String _normalizarTipoDocumento(String tipoDocumento) => (normalizarTipoDocumento(tipoDocumento) ?? '')
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n');

  String _etiquetaTipoDocumento(String tipoDocumento) {
    switch (_normalizarTipoDocumento(tipoDocumento)) {
      case 'cedula de ciudadania':
        return 'Cédula de ciudadanía';
      case 'cedula de extranjeria':
        return 'Cédula de extranjería';
      case 'carnet de extranjeria':
        return 'Carnet de extranjería';
      default:
        return tipoDocumento.trim();
    }
  }

  Map<String, String> _tiposDocumentoDisponibles(
    List<VwListaUsuariosConServiciosRow> usuarios,
  ) {
    final tipos = <String, String>{};
    for (final usuario in usuarios) {
      final tipo = usuario.tipoDocumento?.trim();
      if (tipo == null || tipo.isEmpty) continue;

      final clave = _normalizarTipoDocumento(tipo);
      if (clave.isEmpty || clave == 'sin documento') continue;
      tipos.putIfAbsent(clave, () => _etiquetaTipoDocumento(tipo));
    }

    final entradas = tipos.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return Map.fromEntries(entradas);
  }

  void _resetearPaginacionUsuarios() {
    final paginador =
        _model.paginatedDataTableController.paginatorController;
    if (paginador.isAttached) paginador.goToFirstPage();
  }

  Widget _buildUsersDropdown({
    required FormFieldController<String> controller,
    required List<String> options,
    required List<String> optionLabels,
    required String hintText,
    required ValueChanged<String?> onChanged,
    double width = 220.0,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) => FlutterFlowDropDown<String>(
        controller: controller,
        options: options,
        optionLabels: optionLabels,
        onChanged: onChanged,
        width: constraints.maxWidth.isFinite ? constraints.maxWidth : width,
        height: 48.0,
        textStyle: FlutterFlowTheme.of(context).bodyMedium.override(
              font: GoogleFonts.inter(),
              fontSize: 16.0,
            ),
        hintText: hintText,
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
        isSearchable: false,
        isMultiSelect: false,
      ),
    );
  }

  Widget _buildUsersFilterBar(
    BuildContext context, {
    required int total,
    required Map<String, String> tiposDocumento,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: FlutterFlowTheme.of(context).secondaryBackground,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: Color(0x7C766C4D), width: 0.5),
      ),
      padding: EdgeInsets.all(8.0),
      child: ResponsiveProviderFilterLayout(
        breakpoint: 900.0,
        label: Text(
          'Filtrar por:',
          style: FlutterFlowTheme.of(context).bodyMedium.override(
                font: GoogleFonts.inter(),
                color: Color(0xFF4A4A4A),
                fontSize: 16.0,
              ),
        ),
        filters: [
          _buildUsersDropdown(
            controller: _model.dropDownValueController ??=
                FormFieldController<String>(_model.dropDownValue),
            options: const [
              'Recientes',
              'Ultimos 7 dias',
              'Ultimos 30 dias',
            ],
            optionLabels: const [
              'Recientes',
              'Últimos 7 días',
              'Últimos 30 días',
            ],
            onChanged: (value) {
              safeSetState(() => _model.dropDownValue = value);
              _resetearPaginacionUsuarios();
            },
            hintText: 'Filtrar fecha',
          ),
          _buildUsersDropdown(
            controller: _model.origenFiltroValueController ??=
                FormFieldController<String>(_model.origenFiltroValue),
            options: const [
              _todosOrigen,
              _origenExterno,
              _origenAplicativo,
            ],
            optionLabels: const [
              'Origen: Todos',
              _origenExterno,
              _origenAplicativo,
            ],
            onChanged: (value) {
              safeSetState(
                () => _model.origenFiltroValue = value ?? _todosOrigen,
              );
              _resetearPaginacionUsuarios();
            },
            hintText: 'Origen: Todos',
          ),
          _buildUsersDropdown(
            controller: _model.tipoDocumentoFiltroValueController ??=
                FormFieldController<String>(_model.tipoDocumentoFiltroValue),
            options: [
              _todosTiposDocumento,
              _sinTipoDocumento,
              ...tiposDocumento.keys,
            ],
            optionLabels: [
              'Tipo documento: Todos',
              'Sin documento',
              ...tiposDocumento.values,
            ],
            onChanged: (value) {
              safeSetState(
                () => _model.tipoDocumentoFiltroValue =
                    value ?? _todosTiposDocumento,
              );
              _resetearPaginacionUsuarios();
            },
            hintText: 'Tipo documento: Todos',
            width: 280.0,
          ),
        ],
        summary: RichText(
          textScaler: MediaQuery.of(context).textScaler,
          text: TextSpan(
            style: FlutterFlowTheme.of(context).bodyMedium.override(
                  font: GoogleFonts.inter(),
                  color: Color(0xFF0B6244),
                  fontSize: 16.0,
                ),
            children: [
              TextSpan(text: 'Total registrados: '),
              TextSpan(
                text: total.toString(),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 20.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => UsuariosModel());

    _model.dropDownValue ??= 'Recientes';
    _model.origenFiltroValue ??= _todosOrigen;
    _model.tipoDocumentoFiltroValue ??= _todosTiposDocumento;
    _suscribirCambiosUsuarios();

    _model.textController ??= TextEditingController();
    _model.textFieldFocusNode ??= FocusNode();
    _model.textFieldFocusNode!.addListener(
      () async {
        safeSetState(() => _model.requestCompleter = null);
        await _model.waitForRequestCompleted();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _usuariosRefreshTimer?.cancel();
    final channel = _usuariosRealtimeChannel;
    if (channel != null) {
      unawaited(
        SupaFlow.client
            .removeChannel(channel)
            .then<void>((_) {})
            .catchError((_) {}),
      );
    }
    _model.dispose();

    super.dispose();
  }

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
        context.goNamed(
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
          UsuariosWidget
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
        'Usuarios',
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
    final paddingHorizontal = AdminPageSpacing.contentHorizontal(context);
    final headerHorizontal = AdminPageSpacing.headerHorizontal(context);
    final isShortViewport = MediaQuery.sizeOf(context).height < 500.0;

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
                            Expanded(
                              child: Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                  headerHorizontal, 0.0, 12.0, 0.0),
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: ConstrainedBox(
                                  constraints:
                                      BoxConstraints(
                                        maxWidth:
                                            AdminHeaderSearchWidth.standardWidth,
                                      ),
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
                                    hintText: 'Buscar usuario',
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
                            ),
                            ),
                            Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                  16.0, 12.0, headerHorizontal, 12.0),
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
                        child:
                            FutureBuilder<List<VwListaUsuariosConServiciosRow>>(
                          future: (_model.requestCompleter ??= Completer<
                                  List<VwListaUsuariosConServiciosRow>>()
                                ..complete(VwListaUsuariosConServiciosTable()
                                    .queryRows(
                                  queryFn: (q) => q
                                      .eqOrNull(
                                        'rol',
                                        'usuario',
                                      )
                                      .ilike(
                                        'nombres',
                                        '%${_model.textController.text}%',
                                      ),
                                )))
                              .future,
                          builder: (context, snapshot) {
                            // Customize what your widget looks like when it's loading.
                            if (!snapshot.hasData) {
                              return UsuariosLoadingSkeleton(
                                breadcrumb:
                                    MenuWidget.breadcrumbEnBarraSuperior(context)
                                        ? null
                                        : _buildBreadcrumb(context),
                                isShortViewport: isShortViewport,
                              );
                            }
                            List<VwListaUsuariosConServiciosRow>
                                containerfiltroVwListaUsuariosConServiciosRowList =
                                snapshot.data!;

                            return Container(
                              decoration: BoxDecoration(),
                              child: FutureBuilder<
                                  List<VwListaUsuariosConServiciosRow>>(
                                future: VwListaUsuariosConServiciosTable()
                                    .queryRows(
                                  queryFn: (q) => q.eqOrNull(
                                    'rol',
                                    'usuario',
                                  ),
                                ),
                                builder: (context, snapshot) {
                                  // Customize what your widget looks like when it's loading.
                                  if (!snapshot.hasData) {
                                    return UsuariosLoadingSkeleton(
                                      breadcrumb: MenuWidget
                                              .breadcrumbEnBarraSuperior(
                                                  context)
                                          ? null
                                          : _buildBreadcrumb(context),
                                      isShortViewport: isShortViewport,
                                    );
                                  }
                                  List<VwListaUsuariosConServiciosRow>
                                      containerVwListaUsuariosConServiciosRowList =
                                      snapshot.data!;
                                  final usuariosParaMostrar = _usuariosParaTabla(
                                    filtroBusqueda:
                                        containerfiltroVwListaUsuariosConServiciosRowList,
                                    todos:
                                        containerVwListaUsuariosConServiciosRowList,
                                  );
                                  final tiposDocumento =
                                      _tiposDocumentoDisponibles(
                                    containerVwListaUsuariosConServiciosRowList,
                                  );

                                  return Container(
                                    decoration: BoxDecoration(),
                                    child: Padding(
                                      padding: EdgeInsetsDirectional.fromSTEB(
                                          paddingHorizontal,
                                          16.0,
                                          paddingHorizontal,
                                          0.0),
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
                                                    0.0,
                                                    isShortViewport ? 8.0 : 16.0,
                                                    0.0,
                                                    0.0),
                                            child: ResponsiveSpaceBetween(
                                              breakpoint: 900.0,
                                              runSpacing:
                                                  isShortViewport ? 6.0 : 12.0,
                                              leading: Text(
                                                  'Usuarios',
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
                                                trailing: Builder(
                                                  builder: (context) =>
                                                      FFButtonWidget(
                                                    onPressed: () async {
                                                      await showMapSafeDialog(
                                                        context: context,
                                                        builder:
                                                            (dialogContext) {
                                                          return Dialog(
                                                            elevation: 0,
                                                            insetPadding:
                                                                EdgeInsets.all(16.0),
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
                                                                  CrearUsuarioWidget(),
                                                            ),
                                                          );
                                                        },
                                                      );
                                                    },
                                                    text: '+ Nuevo usuario',
                                                    options: FFButtonOptions(
                                                      height: 40.0,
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
                                                                  fontWeight: FlutterFlowTheme.of(
                                                                          context)
                                                                      .titleSmall
                                                                      .fontWeight,
                                                                  fontStyle: FlutterFlowTheme.of(
                                                                          context)
                                                                      .titleSmall
                                                                      .fontStyle,
                                                                ),
                                                                color: Colors
                                                                    .white,
                                                                letterSpacing:
                                                                    0.0,
                                                                fontWeight: FlutterFlowTheme.of(
                                                                        context)
                                                                    .titleSmall
                                                                    .fontWeight,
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
                                            ),
                                          ),
                                          Padding(
                                            padding: EdgeInsetsDirectional.fromSTEB(
                                                0.0,
                                                isShortViewport ? 8.0 : 24.0,
                                                0.0,
                                                0.0),
                                            child: _buildUsersFilterBar(
                                              context,
                                              total: usuariosParaMostrar.length,
                                              tiposDocumento: tiposDocumento,
                                            ),
                                          ),
                                          Expanded(
                                            child: Padding(
                                              padding: EdgeInsetsDirectional
                                                  .fromSTEB(
                                                      0.0,
                                                      isShortViewport ? 8.0 : 20.0,
                                                      0.0,
                                                      isShortViewport ? 8.0 : 16.0),
                                              child: Container(
                                                decoration: BoxDecoration(),
                                                child: Container(
                                                  height: double.infinity,
                                                  decoration: BoxDecoration(),
                                                  child: Builder(
                                                    builder: (context) {
                                                      final users =
                                                          usuariosParaMostrar;

                                                      return FlutterFlowDataTable<
                                                          VwListaUsuariosConServiciosRow>(
                                                        controller: _model
                                                            .paginatedDataTableController,
                                                        data: users,
                                                        columnsBuilder:
                                                            (onSortChanged) => [
                                                          DataColumn2(
                                                            label:
                                                                DefaultTextStyle
                                                                    .merge(
                                                              softWrap: true,
                                                              child: Text(
                                                                'Foto',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      fontStyle: FlutterFlowTheme.of(
                                                                              context)
                                                                          .bodyMedium
                                                                          .fontStyle,
                                                                    ),
                                                              ),
                                                            ),
                                                            fixedWidth: 80.0,
                                                          ),
                                                          DataColumn2(
                                                            label:
                                                                DefaultTextStyle
                                                                    .merge(
                                                              softWrap: true,
                                                              child: Text(
                                                                'Fecha y hora registro',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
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
                                                                'Nombre',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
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
                                                                'Correo',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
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
                                                                'Celular',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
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
                                                                'Tipo documento',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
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
                                                                'Número ID',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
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
                                                                'Historial',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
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
                                                                'Origen',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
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
                                                                'Editar perfil',
                                                                style: FlutterFlowTheme.of(
                                                                        context)
                                                                    .bodyMedium
                                                                    .override(
                                                                      font: GoogleFonts
                                                                          .inter(
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                      ),
                                                                      fontSize:
                                                                          16.0,
                                                                      letterSpacing:
                                                                          0.0,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      fontStyle: FlutterFlowTheme.of(
                                                                              context)
                                                                          .bodyMedium
                                                                          .fontStyle,
                                                                    ),
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                        dataRowBuilder: (usersItem,
                                                                usersIndex,
                                                                selected,
                                                                onSelectChanged) =>
                                                            DataRow(
                                                          color:
                                                              MaterialStateProperty
                                                                  .all(
                                                            usersIndex % 2 == 0
                                                                ? FlutterFlowTheme.of(
                                                                        context)
                                                                    .secondaryBackground
                                                                : FlutterFlowTheme.of(
                                                                        context)
                                                                    .secondaryBackground,
                                                          ),
                                                          cells: [
                                                            Center(
                                                              child: _fotoUsuario(
                                                                usersItem
                                                                    .fotoPerfilUrl,
                                                              ),
                                                            ),
                                                            TextoTablaCompleto(
                                                              '${dateTimeFormat("d/M/y", usersItem.fechaRegistro)} - ${dateTimeFormat("Hm", usersItem.fechaRegistro)}',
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
                                                            NombreClienteText(
                                                              nombre: nombreClienteDePerfil(
                                                                usersItem.nombres,
                                                                usersItem.apellidos,
                                                              ),
                                                              style: FlutterFlowTheme
                                                                      .of(context)
                                                                  .bodyMedium
                                                                  .override(
                                                                    font: GoogleFonts
                                                                        .inter(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .normal,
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
                                                                            .normal,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                            ),
                                                            TextoTablaCompleto(
                                                              valueOrDefault<
                                                                  String>(
                                                                usersItem
                                                                    .correoElectronico,
                                                                'Sin correo',
                                                              ),
                                                              style: FlutterFlowTheme
                                                                      .of(context)
                                                                  .bodyMedium
                                                                  .override(
                                                                    font: GoogleFonts
                                                                        .inter(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .normal,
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
                                                                            .normal,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                            ),
                                                            TextoTablaCompleto(
                                                              valueOrDefault<
                                                                  String>(
                                                                '${usersItem.codigoPais} ${usersItem.telefono}',
                                                                'Sin teléfono',
                                                              ),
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
                                                                normalizarTipoDocumento(
                                                                    usersItem.tipoDocumento),
                                                                'Sin documento',
                                                              ),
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
                                                                usersItem
                                                                    .numeroDocumento,
                                                                'Sin número',
                                                              ),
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
                                                            Builder(
                                                              builder:
                                                                  (context) =>
                                                                      InkWell(
                                                                splashColor: Colors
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
                                                                            EdgeInsets.all(16.0),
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
                                                                              HistorialServiciosWidget(
                                                                            userId:
                                                                                usersItem.id!,
                                                                          ),
                                                                        ),
                                                                      );
                                                                    },
                                                                  );
                                                                },
                                                                child: TextoTablaCompleto(
                                                                  '${usersItem.totalServiciosFinalizados?.toString()} de ${usersItem.totalServicios?.toString()}',
                                                                  style: FlutterFlowTheme.of(
                                                                          context)
                                                                      .bodyMedium
                                                                      .override(
                                                                        font: GoogleFonts
                                                                            .inter(
                                                                          fontWeight: FlutterFlowTheme.of(context)
                                                                              .bodyMedium
                                                                              .fontWeight,
                                                                          fontStyle: FlutterFlowTheme.of(context)
                                                                              .bodyMedium
                                                                              .fontStyle,
                                                                        ),
                                                                        letterSpacing:
                                                                            0.0,
                                                                        fontWeight: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontWeight,
                                                                        fontStyle: FlutterFlowTheme.of(context)
                                                                            .bodyMedium
                                                                            .fontStyle,
                                                                        decoration:
                                                                            TextDecoration.underline,
                                                                      ),
                                                                ),
                                                              ),
                                                            ),
                                                            TextoTablaCompleto(
                                                              usersItem.usuarioExterno ==
                                                                      true
                                                                  ? 'Externo'
                                                                  : 'Aplicativo',
                                                              style: FlutterFlowTheme.of(
                                                                      context)
                                                                  .bodyMedium
                                                                  .override(
                                                                    font: GoogleFonts
                                                                        .inter(
                                                                      fontWeight: FlutterFlowTheme.of(context)
                                                                          .bodyMedium
                                                                          .fontWeight,
                                                                      fontStyle: FlutterFlowTheme.of(context)
                                                                          .bodyMedium
                                                                          .fontStyle,
                                                                    ),
                                                                    letterSpacing:
                                                                        0.0,
                                                                    fontWeight: FlutterFlowTheme.of(context)
                                                                        .bodyMedium
                                                                        .fontWeight,
                                                                    fontStyle: FlutterFlowTheme.of(context)
                                                                        .bodyMedium
                                                                        .fontStyle,
                                                                  ),
                                                            ),
                                                            // El perfil se actualiza mediante la Edge Function;
                                                            // la tabla nunca modifica datos de Auth directamente.
                                                            TooltipSinBloquearScroll(
                                                              message: 'Editar perfil',
                                                              child: FlutterFlowIconButton(
                                                                borderRadius: 10.0,
                                                                buttonSize: 34.0,
                                                                fillColor: FlutterFlowTheme.of(context).warning,
                                                                icon: Icon(Icons.edit,
                                                                    color: FlutterFlowTheme.of(context).info,
                                                                    size: 18.0),
                                                                onPressed: () => _editarPerfilCliente(usersItem),
                                                              ),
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
                                                            false,
                                                        minWidth: 1450.0,
                                                        width:
                                                            double.infinity,
                                                        height:
                                                            double.infinity,
                                                        headingRowHeight: 56.0,
                                                        dataRowHeight: 68.0,
                                                        columnSpacing: 20.0,
                                                        headingRowColor:
                                                            Color(0xFFFBFAF9),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(20.0),
                                                        addHorizontalDivider:
                                                            false,
                                                        addTopAndBottomDivider:
                                                            false,
                                                        hideDefaultHorizontalDivider:
                                                            true,
                                                        addVerticalDivider:
                                                            false,
                                                      );
                                                    },
                                                  ),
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
