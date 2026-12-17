import 'dart:async';

import 'package:data_table_2/data_table_2.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '/backend/agenda_solicitudes.dart';
import '/backend/exportar_solicitudes.dart';
import '/backend/marcadores_solicitud.dart';
import '/backend/supabase/supabase.dart';
import '/components/solicitud_horas_dialog.dart';
import '/components/tooltip_sin_bloquear_scroll.dart';
import '/flutter_flow/cliente_nombre_helpers.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/web/shared/admin_page_spacing.dart';
import 'descargar_excel_button.dart';
import 'marcadores_fila_solicitud.dart';
import 'solicitudes_data_table.dart';

class AgendaDiaWidget extends StatefulWidget {
  const AgendaDiaWidget({
    super.key,
    required this.activa,
    required this.cambios,
    required this.onHoraGuardada,
    required this.encabezado,
    required this.abrirDetalles,
    required this.abrirCliente,
    required this.enviarPerfil,
    required this.enviandoPerfiles,
    required this.confirmaciones,
    required this.confirmarWhatsApp,
    required this.cambiarMarcador,
    required this.marcadoresGuardando,
    required this.erroresMarcador,
  });

  final bool activa;
  final Stream<String?> cambios;
  final ValueChanged<String> onHoraGuardada;
  final Widget Function(Widget descarga) encabezado;
  final ValueChanged<VwSolicitudesServiciosCompletaRow> abrirDetalles;
  final ValueChanged<String> abrirCliente;
  final ValueChanged<VwSolicitudesServiciosCompletaRow> enviarPerfil;
  final Set<String> enviandoPerfiles;
  final ValueNotifier<Map<String, EstadoConfirmacionWhatsApp>> confirmaciones;
  final ValueChanged<String> confirmarWhatsApp;
  final void Function(
          String id, MarcadorSolicitud marcador, MarcadoresSolicitud estado)
      cambiarMarcador;
  final Set<String> marcadoresGuardando;
  final Map<String, String> erroresMarcador;

  @override
  State<AgendaDiaWidget> createState() => _AgendaDiaWidgetState();
}

class _AgendaDiaWidgetState extends State<AgendaDiaWidget>
    with WidgetsBindingObserver {
  static const _naranja = Color(0xFF9C3D09);
  static const _fondoTabla = Color(0xFFF7F6F4);
  final _repositorio = const AgendaSolicitudesRepository();
  final _ciudades = <String, String>{};
  final _proveedores = <String, String>{};
  late final StreamSubscription<String?> _cambios;
  final _vertical = ScrollController();
  final _horizontal = ScrollController();
  Timer? _reloj;
  Timer? _refresco;
  Duration _desfaseServidor = Duration.zero;
  DateTime? _dia;
  DateTime? _diaCargado;
  DiaAgenda? _datos;
  String? _ciudad, _proveedor, _marcador;
  ContadorAgenda _contador = ContadorAgenda.servicios;
  bool _error = false;
  bool _cargando = false;
  int _versionCarga = 0;

  DateTime get _ahora => DateTime.now().toUtc().add(_desfaseServidor);
  DateTime get _diaVisible => _dia ?? diaBogota(_ahora);

  @override
  void initState() {
    super.initState();
    unawaited(initializeDateFormatting('es_CO'));
    WidgetsBinding.instance.addObserver(this);
    _cambios = widget.cambios.listen((_) => _programarRecarga());
    if (widget.activa) unawaited(_cargar());
  }

  @override
  void didUpdateWidget(covariant AgendaDiaWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activa && !oldWidget.activa) {
      unawaited(_cargar());
    } else if (!widget.activa && oldWidget.activa) {
      _reloj?.cancel();
      _refresco?.cancel();
      ++_versionCarga;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.activa && state == AppLifecycleState.resumed) {
      setState(() {});
      _programarRecarga();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_cambios.cancel());
    _reloj?.cancel();
    _refresco?.cancel();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  void _programarRecarga() {
    if (!widget.activa || _refresco?.isActive == true) return;
    _refresco = Timer(const Duration(milliseconds: 180), _cargar);
  }

  Future<void> _editarHora(String id, PasoAgenda paso) async {
    final guardado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SolicitudHorasDialog(solicitudId: id, paso: paso),
    );
    if (!mounted || guardado != true) return;
    widget.onHoraGuardada(id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Hora operativa guardada.')),
    );
  }

  void _programarReloj() {
    _reloj?.cancel();
    if (!widget.activa) return;
    final ahora = _ahora;
    final hoy = diaBogota(ahora);
    var siguiente = hoy.add(const Duration(days: 1) + desfaseBogota);
    for (final fila in _datos?.filas ?? const <FilaAgenda>[]) {
      final cita = fila.agendada;
      if (cita == null ||
          cita.isBefore(ahora) ||
          !cita.isBefore(siguiente) ||
          fila.finalizada ||
          fila.estaEnCurso ||
          fila.pasos[PasoAgenda.inicio]?.hora != null ||
          fila.pasos[PasoAgenda.fin]?.hora != null) {
        continue;
      }
      siguiente = cita;
    }
    _reloj = Timer(
        siguiente.difference(ahora) + const Duration(milliseconds: 30), () {
      if (!mounted || !widget.activa) return;
      if (_dia == null && diaBogota(_ahora) != hoy) {
        unawaited(_cargar(limpiar: true));
      } else {
        setState(() {});
        _programarReloj();
      }
    });
  }

  Future<void> _cargar({bool limpiar = false}) async {
    if (!mounted || !widget.activa) return;
    final version = ++_versionCarga;
    final dia = _diaVisible;
    setState(() {
      _cargando = true;
      _error = false;
      if (limpiar || _diaCargado != dia) _datos = null;
    });
    try {
      final resultado = await _repositorio.leerDia(
        dia,
        ciudad: _ciudad,
        proveedor: _proveedor,
        marcador: _marcador,
      );
      if (!mounted || version != _versionCarga) return;
      _desfaseServidor =
          resultado.horaServidor.difference(DateTime.now().toUtc());
      if (_dia == null && dia != _diaVisible) {
        await _cargar(limpiar: true);
        return;
      }
      setState(() {
        _datos = resultado;
        _diaCargado = dia;
        if (_ciudad case final id? when _ciudades.containsKey(id)) {
          final nombre = _ciudades[id]!;
          _ciudades
            ..clear()
            ..[id] = nombre;
        } else {
          _ciudades.clear();
        }
        if (_proveedor case final id? when _proveedores.containsKey(id)) {
          final nombre = _proveedores[id]!;
          _proveedores
            ..clear()
            ..[id] = nombre;
        } else {
          _proveedores.clear();
        }
        _ciudades.addEntries(
            resultado.ciudades.map((o) => MapEntry(o.id, o.nombre)));
        _proveedores.addEntries(
            resultado.proveedores.map((o) => MapEntry(o.id, o.nombre)));
        _cargando = false;
      });
      _programarReloj();
    } catch (_) {
      if (!mounted || version != _versionCarga) return;
      setState(() {
        _error = true;
        _cargando = false;
      });
      _programarReloj();
    }
  }

  void _cambiarDia(int cambio) {
    final nuevo = _diaVisible.add(Duration(days: cambio));
    _dia = nuevo == diaBogota(_ahora) ? null : nuevo;
    _reiniciarScroll();
    unawaited(_cargar(limpiar: true));
  }

  void _reiniciarScroll() {
    if (_vertical.hasClients) _vertical.jumpTo(0);
  }

  void _filtrar(VoidCallback cambiar) {
    setState(cambiar);
    _reiniciarScroll();
    unawaited(_cargar(limpiar: true));
  }

  String _tituloDia() {
    final dia = _diaVisible;
    final fecha = DateFormat("EEEE d 'de' MMMM", 'es_CO').format(dia);
    return dia == diaBogota(_ahora) ? 'Hoy · $fecha' : fecha;
  }

  @override
  Widget build(BuildContext context) {
    final tema = FlutterFlowTheme.of(context);
    final ahora = _ahora;
    final dia = _diaVisible;
    final base = _datos?.filas ?? const <FilaAgenda>[];
    final cantidades = {for (final tipo in ContadorAgenda.values) tipo: 0};
    for (final fila in base) {
      for (final tipo in ContadorAgenda.values) {
        if (fila.cumple(tipo, ahora)) cantidades[tipo] = cantidades[tipo]! + 1;
      }
    }
    final visibles = base.where((f) => f.cumple(_contador, ahora)).toList();
    final conFiltros = _ciudad != null ||
        _proveedor != null ||
        _marcador != null ||
        _contador != ContadorAgenda.servicios;
    final altoContenido =
        visibles.fold(48.0, (alto, fila) => alto + _altoFila(fila));
    return LayoutBuilder(builder: (context, limites) {
      final espacio = AdminPageSpacing.horizontalForWidth(limites.maxWidth);
      return CustomScrollView(primary: false, slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(espacio, 16, espacio, 0),
          sliver: SliverList.list(children: [
            widget.encabezado(DescargarExcelButton(
              cantidad: visibles.length,
              descargar: _cargando || _error || _diaCargado != dia
                  ? null
                  : () async {
                      try {
                        await const SolicitudesExcelRepository()
                            .descargarAgenda(dia, visibles);
                      } catch (_) {
                        if (mounted && widget.activa && dia == _diaVisible) {
                          unawaited(_cargar());
                        }
                        rethrow;
                      }
                    },
            )),
            const SizedBox(height: 16),
            _controles(tema),
            const SizedBox(height: 16),
            _tarjetas(tema, cantidades),
            if (_cargando && _datos != null)
              const LinearProgressIndicator(minHeight: 2),
            if (_error && _datos != null)
              _mensaje('No se pudo actualizar la agenda.', reintentar: true),
          ]),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(espacio, 16, espacio, 16),
          sliver: SliverLayoutBuilder(builder: (context, constraints) {
            if (_datos != null && visibles.isEmpty) {
              return SliverToBoxAdapter(
                child: _sinResultados(tema, conFiltros: conFiltros),
              );
            }
            final alto = (constraints.viewportMainAxisExtent -
                    constraints.precedingScrollExtent -
                    16)
                .clamp(340.0, double.infinity);
            return SliverToBoxAdapter(
              child: SizedBox(
                height: visibles.isEmpty ? 160 : altoContenido.clamp(0.0, alto),
                child: switch ((_datos, _cargando, _error, visibles.isEmpty)) {
                  (null, true, _, _) =>
                    const Center(child: CircularProgressIndicator()),
                  (null, _, true, _) =>
                    _mensaje('No se pudo cargar la agenda.', reintentar: true),
                  (_, _, _, true) =>
                    _mensaje('No hay servicios agendados para este día.'),
                  _ => _tabla(tema, visibles, ahora),
                },
              ),
            );
          }),
        ),
      ]);
    });
  }

  Widget _mensaje(String texto, {bool reintentar = false}) => Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(texto, textAlign: TextAlign.center),
            if (reintentar)
              TextButton(onPressed: _cargar, child: const Text('Reintentar')),
          ],
        ),
      );

  Widget _sinResultados(FlutterFlowTheme tema, {required bool conFiltros}) {
    const fondoIcono = Color(0xFFE0F3EA);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 48),
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 80,
                height: 80,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: fondoIcono,
                  shape: BoxShape.circle,
                ),
                child: conFiltros
                    ? SizedBox.square(
                        dimension: 46,
                        child: Stack(
                          children: [
                            Align(
                              alignment: Alignment.topLeft,
                              child: Icon(Icons.calendar_month_outlined,
                                  size: 40, color: tema.primary),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: DecoratedBox(
                                decoration: const BoxDecoration(
                                  color: fondoIcono,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.search,
                                    size: 25, color: tema.primary),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(Icons.calendar_today_outlined,
                              size: 46, color: tema.primary),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 10,
                            child: Icon(Icons.remove,
                                size: 16, color: tema.primary),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              conFiltros
                  ? 'No hay servicios con estos filtros'
                  : 'No hay servicios agendados para este día',
              textAlign: TextAlign.center,
              style: tema.titleMedium.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              conFiltros
                  ? 'Prueba con otros filtros para ver más servicios.'
                  : 'Selecciona otra fecha para consultar la agenda.',
              textAlign: TextAlign.center,
              style: tema.bodyMedium.copyWith(color: tema.secondaryText),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controles(FlutterFlowTheme tema) => LayoutBuilder(
        builder: (context, limites) => SizedBox(
          width: limites.maxWidth,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 10,
            spacing: 12,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _flechaDia(-1, Icons.chevron_left, 'Día anterior'),
                  Text(_tituloDia(),
                      style: tema.titleMedium.copyWith(
                          color: tema.primary, fontWeight: FontWeight.w700)),
                  _flechaDia(1, Icons.chevron_right, 'Día siguiente'),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filtro('Ciudad', 'Todas', _ciudad, _ciudades,
                      (id) => _filtrar(() => _ciudad = id)),
                  _filtro('Proveedor', 'Todos', _proveedor, _proveedores,
                      (id) => _filtrar(() => _proveedor = id)),
                  _filtro(
                      'Marcador',
                      'Todos',
                      _marcador,
                      opcionesFiltroMarcador,
                      (id) => _filtrar(() => _marcador = id)),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _flechaDia(int sentido, IconData icono, String etiqueta) =>
      SizedBox.square(
        dimension: 42,
        child: OutlinedButton(
          onPressed: () => _cambiarDia(sentido),
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Icon(icono, semanticLabel: etiqueta),
        ),
      );

  Widget _filtro(String etiqueta, String todos, String? seleccionado,
      Map<String, String> opciones, ValueChanged<String?> cambiar) {
    final tema = FlutterFlowTheme.of(context);
    return PopupMenuButton<String>(
      tooltip: 'Filtrar por ${etiqueta.toLowerCase()}',
      initialValue: seleccionado ?? '',
      onSelected: (id) => cambiar(id.isEmpty ? null : id),
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: Text(todos)),
        for (final opcion in opciones.entries)
          PopupMenuItem(value: opcion.key, child: Text(opcion.value)),
      ],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 225, minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: tema.secondaryBackground,
          border: Border.all(
              color: seleccionado == null ? tema.alternate : tema.primary),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
              child: Text('$etiqueta: ${opciones[seleccionado] ?? todos}',
                  overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 4),
          const Icon(Icons.keyboard_arrow_down, size: 18),
        ]),
      ),
    );
  }

  Widget _tarjetas(
          FlutterFlowTheme tema, Map<ContadorAgenda, int> cantidades) =>
      LayoutBuilder(builder: (context, limites) {
        final columnas = ((limites.maxWidth + 10) / 132)
            .floor()
            .clamp(1, ContadorAgenda.values.length);
        final ancho = (limites.maxWidth - (columnas - 1) * 10) / columnas;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final tipo in ContadorAgenda.values)
              _tarjeta(tema, tipo, _datos == null ? '—' : '${cantidades[tipo]}',
                  ancho),
          ],
        );
      });

  Widget _tarjeta(FlutterFlowTheme tema, ContadorAgenda tipo, String cantidad,
      double ancho) {
    final seleccionada = tipo == _contador;
    final alerta = tipo == ContadorAgenda.sinProveedor ||
        tipo == ContadorAgenda.sinIniciar;
    final color = seleccionada
        ? Colors.white
        : alerta
            ? _naranja
            : tema.primaryText;
    final borde = seleccionada
        ? tema.primary
        : alerta
            ? const Color(0xFFF5CEB1)
            : tema.alternate;
    return SizedBox(
      width: ancho,
      child: Semantics(
        selected: seleccionada,
        child: OutlinedButton(
          onPressed: () {
            setState(() =>
                _contador = seleccionada ? ContadorAgenda.servicios : tipo);
            _reiniciarScroll();
          },
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            minimumSize: const Size(0, 78),
            backgroundColor:
                seleccionada ? tema.primary : tema.secondaryBackground,
            foregroundColor: color,
            side: BorderSide(color: borde),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tipo.etiqueta, style: tema.bodyMedium.copyWith(color: color)),
            Text(cantidad,
                style: tema.headlineSmall
                    .copyWith(color: color, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  Widget _tabla(
          FlutterFlowTheme tema, List<FilaAgenda> filas, DateTime ahora) =>
      DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: tema.alternate),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: DataTable2(
            minWidth: 1110,
            horizontalMargin: 16,
            columnSpacing: 12,
            headingRowHeight: 42,
            headingRowColor: const WidgetStatePropertyAll(_fondoTabla),
            headingTextStyle:
                tema.bodyMedium.copyWith(fontWeight: FontWeight.w700),
            dataTextStyle: tema.bodyMedium,
            dataRowHeight: 72,
            scrollController: _vertical,
            horizontalScrollController: _horizontal,
            isVerticalScrollBarVisible: true,
            isHorizontalScrollBarVisible: true,
            columns: [
              const DataColumn2(label: Text('Hora'), fixedWidth: 92),
              const DataColumn2(label: Text('Cliente'), size: ColumnSize.L),
              const DataColumn2(label: Text('Servicio'), size: ColumnSize.L),
              const DataColumn2(label: Text('Proveedor'), size: ColumnSize.L),
              for (final paso in PasoAgenda.values)
                DataColumn2(label: Text(paso.etiqueta), size: ColumnSize.M),
            ],
            rows: [
              for (final (indice, fila) in filas.indexed)
                _fila(tema, fila, ahora, ultima: indice == filas.length - 1),
            ],
          ),
        ),
      );

  double _altoFila(FilaAgenda fila) {
    final id = fila.solicitud.solicitudId;
    final dosMarcas = fila.marcadores.revision && fila.marcadores.cambio;
    final base = dosMarcas ? 106.0 : 78.0;
    final extra = widget.marcadoresGuardando.contains(id) ||
            widget.erroresMarcador.containsKey(id)
        ? 24.0
        : 0.0;
    final escala = MediaQuery.textScalerOf(context).scale(14) / 14;
    return (base + extra) * escala.clamp(1.0, double.infinity);
  }

  DataRow2 _fila(FlutterFlowTheme tema, FilaAgenda fila, DateTime ahora,
      {required bool ultima}) {
    final item = fila.solicitud;
    final id = item.solicitudId!;
    final marca = fila.marcadores;
    final fondo = marca.revision
        ? fondoRevisionSolicitud
        : marca.cambio
            ? fondoCambioSolicitud
            : tema.secondaryBackground;
    final borde = marca.revision
        ? bordeRevisionSolicitud
        : marca.cambio
            ? bordeCambioSolicitud
            : Colors.transparent;
    final hora =
        fila.agendada == null ? 'Sin hora' : horaBogotaAgenda(fila.agendada!);
    return DataRow2(
      key: ValueKey(id),
      specificRowHeight: _altoFila(fila),
      decoration: BoxDecoration(
        color: fondo,
        border: Border(
          left: BorderSide(color: borde, width: 3),
          bottom: ultima
              ? BorderSide.none
              : BorderSide(color: tema.alternate, width: .5),
        ),
      ),
      cells: [
        DataCell(
            TooltipSinBloquearScroll(
              message: 'Ver detalles · Ticket #${item.ticket ?? '—'}',
              child: Text(hora,
                  style: tema.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
            ),
            onTap: () => widget.abrirDetalles(item)),
        DataCell(Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              if (item.whatsappConfirmado == true ||
                  (item.solicitudOrigen == 'app' &&
                      item.data['confirmacion_aplica'] == true))
                _whatsApp(item),
              Expanded(
                  child: _enlace(
                nombreClienteVisible(item.clienteNombreCompleto),
                item.usuarioId == null
                    ? null
                    : () => widget.abrirCliente(item.usuarioId!),
              )),
            ]),
            _texto(item.solicitudCiudad ?? '—',
                estilo: tema.bodySmall.copyWith(color: tema.secondaryText)),
            MarcadoresFilaSolicitud(
              estado: marca,
              guardando: widget.marcadoresGuardando.contains(id),
              error: widget.erroresMarcador[id],
              onCambiar: (tipo) => widget.cambiarMarcador(id, tipo, marca),
            ),
          ],
        )),
        DataCell(_texto(item.servicioNombre ?? '—')),
        DataCell(_proveedorCelda(tema, fila)),
        for (final paso in PasoAgenda.values)
          _celdaPaso(tema, paso, fila, ahora, id),
      ],
    );
  }

  Widget _texto(String texto, {TextStyle? estilo}) => TooltipSinBloquearScroll(
        message: texto,
        child: Text(texto,
            maxLines: 2, overflow: TextOverflow.ellipsis, style: estilo),
      );

  Widget _enlace(String texto, VoidCallback? pulsar, {TextStyle? estilo}) {
    final contenido = _texto(texto, estilo: estilo);
    return pulsar == null
        ? contenido
        : Semantics(
            button: true,
            child: InkWell(
                onTap: pulsar,
                borderRadius: BorderRadius.circular(4),
                child: contenido),
          );
  }

  Widget _whatsApp(VwSolicitudesServiciosCompletaRow item) =>
      ValueListenableBuilder(
        valueListenable: widget.confirmaciones,
        builder: (context, actuales, _) {
          final id = item.solicitudId!;
          final confirmada = item.whatsappConfirmado == true ||
              actuales[id] == EstadoConfirmacionWhatsApp.confirmada;
          final guardando =
              actuales[id] == EstadoConfirmacionWhatsApp.guardando;
          return TooltipSinBloquearScroll(
            message: confirmada
                ? 'Confirmada por WhatsApp'
                : 'Confirmar por WhatsApp',
            child: InkWell(
              onTap: confirmada || guardando
                  ? null
                  : () => widget.confirmarWhatsApp(id),
              child: Padding(
                padding: const EdgeInsets.only(right: 6, top: 3, bottom: 3),
                child: guardando
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : TelefonoWhatsApp(confirmado: confirmada),
              ),
            ),
          );
        },
      );

  Widget _proveedorCelda(FlutterFlowTheme tema, FilaAgenda fila) {
    final item = fila.solicitud;
    final tieneProveedor = item.profesionalId != null;
    final nombre = tieneProveedor
        ? item.proveedorNombreCompleto ?? 'Proveedor'
        : 'Sin asignar';
    final enviando = widget.enviandoPerfiles.contains(item.solicitudId);
    final habilitado = fila.aceptada &&
        !fila.perfilEnviado &&
        const {'aceptadas', 'iniciadas', 'en camino', 'en proceso'}
            .contains(item.estadoSolicitud);
    final estilo = tema.bodyMedium.copyWith(
      color: fila.perfilEnviado
          ? tema.primary
          : !fila.aceptada
              ? tema.secondaryText
              : tema.primaryText,
      fontWeight: fila.perfilEnviado ? FontWeight.w700 : FontWeight.normal,
    );
    final cancelador = item.data['proveedor_cancelacion'] as String?;
    final canceladaEn = item.getField<DateTime>('cancelacion_proveedor_en');
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (habilitado)
          TooltipSinBloquearScroll(
            message:
                enviando ? 'Publicando perfil…' : 'Enviar perfil al cliente',
            child: InkWell(
              onTap: enviando ? null : () => widget.enviarPerfil(item),
              child: Text(nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: estilo.copyWith(decoration: TextDecoration.underline)),
            ),
          )
        else
          _texto(fila.perfilEnviado ? '$nombre ✓' : nombre, estilo: estilo),
        if (fila.pendiente && !tieneProveedor && cancelador != null)
          _texto(
              'Canceló $cancelador${canceladaEn == null ? '' : ' · ${horaBogotaAgenda(canceladaEn, incluirFecha: true)}'}',
              estilo: tema.bodySmall.copyWith(color: _naranja)),
      ],
    );
  }

  DataCell _celdaPaso(FlutterFlowTheme tema, PasoAgenda paso, FilaAgenda fila,
      DateTime ahora, String id) {
    final hora = fila.pasos[paso]?.hora;
    final String texto;
    final TextStyle estilo;
    if (paso == PasoAgenda.inicio &&
        fila.cumple(ContadorAgenda.sinIniciar, ahora)) {
      texto = 'No ha empezado';
      estilo = tema.bodyMedium
          .copyWith(color: _naranja, fontWeight: FontWeight.w700);
    } else if (hora == null) {
      texto = fila.faltaHoraHistorica(paso)
          ? (paso == PasoAgenda.aceptado && fila.aceptada
              ? 'Aceptado · sin hora registrada'
              : 'Sin hora registrada')
          : '—';
      estilo = tema.bodySmall.copyWith(color: tema.secondaryText);
    } else {
      final fecha =
          horaBogotaAgenda(hora, incluirFecha: diaBogota(hora) != _diaVisible);
      final retraso = paso == PasoAgenda.inicio && fila.minutosRetraso > 0;
      texto = retraso ? '$fecha +${fila.minutosRetraso}' : fecha;
      estilo = tema.bodyMedium.copyWith(
        color: retraso ? _naranja : tema.primary,
        fontWeight: retraso ? FontWeight.w700 : FontWeight.normal,
      );
    }
    final accion = hora == null ? 'Registrar hora' : 'Corregir hora';
    return DataCell(
      TooltipSinBloquearScroll(
        message: '$accion · ${paso.etiqueta} · $texto',
        child: Row(
          spacing: 6,
          children: [
            Flexible(
              child: Text(texto,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: estilo),
            ),
            Icon(Icons.edit_outlined, size: 14, color: tema.primary),
          ],
        ),
      ),
      onTap: () => _editarHora(id, paso),
    );
  }
}
