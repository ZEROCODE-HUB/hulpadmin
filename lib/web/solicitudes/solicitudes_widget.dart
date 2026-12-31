import '/flutter_flow/solicitud_status_helpers.dart';
import '/backend/exportar_solicitudes.dart';
import '/backend/agenda_solicitudes.dart';
import '/backend/marcadores_solicitud.dart';
import '/backend/pagos_manuales.dart';
import '/backend/solicitudes_transacciones.dart';
import '/backend/supabase/supabase.dart';
import '/components/crear_solicitud_widget.dart';
import '/components/detalle_solicitud_widget.dart';
import '/components/dropdown_solicitud_estado_widget.dart';
import '/components/edicion_solicitud_widget.dart';
import '/components/editar_cliente_modal.dart';
import '/components/notificacion2_widget.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import '/flutter_flow/dialog_helpers.dart';
import '/flutter_flow/solicitud_payment_helpers.dart';
import '/web/menu/menu_widget.dart';
import '/web/shared/admin_loading_skeleton.dart';
import '/web/shared/admin_page_spacing.dart';
import '/web/solicitudes/solicitudes_filter_bar.dart';
import '/web/solicitudes/solicitudes_filtros.dart';
import '/web/solicitudes/solicitudes_data_table.dart';
import '/web/solicitudes/menu_estado_solicitud.dart';
import '/web/solicitudes/solicitudes_loading_skeleton.dart';
import '/index.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '/backend/facturacion_solicitudes.dart';
import '/components/hulp_input_decoration.dart';
import 'package:google_fonts/google_fonts.dart';
import 'solicitudes_model.dart';
import 'agenda_dia_widget.dart';
import 'descargar_excel_button.dart';
export 'solicitudes_model.dart';

class SolicitudesWidget extends StatefulWidget {
  const SolicitudesWidget({
    super.key,
    this.estadoInicial,
    this.fechaInicioInicial,
    this.fechaFinInicial,
  });

  final String? estadoInicial;
  final String? fechaInicioInicial;
  final String? fechaFinInicial;

  static String routeName = 'Solicitudes';
  static String routePath = '/solicitudes';

  @override
  State<SolicitudesWidget> createState() => _SolicitudesWidgetState();
}

class _SolicitudesWidgetState extends State<SolicitudesWidget> {
  static const _recientesPrimero = 'Recientes primero';
  static const _ticketDescendente = 'Ticket descendente';
  static final _espaciosBusqueda = RegExp(r'\s+');

  late SolicitudesModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();

  RealtimeChannel? _canalSolicitudes;
  RealtimeChannel? _canalAgenda;
  final _cambiosAgenda = StreamController<String?>.broadcast();
  bool _agendaActiva = false;
  bool _agendaVisitada = false;
  Timer? _refrescoSolicitudes;
  Timer? _refrescoMarcadores;
  final _repositorioMarcadores = MarcadoresSolicitudRepository();
  final _marcadoresGuardando = <String>{};
  final _erroresMarcador = <String, String>{};
  Map<String, MarcadoresSolicitud> _marcadores = {};
  int _versionCargaMarcadores = 0;
  bool _marcadoresListos = false;
  bool _errorMarcadores = false;
  final Set<String> _paymentUpdatesInProgress = <String>{};
  final Set<String> _enviandoPerfiles = {};
  final _confirmacionesWhatsApp =
      ValueNotifier<Map<String, EstadoConfirmacionWhatsApp>>({});
  final _facturasGuardando = <String>{};
  bool _mostrarMasFiltros = false;
  String? _filtroPago;
  String? _filtroFacturacion;
  String? _filtroAsignacion;
  String? _filtroFe;
  String? _filtroOrigen;
  String? _filtroMarcador;

  Future<void> _desmarcarFactura(VwSolicitudesServiciosCompletaRow fila) async {
    final id = fila.solicitudId;
    final marca = fila.marcaFactura;
    if (id == null || marca == null || _facturasGuardando.contains(id)) return;

    var motivo = '';
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Desmarcar factura?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'La solicitud volverá a quedar pendiente de facturación.',
            ),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
              maxLength: 500,
              maxLines: 2,
              onChanged: (valor) => motivo = valor,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Desmarcar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmado != true) return;
    await _guardarFacturacion(id, marca: marca, motivo: motivo);
  }

  Future<void> _guardarFacturacion(
    String id, {
    String? marca,
    String motivo = '',
  }) async {
    if (_facturasGuardando.contains(id)) return;
    setState(() => _facturasGuardando.add(id));
    final error = marca == null
        ? 'No se pudo registrar la factura. Inténtalo de nuevo.'
        : 'No se pudo desmarcar la factura. Inténtalo de nuevo.';
    try {
      if (marca == null) {
        await registrarFactura(id);
      } else {
        await desmarcarFactura(id, facturadoEn: marca, motivo: motivo);
      }
      if (!mounted) return;
      setState(() => _model.containerSupabaseStream = null);
    } on FunctionException catch (e) {
      if (mounted) {
        final detalles = e.details;
        final mensaje = e.status == 409 && detalles is Map
            ? detalles['message']?.toString()
            : null;
        if (e.status == 409) {
          setState(() => _model.containerSupabaseStream = null);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mensaje ?? error)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error)),
        );
      }
    } finally {
      if (mounted) setState(() => _facturasGuardando.remove(id));
    }
  }

  static String? _trimOrNull(String? s) {
    if (s == null) return null;
    final t = s.trim();
    return t.isEmpty ? null : t;
  }

  /// Compara categorías/estados aunque difieran mayúsculas o tildes (p. ej. Plomería vs Plomeria).
  static String _normCompare(String? s) {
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

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime? _parseDateParameter(String? value) {
    final parsed = DateTime.tryParse(value ?? '');
    return parsed == null ? null : _dateOnly(parsed);
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => SolicitudesModel());
    _model.dropDownValue1 = widget.estadoInicial;
    _model.dateStart = _parseDateParameter(widget.fechaInicioInicial);
    _model.dateEnd = _parseDateParameter(widget.fechaFinInicial);
    _model.textController ??= TextEditingController();
    _model.textFieldFocusNode ??= FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));

    _canalSolicitudes = SupaFlow.client
        .channel('solicitudes-admin-${identityHashCode(this)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'solicitudes_servicio',
          callback: (cambio) {
            if (cambio.table == 'solicitudes_servicio') {
              _programarRecargaSolicitudes();
              _avisarAgenda((cambio.newRecord['id'] ?? cambio.oldRecord['id'])
                  as String?);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: MarcadoresSolicitudRepository.tabla,
          callback: _recibirMarcador,
        )
        .subscribe((estado, _) {
      if (estado == RealtimeSubscribeStatus.subscribed) {
        _programarRecargaSolicitudes();
        _programarRecargaMarcadores();
        _avisarAgenda();
      }
    });
    unawaited(_cargarMarcadores());
  }

  @override
  void dispose() {
    _refrescoSolicitudes?.cancel();
    _refrescoMarcadores?.cancel();
    if (_canalSolicitudes case final canal?) {
      unawaited(SupaFlow.client.removeChannel(canal));
    }
    if (_canalAgenda case final canal?) {
      unawaited(SupaFlow.client.removeChannel(canal));
    }
    unawaited(_cambiosAgenda.close());
    _confirmacionesWhatsApp.dispose();
    _model.dispose();
    super.dispose();
  }

  void _avisarAgenda([String? id]) {
    if (!_cambiosAgenda.isClosed) _cambiosAgenda.add(id);
  }

  void _suscribirAgenda() {
    _canalAgenda ??= SupaFlow.client
        .channel('agenda-solicitudes-admin',
            opts: const RealtimeChannelConfig(private: true))
        .onBroadcast(
          event: 'actualizar',
          callback: (datos) {
            _avisarAgenda((datos['payload'] as Map?)?['id'] as String?);
            _programarRecargaSolicitudes();
          },
        )
        .subscribe((estado, _) {
      if (estado == RealtimeSubscribeStatus.subscribed) _avisarAgenda();
    });
  }

  void _programarRecargaSolicitudes() {
    if (!mounted) return;
    _refrescoSolicitudes ??= Timer(const Duration(milliseconds: 150), () {
      _refrescoSolicitudes = null;
      if (!mounted) return;
      setState(() => _model.containerSupabaseStream = null);
    });
  }

  void _programarRecargaMarcadores() {
    if (!mounted) return;
    _refrescoMarcadores ??= Timer(const Duration(milliseconds: 150), () {
      _refrescoMarcadores = null;
      unawaited(_cargarMarcadores());
    });
  }

  void _recibirMarcador(PostgresChangePayload cambio) {
    if (!mounted || cambio.table != MarcadoresSolicitudRepository.tabla) return;
    final borrado = cambio.eventType == PostgresChangeEvent.delete;
    final fila = borrado ? cambio.oldRecord : cambio.newRecord;
    final id = fila['solicitud_id'];
    _avisarAgenda(id is String ? id : null);
    if (_marcadoresListos && id is String) {
      if (borrado) {
        ++_versionCargaMarcadores;
        setState(() => _marcadores.remove(id));
      } else if (fila['version'] is num) {
        _actualizarMarcador(id, MarcadoresSolicitud.fromJson(fila));
      }
    }
    _programarRecargaMarcadores();
  }

  void _actualizarMarcador(String id, MarcadoresSolicitud resultado) {
    final actual = _marcadores[id];
    if (actual != null && actual.version >= resultado.version) return;
    ++_versionCargaMarcadores;
    setState(() => _marcadores[id] = resultado);
  }

  Future<void> _cargarMarcadores() async {
    final carga = ++_versionCargaMarcadores;
    try {
      final resultado = await _repositorioMarcadores.listar();
      if (!mounted || carga != _versionCargaMarcadores) return;
      setState(() {
        _marcadores = resultado;
        _marcadoresListos = true;
        _errorMarcadores = false;
      });
    } catch (error) {
      if (!mounted || carga != _versionCargaMarcadores) return;
      if (error is PostgrestException && error.code == 'PGRST205') return;
      setState(() => _errorMarcadores = true);
    }
  }

  Future<void> _cambiarMarcador(String id, MarcadorSolicitud tipo,
      {MarcadoresSolicitud? estadoAgenda}) async {
    if (_marcadoresGuardando.contains(id)) return;
    final inicial =
        estadoAgenda ?? _marcadores[id] ?? const MarcadoresSolicitud();
    final activar = !inicial.activo(tipo);
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => _MotivoMarcadorDialog(tipo: tipo, activar: activar),
    );
    if (!mounted || motivo == null || _marcadoresGuardando.contains(id)) {
      return;
    }
    setState(() {
      _marcadoresGuardando.add(id);
      _erroresMarcador.remove(id);
    });
    try {
      final resultado = await _repositorioMarcadores.guardar(
        solicitudId: id,
        marcador: tipo,
        activo: activar,
        version: inicial.version,
        motivo: motivo.isEmpty ? null : motivo,
      );
      if (!mounted) return;
      _actualizarMarcador(id, resultado);
      _programarRecargaMarcadores();
      _avisarAgenda(id);
    } catch (error) {
      if (!mounted) return;
      final conflicto = error is FunctionException && error.status == 409;
      if (conflicto) {
        _programarRecargaMarcadores();
        _avisarAgenda(id);
      }
      setState(() {
        _erroresMarcador[id] = conflicto
            ? 'Los marcadores cambiaron. Revisa la fila y vuelve a intentar.'
            : 'No se pudo guardar el marcador. Intenta de nuevo.';
      });
    } finally {
      if (mounted) setState(() => _marcadoresGuardando.remove(id));
    }
  }

  // -- Filter logic -----------------------------------------------------------

  static String _normalizarBusqueda(String? texto) =>
      _normCompare(texto).replaceAll(_espaciosBusqueda, ' ');

  void _onSearchChanged(String _) {
    final paginator = _model.paginatedDataTableController.paginatorController;
    if (paginator.isAttached) paginator.goToFirstPage();
    setState(() => _agendaActiva = false);
  }

  List<VwSolicitudesServiciosCompletaRow> _applyFilters(
    List<VwSolicitudesServiciosCompletaRow> allData,
  ) {
    final estadoSel = _trimOrNull(_model.dropDownValue1);
    final servicioSel = _trimOrNull(_model.dropDownValue2);
    final ciudadSel = _trimOrNull(_model.dropDownValue3);
    final estadoKey = estadoSel != null ? _normCompare(estadoSel) : null;
    final servicioKey = servicioSel != null ? _normCompare(servicioSel) : null;
    final ciudadKey = ciudadSel != null ? _normCompare(ciudadSel) : null;

    Iterable<VwSolicitudesServiciosCompletaRow> result = allData;
    final busqueda = _normalizarBusqueda(_model.textController?.text);
    if (busqueda.isNotEmpty) {
      final ticket = busqueda.startsWith('#')
          ? busqueda.substring(1).trimLeft()
          : busqueda;
      result = result.where(
        (row) =>
            _normalizarBusqueda(row.clienteNombreCompleto).contains(busqueda) ||
            _normalizarBusqueda(row.proveedorNombreCompleto)
                .contains(busqueda) ||
            (ticket.isNotEmpty &&
                (row.ticket?.toString().contains(ticket) ?? false)),
      );
    }
    if (estadoKey != null) {
      result = result.where(
        (e) =>
            _normCompare(estadoSolicitudParaFiltro(e.estadoOperativo)) ==
            estadoKey,
      );
    }
    if (servicioKey != null) {
      result = result.where(
        (e) => _normCompare(e.servicioNombre) == servicioKey,
      );
    }
    if (ciudadKey != null) {
      result = result.where(
        (e) => _normCompare(e.solicitudCiudad) == ciudadKey,
      );
    }

    result = result.where((row) => cumpleFiltrosSolicitud(
          row,
          pago: _filtroPago,
          facturacion: _filtroFacturacion,
          fe: _filtroFe,
          origen: _filtroOrigen,
          asignacion: _filtroAsignacion,
          facturada: row.marcaFactura != null,
          confirmacionReciente:
              _confirmacionesWhatsApp.value[row.solicitudId] ==
                  EstadoConfirmacionWhatsApp.confirmada,
        ));
    if (_filtroMarcador != null) {
      result = result.where((row) =>
          (_marcadores[row.solicitudId] ?? const MarcadoresSolicitud())
              .cumpleFiltro(_filtroMarcador));
    }
    var list = result.toList();

    if (_model.dateStart != null && _model.dateEnd != null) {
      final rangeStart = _dateOnly(_model.dateStart!);
      final rangeEnd = _dateOnly(_model.dateEnd!);
      list = list.where((row) {
        if (row.fecha == null) return false;
        final d = _dateOnly(row.fecha!);
        return !d.isBefore(rangeStart) && !d.isAfter(rangeEnd);
      }).toList();
    }

    final orden = _model.dropDownOrdenValue ?? _ticketDescendente;
    if (orden == 'Ticket ascendente' || orden == _ticketDescendente) {
      final ticketsDescendente = orden == _ticketDescendente;
      final withTicket = list.where((e) => e.ticket != null).toList();
      final sinTicket = list.where((e) => e.ticket == null).toList();
      final sorted = withTicket
          .sortedList(keyOf: (e) => e.ticket!, desc: ticketsDescendente)
          .toList();
      return [...sorted, ...sinTicket];
    }

    final desc = orden != 'Antiguos primero';
    final withFecha = list.where((e) => e.fecha != null).toList();
    final sinFecha = list.where((e) => e.fecha == null).toList();
    final sorted =
        withFecha.sortedList(keyOf: (e) => e.fecha!, desc: desc).toList();
    return [...sorted, ...sinFecha];
  }

  // -- Action handlers --------------------------------------------------------

  void _onStatusTap(BuildContext anchorContext,
      VwSolicitudesServiciosCompletaRow item, int index) {
    mostrarMenuEstadoSolicitud(
      anchorContext: anchorContext,
      builder: (dialogContext) {
        final menuRoute = ModalRoute.of(dialogContext);
        final menuNavigator = Navigator.of(dialogContext);
        return Material(
          color: Colors.transparent,
          child: GestureDetector(
            onTap: () {
              FocusScope.of(dialogContext).unfocus();
              FocusManager.instance.primaryFocus?.unfocus();
            },
            child: DropdownSolicitudEstadoWidget(
              estadoActual: item.estadoSolicitud!,
              estadoVisible: item.estadoOperativo,
              index: index,
              solicitudId: item.solicitudId!,
              userid: item.clienteIdUsuario?.toString(),
              actionnavegacion: () async {
                if (menuNavigator.mounted && menuRoute?.isCurrent == true) {
                  menuNavigator.pop();
                }
                _refrescarClientes();
              },
            ),
          ),
        );
      },
    );
  }

  void _onDelete(BuildContext context, VwSolicitudesServiciosCompletaRow item) {
    final solicitudId = item.solicitudId;
    if (solicitudId == null) return;

    showCenteredDialog(
      context,
      Notificacion2Widget(
        titulo: 'Solicitudes',
        texto: '¿Estás seguro de eliminar la solicitud?',
        boton: 'Aceptar',
        succes: false,
        action: () async {
          const restriccionesFinancieras = [
            'recibos_solicitud_id_fkey',
            'transacciones_solicitud_id_fkey',
          ];
          var exito = true;
          var mensaje = 'Solicitud eliminada exitosamente';
          try {
            await SolicitudesServicioTable().delete(
              matchingRows: (rows) => rows.eq('id', solicitudId),
            );
          } on PostgrestException catch (error) {
            exito = false;
            mensaje = switch (error.code) {
              'PT409' => error.message,
              '23503'
                  when restriccionesFinancieras.any(error.message.contains) =>
                'No puedes eliminar la solicitud porque tiene recibos o transacciones asociados.',
              '23503' =>
                'No puedes eliminar la solicitud porque tiene registros vinculados.',
              _ => 'No se pudo eliminar la solicitud. Inténtalo de nuevo.',
            };
          } catch (_) {
            exito = false;
            mensaje = 'No se pudo eliminar la solicitud. Inténtalo de nuevo.';
          }
          if (!context.mounted) return;
          showCenteredDialog(
            context,
            Notificacion2Widget(
              titulo: 'Solicitudes',
              texto: mensaje,
              boton: 'Aceptar',
              succes: exito,
              action: exito
                  ? () async {
                      navigateWithFade(context, SolicitudesWidget.routeName);
                    }
                  : null,
            ),
          );
        },
      ),
    );
  }

  Future<void> _onViewDetails(
      BuildContext context, VwSolicitudesServiciosCompletaRow item) async {
    _suscribirAgenda();
    await showCenteredDialog(
      context,
      DetalleSolicitudWidget(
        solicitudId: item.solicitudId!,
        cambios: _cambiosAgenda.stream,
        onEditar: () async {
          Navigator.of(context).pop();
          if (!context.mounted) return;
          await _onEdit(context, item);
        },
      ),
    );
  }

  Future<void> _onEdit(
      BuildContext context, VwSolicitudesServiciosCompletaRow item) async {
    var cambiado = false;
    await showCenteredDialog(
      context,
      EdicionSolicitudWidget(
        solicitudId: item.solicitudId!,
        onCambio: () => cambiado = true,
      ),
    );
    if (cambiado) _refrescarClientes();
  }

  void _refrescarClientes() {
    if (!mounted) return;
    safeSetState(() => _model.containerSupabaseStream = null);
    _avisarAgenda();
  }

  Future<void> _abrirClienteAgenda(String id) async {
    try {
      final perfiles = await UsuariosTable().querySingleRow(
        queryFn: (q) => q.eqOrNull('id', id),
      );
      if (!mounted) return;
      final perfil = perfiles.firstOrNull;
      if (perfil == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cliente no encontrado.')),
        );
        return;
      }
      final cambio = await showMapSafeDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => EditarClienteModal(perfil: perfil),
      );
      if (cambio == true) _refrescarClientes();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo cargar el perfil.')),
        );
      }
    }
  }

  Future<void> _onMarkPaymentReceived(
    BuildContext context,
    VwSolicitudesServiciosCompletaRow item,
  ) async {
    final solicitudId = item.solicitudId;
    if (solicitudId == null ||
        solicitudId.isEmpty ||
        !isPaymentPending(item.estadoPago) ||
        _paymentUpdatesInProgress.contains(solicitudId)) {
      return;
    }

    safeSetState(() => _paymentUpdatesInProgress.add(solicitudId));
    try {
      await registrarPagoRecibidoQr(solicitudId);

      if (!mounted) return;
      _refrescarClientes();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pago marcado como recibido.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo actualizar el estado del pago.'),
        ),
      );
    } finally {
      if (mounted) {
        safeSetState(() => _paymentUpdatesInProgress.remove(solicitudId));
      }
    }
  }

  Future<String?> _pedirMotivoCorreccionPagoQr(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    var motivo = '';
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Corregir pago QR'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Confirma que quieres corregir el registro del pago QR.',
              ),
              const SizedBox(height: 16.0),
              TextFormField(
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                onChanged: (value) => motivo = value,
                decoration: const InputDecoration(
                  labelText: 'Motivo de la corrección (opcional)',
                  hintText: 'Por ejemplo: se marcó por error',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final motivoIngresado = value?.trim() ?? '';
                  if (motivoIngresado.isNotEmpty &&
                      motivoIngresado.length < 3) {
                    return 'Escribe un motivo de al menos 3 caracteres.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, motivo.trim());
              }
            },
            child: const Text('Corregir pago'),
          ),
        ],
      ),
    );
  }

  Future<void> _onUndoPaymentReceivedQr(
    VwSolicitudesServiciosCompletaRow item,
  ) async {
    final solicitudId = item.solicitudId;
    if (solicitudId == null ||
        solicitudId.isEmpty ||
        !isPaymentReceived(item.estadoPago) ||
        item.pagoQrRegistrado != true ||
        _paymentUpdatesInProgress.contains(solicitudId)) {
      return;
    }

    final motivo = await _pedirMotivoCorreccionPagoQr(context);
    if (motivo == null || !mounted) return;

    safeSetState(() => _paymentUpdatesInProgress.add(solicitudId));
    try {
      await anularPagoRecibidoQr(solicitudId, motivo: motivo);

      if (!mounted) return;
      _refrescarClientes();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Corrección del pago QR registrada.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo corregir el pago. Actualiza la solicitud e inténtalo de nuevo.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        safeSetState(() => _paymentUpdatesInProgress.remove(solicitudId));
      }
    }
  }

  Future<void> _confirmarWhatsApp(String solicitudId) async {
    if (_confirmacionesWhatsApp.value.containsKey(solicitudId)) return;
    _confirmacionesWhatsApp.value = {
      ..._confirmacionesWhatsApp.value,
      solicitudId: EstadoConfirmacionWhatsApp.guardando,
    };
    try {
      await SupaFlow.client.functions.invoke('solicitudes-finanzas', body: {
        'accion': 'confirmar_whatsapp',
        'id': solicitudId,
      });
      if (!mounted) return;
      _confirmacionesWhatsApp.value = {
        ..._confirmacionesWhatsApp.value,
        solicitudId: EstadoConfirmacionWhatsApp.confirmada,
      };
      _programarRecargaSolicitudes();
      _avisarAgenda(solicitudId);
    } catch (_) {
      if (!mounted) return;
      _confirmacionesWhatsApp.value = {..._confirmacionesWhatsApp.value}
        ..remove(solicitudId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo confirmar por WhatsApp.')),
      );
    }
  }

  Future<void> _enviarPerfil(VwSolicitudesServiciosCompletaRow item) async {
    final solicitudId = item.solicitudId;
    final profesionalId = item.profesionalId;
    if (solicitudId == null ||
        profesionalId == null ||
        _enviandoPerfiles.contains(solicitudId)) {
      return;
    }

    setState(() => _enviandoPerfiles.add(solicitudId));
    String mensaje;
    try {
      await SupaFlow.client.functions.invoke('solicitudes-finanzas', body: {
        'accion': 'perfil_sprint4',
        'id': solicitudId,
        'publicacion_id': item.getField<String>('publicacion_id'),
        'profesional_id': profesionalId,
      });
      mensaje = 'Perfil enviado al cliente.';
    } on FunctionException catch (error) {
      mensaje = error.status == 409
          ? 'La asignación cambió. Revisa el proveedor de la solicitud.'
          : 'No se pudo enviar el perfil. Intenta nuevamente.';
    } catch (_) {
      mensaje = 'No se pudo enviar el perfil. Intenta nuevamente.';
    }
    if (!mounted) return;
    setState(() {
      _enviandoPerfiles.remove(solicitudId);
      _model.containerSupabaseStream = null;
    });
    _avisarAgenda(solicitudId);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  // -- Build ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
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
                  child: Column(children: [
                    _buildHeaderBar(context),
                    Expanded(
                        child: IndexedStack(
                      index: _agendaActiva ? 1 : 0,
                      sizing: StackFit.expand,
                      children: [
                        _buildDataPipeline(),
                        if (_agendaVisitada)
                          AgendaDiaWidget(
                            activa: _agendaActiva,
                            cambios: _cambiosAgenda.stream,
                            onHoraGuardada: (id) {
                              _avisarAgenda(id);
                              _programarRecargaSolicitudes();
                            },
                            encabezado: (descarga) => Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!MenuWidget.breadcrumbEnBarraSuperior(
                                    context))
                                  _buildBreadcrumb(context),
                                _buildTitleRow(context,
                                    descarga: descarga, agenda: true),
                                _buildPestanas(),
                              ],
                            ),
                            abrirDetalles: (item) =>
                                _onViewDetails(context, item),
                            abrirCliente: _abrirClienteAgenda,
                            enviarPerfil: _enviarPerfil,
                            enviandoPerfiles: _enviandoPerfiles,
                            confirmarWhatsApp: _confirmarWhatsApp,
                            confirmaciones: _confirmacionesWhatsApp,
                            cambiarMarcador: (id, tipo, estado) =>
                                _cambiarMarcador(id, tipo,
                                    estadoAgenda: estado),
                            marcadoresGuardando: _marcadoresGuardando,
                            erroresMarcador: _erroresMarcador,
                          )
                        else
                          const SizedBox.shrink(),
                      ],
                    )),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<List<VwSolicitudesServiciosCompletaRow>>
      _leerSolicitudesPaginadas() async {
    const bloque = 500;
    final solicitudes = <String, VwSolicitudesServiciosCompletaRow>{};
    for (var desde = 0;; desde += bloque) {
      final filas = await SupaFlow.client
          .from('vw_solicitudes_servicios_completa')
          .select()
          .order('solicitud_id')
          .order('subcategoria_id')
          .order('categoria_id')
          .range(desde, desde + bloque - 1);
      final ids =
          filas.map((fila) => fila['solicitud_id']).whereType<String>().toSet();
      if (ids.isNotEmpty) {
        try {
          final horas = await const AgendaSolicitudesRepository()
              .leerAceptaciones(ids.toList());
          for (final fila in filas) {
            fila['agenda_aceptacion_en'] = horas[fila['solicitud_id']];
          }
        } catch (_) {
          // La lista sigue disponible si falla esta información complementaria.
        }
      }
      for (final fila in filas) {
        solicitudes.putIfAbsent(fila['solicitud_id'] as String,
            () => VwSolicitudesServiciosCompletaRow(fila));
      }
      if (filas.length < bloque) {
        final resultado = solicitudes.values.toList();
        await _adjuntarEstadosTransaccion(resultado);
        return resultado;
      }
    }
  }

  Future<void> _adjuntarEstadosTransaccion(
    List<VwSolicitudesServiciosCompletaRow> solicitudes,
  ) async {
    final ids = solicitudes
        .map((solicitud) => solicitud.solicitudId)
        .whereType<String>()
        .toSet();
    if (ids.isEmpty) return;

    try {
      final transacciones =
          await const SolicitudesTransaccionesRepository().leerUltimas(ids);
      for (final solicitud in solicitudes) {
        final id = solicitud.solicitudId;
        final transaccion = id == null ? null : transacciones[id];
        solicitud.data['transaccion_proveedor_pago'] = transaccion?.proveedor;
        solicitud.data['transaccion_metodo_pago'] = transaccion?.metodo;
        solicitud.data['estado_transaccion_pasarela'] = transaccion?.estado;
      }
    } catch (_) {
      // El estado general del pago sigue visible si falla esta consulta opcional.
    }
  }

  Widget _buildDataPipeline() {
    return StreamBuilder<List<VwSolicitudesServiciosCompletaRow>>(
      stream: _model.containerSupabaseStream ??=
          Stream.fromFuture(_leerSolicitudesPaginadas()),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          if (snapshot.hasError) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildPestanas(),
                ),
                Expanded(child: _buildLoadError()),
              ],
            );
          }
          return SolicitudesLoadingSkeleton(
            showFinancials: false,
            tabs: _buildPestanas(),
          );
        }
        return _buildPageContent(
          context,
          allData: snapshot.data!,
          facturacionLista: snapshot.connectionState == ConnectionState.done,
        );
      },
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined,
                color: FlutterFlowTheme.of(context).secondaryText, size: 36),
            const SizedBox(height: 12),
            const Text('No se pudieron cargar las solicitudes.',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: FlutterFlowTheme.of(context).primary),
              onPressed: () =>
                  setState(() => _model.containerSupabaseStream = null),
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageContent(
    BuildContext context, {
    required List<VwSolicitudesServiciosCompletaRow> allData,
    required bool facturacionLista,
  }) {
    final solicitudesDatos = _applyFilters(allData);
    final tabla = SolicitudesDataTable(
      data: solicitudesDatos,
      controller: _model.paginatedDataTableController,
      onStatusTap: (anchorContext, item, index) =>
          _onStatusTap(anchorContext, item, index),
      onDelete: (item) => _onDelete(context, item),
      onViewDetails: (item) => _onViewDetails(context, item),
      onEdit: (item) => _onEdit(context, item),
      onMarkPaymentReceived: (item) => _onMarkPaymentReceived(context, item),
      onUndoPaymentReceivedQr: _onUndoPaymentReceivedQr,
      updatingPaymentIds: _paymentUpdatesInProgress,
      onEnviarPerfil: _enviarPerfil,
      enviandoPerfiles: _enviandoPerfiles,
      confirmacionesWhatsApp: _confirmacionesWhatsApp,
      onConfirmarWhatsApp: _confirmarWhatsApp,
      facturasGuardando: _facturasGuardando,
      onFacturar: facturacionLista ? _guardarFacturacion : null,
      onDesmarcarFactura: facturacionLista ? _desmarcarFactura : null,
      marcadores: _marcadores,
      marcadoresGuardando: _marcadoresGuardando,
      erroresMarcador: _erroresMarcador,
      onCambiarMarcador: _marcadoresListos ? _cambiarMarcador : null,
      // Se oculta el resumen financiero. La tabla conserva su contador de
      // solicitudes cuando este widget es null.
      resumenFinanciero: null,
    );

    return LayoutBuilder(builder: (context, viewport) {
      final horizontal = AdminPageSpacing.horizontalForWidth(viewport.maxWidth);
      return CustomScrollView(slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 0),
          sliver: SliverList.list(children: [
            if (!MenuWidget.breadcrumbEnBarraSuperior(context))
              _buildBreadcrumb(context),
            _buildTitleRow(
              context,
              descarga: DescargarExcelButton(
                cantidad: solicitudesDatos.length,
                descargar: () => const SolicitudesExcelRepository()
                    .descargarSolicitudes(solicitudesDatos),
              ),
            ),
            _buildPestanas(),
            Padding(
              padding:
                  const EdgeInsetsDirectional.fromSTEB(0.0, 24.0, 0.0, 0.0),
              child: SolicitudesFilterBar(
                estadoOptions: _getEstadoOptions(allData),
                servicioOptions: _getServicioOptions(allData),
                ciudadOptions: _getCiudadOptions(allData),
                dropDownValue1: _model.dropDownValue1,
                dropDownValue2: _model.dropDownValue2,
                dropDownValue3: _model.dropDownValue3,
                dateStart: _model.dateStart,
                dateEnd: _model.dateEnd,
                resultCount: solicitudesDatos.length,
                mostrarMas: _mostrarMasFiltros,
                onMostrarMas: () =>
                    setState(() => _mostrarMasFiltros = !_mostrarMasFiltros),
                pago: _filtroPago,
                facturacion: _filtroFacturacion,
                fe: _filtroFe,
                origen: _filtroOrigen,
                marcador: _filtroMarcador,
                asignacion: _filtroAsignacion,
                onAsignacionChanged: (value) =>
                    setState(() => _filtroAsignacion = value),
                onMarcadorChanged: _marcadoresListos
                    ? (value) => setState(() => _filtroMarcador = value)
                    : null,
                onPagoChanged: (value) => setState(() => _filtroPago = value),
                onFacturacionChanged: (value) =>
                    setState(() => _filtroFacturacion = value),
                onFeChanged: (value) => setState(() => _filtroFe = value),
                onOrigenChanged: (value) =>
                    setState(() => _filtroOrigen = value),
                onEstadoChanged: (val) =>
                    safeSetState(() => _model.dropDownValue1 = val),
                onServicioChanged: (val) =>
                    safeSetState(() => _model.dropDownValue2 = val),
                onCiudadChanged: (val) =>
                    safeSetState(() => _model.dropDownValue3 = val),
                onDateRangeSelected: (start, end) => safeSetState(() {
                  _model.dateStart = start;
                  _model.dateEnd = end;
                  _model.datePicked = start;
                }),
                onDateReset: () => safeSetState(() {
                  _model.dateStart = null;
                  _model.dateEnd = null;
                  _model.datePicked = null;
                }),
                onLimpiarTodos: () => safeSetState(() {
                  _model.dropDownValue1 = null;
                  _model.dropDownValue2 = null;
                  _model.dropDownValue3 = null;
                  _model.dateStart = null;
                  _model.dateEnd = null;
                  _model.datePicked = null;
                  _filtroPago = null;
                  _filtroFacturacion = null;
                  _filtroFe = null;
                  _filtroOrigen = null;
                  _filtroMarcador = null;
                  _filtroAsignacion = null;
                }),
              ),
            ),
            if (_errorMarcadores)
              Row(children: [
                const Flexible(
                    child: Text('No se pudieron actualizar los marcadores.')),
                TextButton(
                  onPressed: _cargarMarcadores,
                  child: const Text('Reintentar marcadores'),
                ),
              ]),
          ]),
        ),
        /*
        SliverPadding(
          padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 10),
          sliver: SliverToBoxAdapter(
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  const Icon(Icons.receipt_long_outlined, size: 18),
                  Expanded(
                      child: Text(
                          'Ticket verde: facturada · FE: factura personalizada',
                          style: FlutterFlowTheme.of(context).bodySmall)),
                ]),
          ),
        ),
        */
        SliverPadding(
          padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 8),
          sliver: SliverLayoutBuilder(builder: (context, constraints) {
            final height = (constraints.viewportMainAxisExtent -
                    constraints.precedingScrollExtent -
                    8)
                .clamp(360.0, double.infinity);
            return SliverToBoxAdapter(
                child: SizedBox(
              height: height,
              child: tabla,
            ));
          }),
        ),
      ]);
    });
  }

  // -- Helper methods ---------------------------------------------------------

  List<String> _getEstadoOptions(
    List<VwSolicitudesServiciosCompletaRow> allData,
  ) {
    // REQ-006 v1.1.0: el estado 'entrantes' (etiqueta "Pendientes") SÍ se
    // ofrece ahora como opción de filtro. Solo se mantiene oculta la variante
    // cruda heredada 'pendiente' para no duplicar la opción.
    const ocultosEnFiltro = ['pendiente'];
    bool esOculto(String? o) =>
        ocultosEnFiltro.any((x) => _normCompare(o) == _normCompare(x));

    var list = allData
        .map((e) => estadoSolicitudParaFiltro(e.estadoOperativo))
        .withoutNulls
        .where((o) => !esOculto(o))
        .toSet()
        .toList();
    final cur = _trimOrNull(_model.dropDownValue1);
    if (cur != null &&
        !esOculto(cur) &&
        !list.any((o) => _normCompare(o) == _normCompare(cur))) {
      list = [...list, cur];
    }
    list.sort((a, b) => _normCompare(a).compareTo(_normCompare(b)));
    return list;
  }

  List<String> _getServicioOptions(
    List<VwSolicitudesServiciosCompletaRow> allData,
  ) {
    var list = allData
        .map((e) => _trimOrNull(e.servicioNombre))
        .whereType<String>()
        .toSet()
        .toList();
    final cur = _trimOrNull(_model.dropDownValue2);
    if (cur != null && !list.any((o) => _normCompare(o) == _normCompare(cur))) {
      list = [...list, cur];
    }
    list.sort((a, b) => _normCompare(a).compareTo(_normCompare(b)));
    return list;
  }

  List<String> _getCiudadOptions(
    List<VwSolicitudesServiciosCompletaRow> allData,
  ) {
    var list = allData
        .map((row) => _trimOrNull(row.solicitudCiudad))
        .whereType<String>()
        .toSet()
        .toList();
    final cur = _trimOrNull(_model.dropDownValue3);
    if (cur != null && !list.any((o) => _normCompare(o) == _normCompare(cur))) {
      list = [...list, cur];
    }
    list.sort((a, b) => _normCompare(a).compareTo(_normCompare(b)));
    return list;
  }

  // -- Sub-widgets ------------------------------------------------------------

  Widget _buildHeaderBar(BuildContext context) {
    final horizontal = AdminPageSpacing.headerHorizontal(context);
    return Container(
      width: MediaQuery.sizeOf(context).width * 1.0,
      height: 72.0,
      decoration: BoxDecoration(
        color: const Color(0xFFEEECE8),
        border: Border.all(color: const Color(0xFFD9C19C), width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (MenuWidget.breadcrumbEnBarraSuperior(context)) ...[
            Padding(
              padding: EdgeInsetsDirectional.only(start: 24.0),
              child: _buildBreadcrumb(context),
            ),
          ],
          Expanded(
              child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                        horizontal, 0.0, 12.0, 0.0),
                    child: AdminHeaderSearchWidth(
                      child: TextFormField(
                        controller: _model.textController,
                        focusNode: _model.textFieldFocusNode,
                        onChanged: _onSearchChanged,
                        autofocus: false,
                        obscureText: false,
                        decoration: decorarInputHulp(
                            context,
                            InputDecoration(
                              isDense: true,
                              hintText: 'Ticket, cliente o proveedor',
                              hintStyle: FlutterFlowTheme.of(context)
                                  .labelMedium
                                  .override(
                                    font: GoogleFonts.inter(),
                                    color:
                                        FlutterFlowTheme.of(context).secondary,
                                    fontSize: 16.0,
                                    letterSpacing: 0.0,
                                  ),
                              enabledBorder: OutlineInputBorder(
                                borderSide: const BorderSide(
                                    color: Color(0xFF8A8A8A), width: 0.5),
                                borderRadius: BorderRadius.circular(8.0),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: const BorderSide(
                                    color: Color(0x00000000), width: 0.5),
                                borderRadius: BorderRadius.circular(8.0),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                    color: FlutterFlowTheme.of(context).error,
                                    width: 0.5),
                                borderRadius: BorderRadius.circular(8.0),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                    color: FlutterFlowTheme.of(context).error,
                                    width: 0.5),
                                borderRadius: BorderRadius.circular(8.0),
                              ),
                              filled: true,
                              fillColor: FlutterFlowTheme.of(context)
                                  .secondaryBackground,
                            ),
                            busqueda: true),
                        style: FlutterFlowTheme.of(context).bodyMedium.override(
                              font: GoogleFonts.inter(),
                              letterSpacing: 0.0,
                            ),
                        cursorColor: FlutterFlowTheme.of(context).primaryText,
                        validator:
                            _model.textControllerValidator.asValidator(context),
                      ),
                    ),
                  ))),
          Padding(
            padding:
                EdgeInsetsDirectional.fromSTEB(16.0, 12.0, horizontal, 12.0),
            child: Icon(
              Icons.notifications_none,
              color: FlutterFlowTheme.of(context).accent3,
              size: 24.0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumb(BuildContext context) {
    final crumbStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(
              fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
          color: const Color(0xFF5E252B),
          fontSize: 16.0,
          letterSpacing: 0.0,
          fontWeight: FontWeight.w500,
          fontStyle: FontStyle.italic,
        );

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 8,
      children: [
        InkWell(
          splashColor: Colors.transparent,
          onTap: () => navigateWithFade(context, DashboardWidget.routeName),
          child: Text('Inicio', style: crumbStyle),
        ),
        const Padding(
          padding: EdgeInsetsDirectional.fromSTEB(8.0, 0.0, 4.0, 0.0),
          child:
              Icon(Icons.chevron_right, color: Color(0xFF5E252B), size: 24.0),
        ),
        InkWell(
          splashColor: Colors.transparent,
          onTap: () => navigateWithFade(context, SolicitudesWidget.routeName),
          child: Text('Solicitudes', style: crumbStyle),
        ),
      ],
    );
  }

  Widget _buildTitleRow(BuildContext context,
      {required Widget descarga, bool agenda = false}) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0.0, 16.0, 0.0, 0.0),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Text(
            'Solicitudes',
            style: FlutterFlowTheme.of(context).bodyMedium.override(
                  font: GoogleFonts.inter(fontWeight: FontWeight.bold),
                  color: FlutterFlowTheme.of(context).primary,
                  fontSize: 28.0,
                  letterSpacing: 0.0,
                  fontWeight: FontWeight.bold,
                ),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!agenda)
                FlutterFlowDropDown<String>(
                  controller: _model.dropDownOrdenValueController ??=
                      FormFieldController<String>(
                    _model.dropDownOrdenValue ??= _ticketDescendente,
                  ),
                  options: const [
                    _recientesPrimero,
                    'Antiguos primero',
                    'Ticket ascendente',
                    _ticketDescendente,
                  ],
                  onChanged: (val) =>
                      safeSetState(() => _model.dropDownOrdenValue = val),
                  width: 200.0,
                  height: 40.0,
                  textStyle: FlutterFlowTheme.of(context).bodyMedium.override(
                        font: GoogleFonts.inter(),
                        letterSpacing: 0.0,
                      ),
                  hintText: 'Ordenar',
                  icon: Icon(Icons.keyboard_arrow_down_rounded,
                      color: FlutterFlowTheme.of(context).secondaryText,
                      size: 24.0),
                  fillColor: FlutterFlowTheme.of(context).secondaryBackground,
                  elevation: 2.0,
                  borderColor: Colors.transparent,
                  borderWidth: 0.0,
                  borderRadius: 8.0,
                  margin: const EdgeInsetsDirectional.fromSTEB(
                      12.0, 0.0, 12.0, 0.0),
                  hidesUnderline: true,
                  isOverButton: false,
                  isSearchable: false,
                  isMultiSelect: false,
                ),
              descarga,
              Builder(
                builder: (context) => FFButtonWidget(
                  onPressed: () async {
                    await showCenteredDialog(context, CrearSolicitudWidget());
                    if (mounted) _refrescarClientes();
                  },
                  text: '+ Nueva solicitud',
                  options: FFButtonOptions(
                    height: 40.0,
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        16.0, 0.0, 16.0, 0.0),
                    iconPadding: const EdgeInsetsDirectional.fromSTEB(
                        0.0, 0.0, 0.0, 0.0),
                    color: FlutterFlowTheme.of(context).primary,
                    textStyle: FlutterFlowTheme.of(context).titleSmall.override(
                          fontSize: 16.0,
                          font: GoogleFonts.interTight(),
                          color: Colors.white,
                          letterSpacing: 0.0,
                        ),
                    elevation: 0.0,
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPestanas() {
    final tema = FlutterFlowTheme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tema.alternate))),
      child: Wrap(children: [
        for (final (agenda, texto) in [
          (false, 'Todas las solicitudes'),
          (true, 'Agenda del día')
        ])
          Semantics(
            selected: agenda == _agendaActiva,
            child: Container(
              decoration: BoxDecoration(
                  border: Border(
                      bottom: BorderSide(
                width: 3,
                color:
                    agenda == _agendaActiva ? tema.primary : Colors.transparent,
              ))),
              child: TextButton(
                onPressed: () {
                  if (agenda == _agendaActiva) return;
                  if (agenda) _suscribirAgenda();
                  setState(() {
                    _agendaActiva = agenda;
                    _agendaVisitada = _agendaVisitada || agenda;
                  });
                },
                style: TextButton.styleFrom(
                  shape: const RoundedRectangleBorder(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  foregroundColor:
                      agenda == _agendaActiva ? tema.primary : tema.primaryText,
                  textStyle: tema.bodyMedium.copyWith(
                      fontWeight: agenda == _agendaActiva
                          ? FontWeight.w700
                          : FontWeight.w500),
                ),
                child: Text(texto),
              ),
            ),
          ),
      ]),
    );
  }
}

class _MotivoMarcadorDialog extends StatefulWidget {
  const _MotivoMarcadorDialog({required this.tipo, required this.activar});

  final MarcadorSolicitud tipo;
  final bool activar;

  @override
  State<_MotivoMarcadorDialog> createState() => _MotivoMarcadorDialogState();
}

class _MotivoMarcadorDialogState extends State<_MotivoMarcadorDialog> {
  String _motivo = '';

  @override
  Widget build(BuildContext context) {
    final accion = widget.activar ? 'Activar' : 'Retirar';
    return AlertDialog(
      title: Text('$accion ${widget.tipo.etiqueta}'),
      content: SizedBox(
        width: 360,
        child: TextField(
          autofocus: true,
          maxLength: 500,
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Motivo (opcional)',
          ),
          onChanged: (texto) => _motivo = texto,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _motivo.trim()),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
