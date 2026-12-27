import '/backend/supabase/supabase.dart';
import '/components/tooltip_sin_bloquear_scroll.dart';
import '/components/responsive_layout_rows.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/web/menu/menu_widget.dart';
import '/web/shared/admin_loading_skeleton.dart';
import '/web/shared/admin_page_spacing.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'ciudades_model.dart';
import 'ciudad_formulario_dialog.dart';
export 'ciudades_model.dart';

/// Mantenimiento de las ciudades en las que opera Hulp.
///
/// Esta tabla la consumen el registro de Talento, el alta de proveedores y
/// clientes, y el formulario de solicitudes: lo que se añada aquí aparece
/// solo en todos esos sitios.
class CiudadesWidget extends StatefulWidget {
  const CiudadesWidget({super.key});

  static String routeName = 'Ciudades';
  static String routePath = '/ciudades';

  @override
  State<CiudadesWidget> createState() => _CiudadesWidgetState();
}

class _CiudadesWidgetState extends State<CiudadesWidget> {
  late CiudadesModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final _busquedaController = TextEditingController();
  final _busquedaFocusNode = FocusNode();
  bool _formularioAbierto = false;
  String _filtroEstado = 'todos';
  int _paginaActual = 0;
  int _filasPorPagina = 10;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => CiudadesModel());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _model.cargar();
      safeSetState(() {});
    });
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    _busquedaFocusNode.dispose();
    _model.dispose();
    super.dispose();
  }

  List<CiudadesRow> _ciudadesFiltradas() {
    final consulta = _busquedaController.text.trim().toLowerCase();
    return _model.ciudades
        .where((ciudad) {
          final coincideBusqueda =
              consulta.isEmpty || ciudad.nombre.toLowerCase().contains(consulta);
          final activa = ciudad.activo ?? false;
          final coincideEstado = _filtroEstado == 'todos' ||
              (_filtroEstado == 'activas' && activa) ||
              (_filtroEstado == 'inactivas' && !activa);
          return coincideBusqueda && coincideEstado;
        })
        .toList();
  }

  Widget _barraFiltrosCiudades(int total) {
    final textoFiltro = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(),
          fontSize: 16,
          letterSpacing: 0,
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFAF9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x7C766C4D), width: 0.5),
      ),
      child: ResponsiveProviderFilterLayout(
        label: Text('Filtrar por:', style: textoFiltro),
        filters: [
          ResponsiveFilterField(
            selector: Container(
              width: 210,
              height: 48,
              padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFBFAF9),
                border: Border.all(color: const Color(0xFFDFDFDF)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _filtroEstado,
                  isExpanded: true,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: FlutterFlowTheme.of(context).secondaryText,
                    size: 24,
                  ),
                  style: textoFiltro,
                  items: const [
                    DropdownMenuItem(
                      value: 'todos',
                      child: Text('Estado: Todos'),
                    ),
                    DropdownMenuItem(
                      value: 'activas',
                      child: Text('Activas'),
                    ),
                    DropdownMenuItem(
                      value: 'inactivas',
                      child: Text('Inactivas'),
                    ),
                  ],
                  onChanged: (estado) {
                    if (estado == null) return;
                    safeSetState(() {
                      _filtroEstado = estado;
                      _paginaActual = 0;
                    });
                  },
                ),
              ),
            ),
          ),
        ],
        summary: RichText(
          textScaler: MediaQuery.of(context).textScaler,
          text: TextSpan(
            style: GoogleFonts.inter(
              color: const Color(0xFF0B6244),
              fontSize: 16,
            ),
            children: [
              const TextSpan(text: 'Total registradas: '),
              TextSpan(
                text: total.toString(),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        ),
        breakpoint: 900,
      ),
    );
  }

  Widget _paginacionCiudades(int total, int pagina) {
    final paginas = total == 0 ? 1 : (total / _filasPorPagina).ceil();
    final primeraFila = total == 0 ? 0 : pagina * _filasPorPagina + 1;
    final ultimaFila = (pagina * _filasPorPagina + _filasPorPagina)
        .clamp(0, total);
    final compacto = MediaQuery.sizeOf(context).width < 700;
    const colorDeshabilitado = Color(0xFF9AA09D);

    return SizedBox(
      height: 48,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            compacto ? 'Filas:' : 'Filas por página:',
            style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF666C68)),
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
                value: _filasPorPagina,
                items: const [5, 10, 20, 50]
                    .map((cantidad) => DropdownMenuItem<int>(
                          value: cantidad,
                          child: Text(cantidad.toString()),
                        ))
                    .toList(),
                onChanged: (cantidad) {
                  if (cantidad == null) return;
                  safeSetState(() {
                    _filasPorPagina = cantidad;
                    _paginaActual = 0;
                  });
                },
              ),
            ),
          ),
          const SizedBox(width: 18),
          Text(
            '$primeraFila–$ultimaFila de $total',
            style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF666C68)),
          ),
          const SizedBox(width: 12),
          if (!compacto)
            IconButton(
              tooltip: 'Primera página',
              onPressed: pagina > 0
                  ? () => safeSetState(() => _paginaActual = 0)
                  : null,
              icon: const Icon(Icons.first_page),
              color: const Color(0xFF626966),
              disabledColor: colorDeshabilitado,
            ),
          IconButton(
            tooltip: 'Página anterior',
            constraints: compacto
                ? const BoxConstraints.tightFor(width: 36, height: 40)
                : null,
            onPressed: pagina > 0
                ? () => safeSetState(() => _paginaActual = pagina - 1)
                : null,
            icon: const Icon(Icons.chevron_left),
            color: const Color(0xFF626966),
            disabledColor: colorDeshabilitado,
          ),
          IconButton(
            tooltip: 'Página siguiente',
            constraints: compacto
                ? const BoxConstraints.tightFor(width: 36, height: 40)
                : null,
            onPressed: pagina + 1 < paginas
                ? () => safeSetState(() => _paginaActual = pagina + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
            color: const Color(0xFF626966),
            disabledColor: colorDeshabilitado,
          ),
          if (!compacto)
            IconButton(
              tooltip: 'Última página',
              onPressed: pagina + 1 < paginas
                  ? () => safeSetState(() => _paginaActual = paginas - 1)
                  : null,
              icon: const Icon(Icons.last_page),
              color: const Color(0xFF626966),
              disabledColor: colorDeshabilitado,
            ),
        ],
      ),
    );
  }

  Widget _filaCiudad(CiudadesRow ciudad) {
    final tema = FlutterFlowTheme.of(context);
    final activa = ciudad.activo ?? false;

    return Container(
      decoration: BoxDecoration(
        color: tema.primaryBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD9C19C), width: 0.5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              ciudad.nombre,
              style: tema.bodyMedium.override(
                font: GoogleFonts.inter(fontWeight: FontWeight.w600),
                fontSize: 16,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: activa
                      ? const Color(0xFFD9F3DC)
                      : const Color(0xFFF1E9E7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  activa ? 'Activa' : 'Inactiva',
                  style: GoogleFonts.inter(
                    color: activa
                        ? const Color(0xFF17652E)
                        : const Color(0xFF795548),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          TooltipSinBloquearScroll(
            message: 'Editar',
            child: FlutterFlowIconButton(
              borderRadius: 10,
              buttonSize: 34,
              fillColor: tema.warning,
              icon: Icon(Icons.edit, color: tema.info, size: 18),
              onPressed: () => _abrirFormulario(ciudad: ciudad),
            ),
          ),
          const SizedBox(width: 3),
          TooltipSinBloquearScroll(
            message: 'Eliminar',
            child: FlutterFlowIconButton(
              borderRadius: 10,
              buttonSize: 35,
              fillColor: const Color(0xFFB81C2C),
              icon: Icon(Icons.close, color: tema.info, size: 18),
              onPressed: () => _eliminar(ciudad),
            ),
          ),
        ],
      ),
    );
  }

  Widget _barraFiltrosCiudadesCargando() {
    final textoFiltro = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(),
          fontSize: 16,
          letterSpacing: 0,
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFAF9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x7C766C4D), width: 0.5),
      ),
      child: ResponsiveProviderFilterLayout(
        label: Text('Filtrar por:', style: textoFiltro),
        filters: [
          ResponsiveFilterField(
            selector: Container(
              width: 210,
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFBFAF9),
                border: Border.all(color: const Color(0xFFDFDFDF)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Expanded(
                    child: AdminSkeletonBlock(width: 88, height: 14),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Color(0xFF69736E),
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ],
        summary: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Total registradas: ',
              style: textoFiltro.copyWith(color: const Color(0xFF0B6244)),
            ),
            const AdminSkeletonBlock(width: 28, height: 20),
          ],
        ),
        breakpoint: 900,
      ),
    );
  }

  Widget _filaCiudadCargando(int index) {
    final tema = FlutterFlowTheme.of(context);
    const anchoNombres = [96.0, 138.0, 84.0, 112.0, 72.0, 104.0];

    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: tema.primaryBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD9C19C), width: 0.5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerLeft,
              child: AdminSkeletonBlock(
                width: anchoNombres[index % anchoNombres.length],
                height: 16,
              ),
            ),
          ),
          const Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: AdminSkeletonBlock(
                width: 64,
                height: 24,
                borderRadius: BorderRadius.all(Radius.circular(20)),
                color: Color(0xFFE9F4EC),
              ),
            ),
          ),
          const AdminSkeletonBlock(
            width: 35,
            height: 35,
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
          const SizedBox(width: 3),
          const AdminSkeletonBlock(
            width: 35,
            height: 35,
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
        ],
      ),
    );
  }

  Widget _paginacionCiudadesCargando() => SizedBox(
        height: 48,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: const [
            AdminSkeletonBlock(width: 110, height: 14),
            SizedBox(width: 8),
            AdminSkeletonBlock(width: 64, height: 36),
            SizedBox(width: 18),
            AdminSkeletonBlock(width: 68, height: 14),
            SizedBox(width: 12),
            SizedBox(
              width: 36,
              child: Icon(Icons.first_page, color: Color(0xFFCDD3D0), size: 24),
            ),
            SizedBox(
              width: 36,
              child: Icon(Icons.chevron_left, color: Color(0xFFCDD3D0), size: 24),
            ),
            SizedBox(
              width: 36,
              child: Icon(Icons.chevron_right, color: Color(0xFFCDD3D0), size: 24),
            ),
            SizedBox(
              width: 36,
              child: Icon(Icons.last_page, color: Color(0xFFCDD3D0), size: 24),
            ),
          ],
        ),
      );

  Widget _resultadosCiudades() {
    if (_model.cargando) {
      return Column(
        children: [
          _barraFiltrosCiudadesCargando(),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 8),
              itemCount: 10,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, index) => _filaCiudadCargando(index),
            ),
          ),
          _paginacionCiudadesCargando(),
        ],
      );
    }
    if (_model.error != null) return Center(child: Text(_model.error!));

    final ciudades = _ciudadesFiltradas();
    final paginas = ciudades.isEmpty ? 1 : (ciudades.length / _filasPorPagina).ceil();
    final pagina = _paginaActual >= paginas ? paginas - 1 : _paginaActual;
    final ciudadesPagina = ciudades
        .skip(pagina * _filasPorPagina)
        .take(_filasPorPagina)
        .toList();

    return Column(
      children: [
        _barraFiltrosCiudades(ciudades.length),
        const SizedBox(height: 8),
        Expanded(
          child: ciudadesPagina.isEmpty
              ? Center(
                  child: Text(
                    ciudades.isEmpty &&
                            _busquedaController.text.trim().isEmpty &&
                            _filtroEstado == 'todos'
                        ? 'Todavía no hay ciudades'
                        : 'No se encontraron ciudades.',
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: ciudadesPagina.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _filaCiudad(ciudadesPagina[index]),
                ),
        ),
        _paginacionCiudades(ciudades.length, pagina),
      ],
    );
  }

  void _aviso(String mensaje, {bool exito = false}) {
    final tema = FlutterFlowTheme.of(context);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje, style: TextStyle(color: tema.primaryBackground)),
        duration: const Duration(milliseconds: 4000),
        backgroundColor: exito ? tema.primary : tema.error,
      ),
    );
  }

  /// Alta y edición comparten formulario: cambia el título y poco más.
  Future<void> _abrirFormulario({CiudadesRow? ciudad}) async {
    if (_formularioAbierto || !mounted) return;
    _formularioAbierto = true;
    try {
      final guardado = await mostrarFormularioCiudad(
        context: context,
        nombreInicial: ciudad?.nombre,
        activoInicial: ciudad?.activo ?? true,
        validarNombre: (nombre) {
          if (nombre.isEmpty) return 'El nombre no puede estar vacío';
          final repetida = _model.ciudades.any((c) =>
              c.id != ciudad?.id &&
              c.nombre.toLowerCase() == nombre.toLowerCase());
          return repetida ? 'Ya existe una ciudad con ese nombre' : null;
        },
        onGuardar: (nombre, activo) async {
          if (ciudad == null) {
            await CiudadesTable().insert({
              'nombre': nombre,
              'activo': activo,
              if (_model.provinciaPorDefecto != null)
                'provincia_id': _model.provinciaPorDefecto,
            });
          } else {
            await CiudadesTable().update(
              data: {'nombre': nombre, 'activo': activo},
              matchingRows: (rows) => rows.eqOrNull('id', ciudad.id),
            );
            // Las fichas guardan el nombre, no el id.
            if (ciudad.nombre != nombre) {
              await UsuariosTable().update(
                data: {'ciudad': nombre},
                matchingRows: (rows) => rows.eqOrNull('ciudad', ciudad.nombre),
              );
            }
          }
        },
      );
      if (!mounted || !guardado) return;
      await _model.cargar();
      if (!mounted) return;
      setState(() => _paginaActual = 0);
      _aviso(ciudad == null ? 'Ciudad creada' : 'Ciudad actualizada',
          exito: true);
    } finally {
      _formularioAbierto = false;
    }
  }

  Future<void> _eliminar(CiudadesRow ciudad) async {
    final usos = await _model.usosDe(ciudad);
    if (!mounted) return;

    // Borrar una ciudad en uso deja solicitudes sin referencia y proveedores
    // con una ciudad que ya no existe; en ese caso se ofrece desactivarla.
    final enUso = usos.solicitudes > 0 || usos.usuarios > 0;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(enUso ? 'Esta ciudad está en uso' : 'Eliminar ciudad'),
        content: Text(
          enUso
              ? '«${ciudad.nombre}» la usan ${usos.solicitudes} solicitud(es) y '
                  '${usos.usuarios} usuario(s).\n\nSi la eliminas, esas '
                  'solicitudes se quedan sin ciudad y esos usuarios con una '
                  'ciudad que ya no existe. Lo recomendable es desactivarla.'
              : '¿Eliminar «${ciudad.nombre}»? No la usa ninguna solicitud ni '
                  'ningún usuario.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          if (enUso)
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx, false);
                await CiudadesTable().update(
                  data: {'activo': false},
                  matchingRows: (rows) => rows.eqOrNull('id', ciudad.id),
                );
                await _model.cargar();
                safeSetState(() {});
                _aviso('Ciudad desactivada', exito: true);
              },
              child: const Text('Desactivar'),
            ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: FlutterFlowTheme.of(context).error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmado != true) return;
    try {
      await CiudadesTable().delete(
        matchingRows: (rows) => rows.eqOrNull('id', ciudad.id),
      );
      await _model.cargar();
      safeSetState(() {});
      _aviso('Ciudad eliminada', exito: true);
    } catch (e) {
      _aviso('No se pudo eliminar: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = FlutterFlowTheme.of(context);
    final pageHorizontal = AdminPageSpacing.contentHorizontal(context);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: MenuWidget.barraMovil(context),
        drawer: MenuWidget.menuMovil(context),
        key: scaffoldKey,
        backgroundColor: tema.secondaryBackground,
        body: SafeArea(
          top: true,
          child: Align(
            alignment: const AlignmentDirectional(0.0, -1.0),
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
                    children: [
                      AdminPageHeaderBar(
                        routeTitle: 'Ciudades',
                        searchHint: 'Buscar ciudad',
                        controller: _busquedaController,
                        focusNode: _busquedaFocusNode,
                        onChanged: (_) => safeSetState(() {
                          _paginaActual = 0;
                        }),
                      ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            pageHorizontal,
                            16,
                            pageHorizontal,
                            8,
                          ),
                          child: Column(
                            children: [
                              ResponsiveHeadingActionRow(
                                breakpoint: 700,
                                runSpacing: 12,
                                children: [
                                  Text(
                                    'Ciudades',
                                    style: tema.bodyMedium.override(
                                      font: GoogleFonts.inter(
                                        fontWeight: FontWeight.bold,
                                      ),
                                      color: tema.primary,
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  FilledButton.icon(
                                    onPressed: () => _abrirFormulario(),
                                    icon: const Icon(Icons.add, size: 18),
                                    label: const Text('Agregar ciudad'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: tema.primary,
                                      fixedSize: const Size(200, 40),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 0,
                                      ),
                                      textStyle: GoogleFonts.interTight(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Expanded(child: _resultadosCiudades()),
                            ],
                          ),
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
