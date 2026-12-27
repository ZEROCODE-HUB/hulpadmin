import '/flutter_flow/solicitud_status_helpers.dart';
import 'solicitud_finanzas_form.dart';
import 'solicitud_responsive_fields.dart';
import '/components/buscador_cliente_direcciones.dart';
import '/backend/direcciones_cliente.dart';
import '/backend/quick_add_cliente.dart';
import '/components/agregar_direccion_cliente_widget.dart';
import '/components/aviso_cruce_asignacion.dart';
import '/backend/agenda_solicitudes.dart';
import '/backend/solicitudes_lotes.dart';
import '/components/direcciones_cliente_selector.dart';
import '/auth/supabase_auth/auth_util.dart';
import '/backend/schema/structs/index.dart';
import '/backend/supabase/supabase.dart';
import '/backend/supabase/profesionales_query.dart';
import '/components/item_widget.dart';
import '/components/fecha_hora_solicitud_widget.dart';
import '/components/historial_solicitudes_dialog.dart';
import '/components/hulp_modal_actions.dart';
import '/components/modal_con_encabezado_fijo.dart';
import '/components/hulp_numeric_input.dart';
import '/components/searchable_dropdown_widget.dart';
import '/components/selector_ubicacion_widget.dart';
import '/components/texto_copiable.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/dialog_helpers.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import '/flutter_flow/ubicacion_helpers.dart';
import 'dart:async';
import 'dart:ui';
import '/flutter_flow/custom_functions.dart' as functions;
import '/index.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '/components/hulp_input_decoration.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'crear_solicitud_model.dart';
export 'crear_solicitud_model.dart';

part 'crear_solicitud_chat.dart';
part 'crear_solicitud_mensajes.dart';

class CrearSolicitudWidget extends StatefulWidget {
  const CrearSolicitudWidget({super.key});

  @override
  State<CrearSolicitudWidget> createState() => _CrearSolicitudDialogState();
}

class _CrearSolicitudDialogState extends State<CrearSolicitudWidget> {
  Key _formularioKey = UniqueKey();

  @override
  Widget build(BuildContext context) => _FormularioCrearSolicitud(
        key: _formularioKey,
        onLimpiar: () {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _formularioKey = UniqueKey());
        },
      );
}

class _FormularioCrearSolicitud extends StatefulWidget {
  const _FormularioCrearSolicitud(
      {required super.key, required this.onLimpiar});

  final VoidCallback onLimpiar;

  @override
  State<_FormularioCrearSolicitud> createState() =>
      _CrearSolicitudWidgetState();
}

class _CrearSolicitudWidgetState extends State<_FormularioCrearSolicitud> {
  late CrearSolicitudModel _model;
  String? _tipoAsignacionSeleccionada;
  String get _tipoAsignacion => _tipoAsignacionSeleccionada ?? 'abierta';
  bool _tipoAsignacionSugeridoPorHistorial = false;
  final _finanzasKey = GlobalKey<SolicitudFinanzasFormState>();
  final _finanzasPorFecha =
      <(DateTime, String), GlobalKey<SolicitudFinanzasFormState>>{};
  final _buscadorClienteKey = GlobalKey<BuscadorClienteDireccionesState>();
  int _tabSeleccionado = 0;
  bool _respaldoWhatsAppAbierto = false;
  DateTime? _fechaFinanzasSeleccionada;
  int _revisionPestanasFinanzas = 0;
  DireccionCliente? _direccionGuardada;
  int _revisionMapa = 0;
  int _revisionDirecciones = 0;
  int _revisionHistorial = 0;
  String _clienteNombre = '';
  UsuariosRow? _clienteSeleccionado;
  final _fechaHoraKey = GlobalKey<FechaHoraSolicitudWidgetState>();
  DateTime? _selectedServiceDate;
  DateTime? _selectedServiceTime;
  Set<DateTime> _fechasBase = {};
  List<DateTime> _fechas = [];
  bool _repetirCadaSemana = false;
  DateTime? _fechaConError;
  bool _guardando = false;
  bool _cargandoEnvio = false;
  bool _consultaSinResultado = false;
  String? _clavePendiente;
  String? _errorEnvio;
  Map<String, dynamic>? _lotePendiente;
  late final SolicitudesLotes _lotes;
  final _chat = _BorradorSolicitudChat();
  bool get _permiteLote => FFDevEnvironmentValues.currentEnvironment == 'Test';
  bool get _esLote => _fechas.length > 1;
  bool get _serviciosChatCompletos =>
      _esLote && _fechas.every(_chat.servicios.containsKey);
  bool get _datosServicioCiudadChatSinConfirmar =>
      const ['servicio', 'ciudad'].any((campo) =>
          _chat.pendientes.containsKey(campo) || _chat.revisar.contains(campo));
  bool get _horasChatCompletas =>
      _esLote && _fechas.every(_chat.horas.containsKey);
  bool get _loteConTarifasPorFecha =>
      _serviciosChatCompletos &&
      _fechas.map((f) => _chat.servicios[f]!.id).toSet().length > 1;
  bool get _bloquearDatos => _guardando || _clavePendiente != null;
  DateTime? _horaSugeridaPorHistorial;
  bool _horaEditadaManualmente = false;
  bool _direccionSugeridaPorHistorial = false;
  bool _proveedorSugeridoPorHistorial = false;
  bool _proveedorEditadoManualmente = false;
  bool get _legacyDateTimePickerEnabled => false;

  DateTime? get _fechaHoraSeleccionada {
    final date = _selectedServiceDate;
    final time = _selectedServiceTime;
    return date == null || time == null
        ? null
        : DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  void _updateSelectedServiceDateTime() =>
      safeSetState(() => _model.datePicked = _fechaHoraSeleccionada);

  Future<List<CiudadesRow>> _consultarCiudadesActivas() =>
      _model.ciudadesActivasRequest ??= CiudadesTable().queryRows(
        queryFn: (q) => q.eqOrNull('activo', true),
      );

  Future<List<ServiciosRow>> _consultarServiciosDisponibles() =>
      _model.serviciosDisponiblesRequest ??= ServiciosTable().queryRows(
        queryFn: (q) => q.order('nombre', ascending: true),
      );

  void _actualizarFechas(Set<DateTime> base,
      {required bool repetirCadaSemana}) {
    final fechas = fechasParaLote(base, repetirCadaSemana: repetirCadaSemana);
    if (fechas == null) {
      _mostrarError(
          'Elige menos fechas para repetir. El límite es de $maxFechasLote solicitudes.');
      return;
    }
    setState(() {
      _fechasBase = base;
      _fechas = fechas;
      _finanzasPorFecha.removeWhere((clave, _) => !fechas.contains(clave.$1));
      _repetirCadaSemana = base.isNotEmpty && repetirCadaSemana;
      _selectedServiceDate = fechas.firstOrNull;
      _model.datePicked = _fechaHoraSeleccionada;
      _fechaConError = null;
    });
  }

  Future<List<VwProfesionalesCompletoRow>> _consultarProfesionalesDisponibles(
    String? servicioId,
  ) {
    if (servicioId == null || servicioId.isEmpty) {
      return Future.value(<VwProfesionalesCompletoRow>[]);
    }
    final ciudadId = _model.ciudadSeleccValue;
    return _model.profesionalesPorServicio.putIfAbsent(
      SupaFlow.sprint4Habilitado ? '$servicioId:$ciudadId' : servicioId,
      () async {
        if (SupaFlow.sprint4Habilitado) {
          return consultarProfesionalesElegibles(
            ciudadId: ciudadId,
            servicioId: servicioId,
          );
        }
        final profesionales = await consultarProfesionales(
          estado: 'activo',
          verificado: 'verificado',
          servicioId: servicioId,
        );
        final disponibles = await consultarIdsProfesionalesDisponibles(
          profesionales.map((profesional) => profesional.profesionalId),
        );
        return profesionales
            .where((profesional) =>
                disponibles.contains(profesional.profesionalId))
            .toList(growable: false);
      },
    );
  }

  void _establecerServicioSeleccionado(String? servicioId) {
    if (_model.servicioSeleccValue == servicioId) return;
    _model.servicioSeleccValue = servicioId;
    _model.proveedorSeleccionadoValue = null;
    _proveedorSugeridoPorHistorial = false;
  }

  void _limpiarSugerenciasDelHistorial() {
    if (_tipoAsignacionSugeridoPorHistorial) {
      _tipoAsignacionSeleccionada = null;
      _tipoAsignacionSugeridoPorHistorial = false;
    }
    _direccionSugeridaPorHistorial = false;
    if (!_horaEditadaManualmente && _horaSugeridaPorHistorial != null) {
      _horaSugeridaPorHistorial = null;
      _selectedServiceTime = null;
      _model.datePicked = _fechaHoraSeleccionada;
    }
    if (_proveedorSugeridoPorHistorial) {
      _proveedorSugeridoPorHistorial = false;
      _model.proveedorSeleccionadoValue = null;
    }
  }

  Future<List<VwSolicitudesServiciosCompletaRow>> _consultarHistorialCliente(
    String clienteId, {
    bool recargar = false,
  }) {
    if (_model.historialClienteId != clienteId ||
        _model.historialSolicitudesRequest == null ||
        recargar) {
      _model.historialClienteId = clienteId;
      _model.historialSolicitudesRequest = _cargarHistorialCliente(clienteId);
    }
    return _model.historialSolicitudesRequest!;
  }

  Future<List<VwSolicitudesServiciosCompletaRow>> _cargarHistorialCliente(
    String clienteId,
  ) async {
    const tamanoBloque = 500;
    final historial = <VwSolicitudesServiciosCompletaRow>[];
    var desde = 0;

    while (true) {
      final bloque = await VwSolicitudesServiciosCompletaTable().queryRows(
        queryFn: (q) => q
            .eqOrNull('usuario_id', clienteId)
            .order('ticket', ascending: false)
            .order('solicitud_id', ascending: false)
            .range(desde, desde + tamanoBloque - 1),
      );
      historial.addAll(bloque);
      if (bloque.length < tamanoBloque) return historial;
      desde += tamanoBloque;
    }
  }

  void _seleccionarCliente(UsuariosRow cliente, {bool sugerirCiudad = true}) {
    final usuarioId = cliente.id;
    safeSetState(() {
      _limpiarSugerenciasDelHistorial();
      _clienteSeleccionado = cliente;
      _model.usuarioSeleccionadoValue = usuarioId;
      _clienteNombre = cliente.nombreVisible;
      _direccionGuardada = null;
      _model.direccionTextController?.clear();
      _model.coordenadas = null;
      _model.ciudadSeleccValue = null;
      _model.direccionEditadaManualmente = false;
      _model.direccionSugeridaPorCliente = false;
      _model.ciudadSugeridaPorCliente = false;
      _model.ciudadSugeridaPorHistorial = false;
      _model.ciudadEditadaManualmente = false;
      _model.ciudadPerfilNoDisponible = null;
      _revisionMapa++;
      _model.clienteAutocompletadoId = usuarioId;
      _model.historialClienteId = null;
      _model.historialSolicitudesRequest = null;
      _model.servicioHistorialNoDisponible = null;
      _model.ciudadHistorialNoDisponible = null;

      // Una sugerencia de servicio pertenece al cliente anterior; se puede
      // reemplazar mientras no haya sido editada manualmente.
      if (_model.servicioSugeridoPorHistorial &&
          !_model.servicioEditadoManualmente) {
        _establecerServicioSeleccionado(null);
        _model.servicioSugeridoPorHistorial = false;
        _model.precioss = null;
        _model.precio = '0';
        _model.preciobaseTextController?.text = '0';
      }
    });

    if (sugerirCiudad) _aplicarCiudadCliente(cliente);
  }

  bool get _puedeReemplazarServicioConHistorial =>
      (_model.servicioSeleccValue?.isEmpty ?? true) ||
      (_model.servicioSugeridoPorHistorial &&
          !_model.servicioEditadoManualmente);

  bool get _puedeReemplazarCiudadConHistorial =>
      (_model.ciudadSeleccValue?.isEmpty ?? true) ||
      ((_model.ciudadSugeridaPorCliente || _model.ciudadSugeridaPorHistorial) &&
          !_model.ciudadEditadaManualmente);

  Future<void> _abrirHistorialSolicitudes(
    String clienteId,
    int revision, {
    bool recargar = false,
  }) async {
    List<VwSolicitudesServiciosCompletaRow> historial;
    try {
      historial = await _consultarHistorialCliente(
        clienteId,
        recargar: recargar,
      );
    } catch (_) {
      if (!mounted ||
          _revisionHistorial != revision ||
          _model.usuarioSeleccionadoValue != clienteId) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'No se pudo consultar el historial. Puedes continuar manualmente.',
          ),
          action: SnackBarAction(
            label: 'Reintentar',
            onPressed: () => unawaited(
              _abrirHistorialSolicitudes(
                clienteId,
                revision,
                recargar: true,
              ),
            ),
          ),
        ),
      );
      return;
    }

    if (!mounted ||
        _revisionHistorial != revision ||
        _model.usuarioSeleccionadoValue != clienteId) {
      return;
    }

    // Si no hay solicitudes, se deja seleccionado el usuario y el formulario
    // sigue directamente con el ingreso manual y el respaldo de su perfil.
    if (historial.isEmpty) return;

    final resultadoHistorial =
        await showMapSafeDialog<ResultadoHistorialSolicitudes>(
      context: context,
      builder: (_) => HistorialSolicitudesDialog(
        nombreCliente: _clienteNombre,
        solicitudes: historial,
      ),
    );

    if (!mounted ||
        _revisionHistorial != revision ||
        _model.usuarioSeleccionadoValue != clienteId) {
      return;
    }
    if (resultadoHistorial?.continuarSinHistorial ?? false) {
      // Mantiene el cliente seleccionado y deja servicio y ciudad sin
      // sugerencias de solicitudes anteriores.
      return;
    }

    final solicitudSeleccionada = resultadoHistorial?.solicitud;
    if (solicitudSeleccionada == null) {
      _limpiarClienteSeleccionado();
      final revisionBuscador = _revisionHistorial;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted ||
          _revisionHistorial != revisionBuscador ||
          _model.usuarioSeleccionadoValue != null) {
        return;
      }
      await _buscadorClienteKey.currentState?.abrir();
      return;
    }

    await _aplicarSugerenciasSolicitud(
      clienteId,
      revision,
      solicitudSeleccionada,
    );
  }

  void _limpiarClienteSeleccionado() {
    safeSetState(() {
      _limpiarSugerenciasDelHistorial();
      _revisionHistorial++;
      _clienteSeleccionado = null;
      _model.usuarioSeleccionadoValue = null;
      _clienteNombre = '';
      _direccionGuardada = null;
      _model.direccionTextController?.clear();
      _model.coordenadas = null;
      _model.direccionSugeridaPorCliente = false;
      _model.direccionEditadaManualmente = false;
      _model.ciudadSeleccValue = null;
      _model.ciudadSugeridaPorCliente = false;
      _model.ciudadSugeridaPorHistorial = false;
      _model.ciudadEditadaManualmente = false;
      _model.ciudadPerfilNoDisponible = null;
      _model.clienteAutocompletadoId = null;
      _model.historialClienteId = null;
      _model.historialSolicitudesRequest = null;
      _model.servicioHistorialNoDisponible = null;
      _model.ciudadHistorialNoDisponible = null;
      _revisionMapa++;
      _revisionDirecciones++;

      if (_model.servicioSugeridoPorHistorial &&
          !_model.servicioEditadoManualmente) {
        _establecerServicioSeleccionado(null);
        _model.servicioSugeridoPorHistorial = false;
        _model.precioss = null;
        _model.precio = '0';
        _model.preciobaseTextController?.text = '0';
      }
    });
  }

  Future<void> _aplicarSugerenciasSolicitud(
    String clienteId,
    int revision,
    VwSolicitudesServiciosCompletaRow referencia,
  ) async {
    try {
      final servicios = await _consultarServiciosDisponibles();
      final ciudades = await _consultarCiudadesActivas();

      if (!mounted ||
          _revisionHistorial != revision ||
          _model.usuarioSeleccionadoValue != clienteId) {
        return;
      }

      final servicioId = referencia.servicioId;
      final tipoGuardado = referencia.getField<String>('tipo_asignacion');
      // Las solicitudes anteriores a Sprint 4 usan la misma regla de la
      // migración: con profesional eran directas, y sin él eran abiertas.
      final tipoHistorico = tipoGuardado != 'sin_asignar' &&
              tiposAsignacionSprint4.containsKey(tipoGuardado)
          ? tipoGuardado!
          : (referencia.profesionalId?.isNotEmpty ?? false)
              ? 'directa'
              : 'abierta';
      final servicio = servicioId == null
          ? null
          : servicios.where((item) => item.id == servicioId).firstOrNull;
      final ciudadHistorica = referencia.solicitudCiudad?.trim() ?? '';
      final ciudad = ciudadHistorica.isEmpty
          ? null
          : ciudades
              .where(
                (item) =>
                    item.nombre.trim().toLowerCase() ==
                    ciudadHistorica.toLowerCase(),
              )
              .firstOrNull;

      safeSetState(() {
        if (_tipoAsignacionSeleccionada == null ||
            _tipoAsignacionSugeridoPorHistorial) {
          _tipoAsignacionSeleccionada = tipoHistorico;
          _tipoAsignacionSugeridoPorHistorial = true;
          if (_tipoAsignacion != 'directa' && _proveedorSugeridoPorHistorial) {
            _model.proveedorSeleccionadoValue = null;
            _proveedorSugeridoPorHistorial = false;
          }
        }
        if (_puedeReemplazarServicioConHistorial) {
          if (servicio == null) {
            if (_model.servicioSugeridoPorHistorial) {
              _establecerServicioSeleccionado(null);
            }
            _model.servicioSugeridoPorHistorial = false;
            _model.servicioHistorialNoDisponible = servicioId == null
                ? null
                : 'El servicio de la solicitud seleccionada ya no está disponible. Selecciona otro.';
          } else {
            _establecerServicioSeleccionado(servicio.id);
            _model.servicioSugeridoPorHistorial = true;
            _model.servicioEditadoManualmente = false;
            _model.servicioHistorialNoDisponible = null;
          }
        }

        if (_puedeReemplazarCiudadConHistorial) {
          if (ciudad == null) {
            if (_model.ciudadSugeridaPorHistorial) {
              _model.ciudadSeleccValue = null;
            }
            _model.ciudadSugeridaPorHistorial = false;
            _model.ciudadHistorialNoDisponible = ciudadHistorica.isEmpty
                ? null
                : 'La ciudad de la solicitud seleccionada no está disponible. Selecciona una ciudad.';
          } else {
            _model.ciudadSeleccValue = ciudad.id;
            _model.ciudadSugeridaPorCliente = false;
            _model.ciudadSugeridaPorHistorial = true;
            _model.ciudadEditadaManualmente = false;
            _model.ciudadPerfilNoDisponible = null;
            _model.ciudadHistorialNoDisponible = null;
          }
        }

        final hora = referencia.hora?.time;
        if (hora != null && !_horaEditadaManualmente) {
          _horaSugeridaPorHistorial = hora;
          _selectedServiceTime = hora;
          _model.datePicked = _fechaHoraSeleccionada;
        }

        final direccion = referencia.ubicacion?.trim() ?? '';
        final ciudadSeleccionada = _model.ciudadSeleccValue;
        if (direccion.isNotEmpty &&
            !_model.direccionEditadaManualmente &&
            (ciudadSeleccionada == null ||
                ciudadHistorica.isEmpty ||
                ciudad?.id == ciudadSeleccionada)) {
          final latitud = referencia.latitud;
          final longitud = referencia.longitud;
          _direccionGuardada = null;
          _model.direccionTextController.text = direccion;
          _model.coordenadas = latitud != null &&
                  longitud != null &&
                  latitud.abs() <= 90 &&
                  longitud.abs() <= 180
              ? Coordenadas(latitud, longitud)
              : null;
          _model.direccionSugeridaPorCliente = false;
          _direccionSugeridaPorHistorial = true;
          _revisionMapa++;
        }
      });

      unawaited(_sugerirProveedorHistorial(
        clienteId,
        revision,
        referencia.profesionalId,
        _model.servicioSeleccValue,
      ));

      // Se carga el precio vigente del catálogo, no el precio de la solicitud
      // usada como referencia.
      if (servicio != null &&
          _model.servicioSeleccValue == servicio.id &&
          _model.servicioSugeridoPorHistorial) {
        unawaited(_cargarPrecioServicio(servicio.id));
      }
    } catch (_) {
      if (!mounted ||
          _revisionHistorial != revision ||
          _model.usuarioSeleccionadoValue != clienteId) {
        return;
      }
      safeSetState(() {
        _model.servicioHistorialNoDisponible =
            'No se pudieron aplicar las sugerencias de la solicitud seleccionada.';
      });
    }
  }

  Future<void> _sugerirProveedorHistorial(
    String clienteId,
    int revision,
    String? proveedorId,
    String? servicioId,
  ) async {
    final ciudadId = _model.ciudadSeleccValue;
    bool permiteSugerirProveedor() =>
        (_tipoAsignacion == 'directa' || _tipoAsignacionSugeridoPorHistorial) &&
        !_proveedorEditadoManualmente &&
        !_datosServicioCiudadChatSinConfirmar;

    if (!permiteSugerirProveedor() ||
        proveedorId == null ||
        proveedorId.isEmpty ||
        servicioId == null ||
        servicioId.isEmpty) {
      return;
    }
    try {
      final proveedores = await _consultarProfesionalesDisponibles(servicioId);
      if (!mounted ||
          _revisionHistorial != revision ||
          _model.usuarioSeleccionadoValue != clienteId ||
          _model.servicioSeleccValue != servicioId ||
          _model.ciudadSeleccValue != ciudadId ||
          !permiteSugerirProveedor() ||
          !proveedores.any((p) => p.profesionalId == proveedorId)) {
        return;
      }
      safeSetState(() {
        _tipoAsignacionSeleccionada = 'directa';
        _model.proveedorSeleccionadoValue = proveedorId;
        _proveedorSugeridoPorHistorial = true;
      });
    } catch (_) {
      // El selector de profesionales muestra el error de su consulta.
    }
  }

  void _aplicarDireccionCliente(UsuariosRow cliente) {
    final direccionSugerida = cliente.direccion?.trim() ?? '';
    final puedeReemplazar =
        (_model.direccionTextController?.text.trim().isEmpty ?? true) ||
            (_model.direccionSugeridaPorCliente &&
                !_model.direccionEditadaManualmente);

    if (!puedeReemplazar || _direccionSugeridaPorHistorial) return;

    safeSetState(() {
      if (direccionSugerida.isEmpty) {
        if (_model.direccionSugeridaPorCliente) {
          _model.direccionTextController?.clear();
          _model.coordenadas = null;
        }
        _model.direccionSugeridaPorCliente = false;
        _model.direccionEditadaManualmente = false;
        return;
      }

      _model.direccionTextController?.text = direccionSugerida;
      // El perfil no tiene coordenadas. No se puede conservar un punto de
      // mapa anterior para una dirección sugerida distinta.
      _model.coordenadas = null;
      _model.direccionSugeridaPorCliente = true;
      _model.direccionEditadaManualmente = false;
    });
  }

  Future<void> _aplicarCiudadCliente(UsuariosRow cliente) async {
    final ciudadPerfil = cliente.ciudad?.trim() ?? '';
    final puedeReemplazar = (_model.ciudadSeleccValue?.isEmpty ?? true) ||
        (_model.ciudadSugeridaPorCliente && !_model.ciudadEditadaManualmente);

    if (!puedeReemplazar) return;

    try {
      final ciudades = await _consultarCiudadesActivas();
      if (!mounted || _model.usuarioSeleccionadoValue != cliente.id) return;

      final ciudadNormalizada = ciudadPerfil.toLowerCase();
      final ciudad = ciudades
          .where(
            (item) => item.nombre.trim().toLowerCase() == ciudadNormalizada,
          )
          .firstOrNull;

      // La solicitud seleccionada tiene prioridad. Esta comprobación debe
      // hacerse después de esperar las ciudades porque ambas sugerencias son
      // asíncronas.
      if (_model.ciudadSugeridaPorHistorial ||
          _model.ciudadEditadaManualmente) {
        return;
      }

      safeSetState(() {
        if (ciudad == null) {
          if (_model.ciudadSugeridaPorCliente) {
            _model.ciudadSeleccValue = null;
          }
          _model.ciudadSugeridaPorCliente = false;
          _model.ciudadEditadaManualmente = false;
          _model.ciudadPerfilNoDisponible = ciudadPerfil.isEmpty
              ? null
              : 'La ciudad del perfil no está disponible. Selecciona una ciudad.';
          return;
        }

        _model.ciudadSeleccValue = ciudad.id;
        _model.ciudadSugeridaPorCliente = true;
        _model.ciudadEditadaManualmente = false;
        _model.ciudadPerfilNoDisponible = null;
      });
    } catch (_) {
      if (!mounted || _model.usuarioSeleccionadoValue != cliente.id) return;
      safeSetState(() {
        _model.ciudadPerfilNoDisponible =
            'No se pudo sugerir la ciudad del perfil.';
      });
    }
  }

  void _marcarDireccionComoManual() {
    _chat.pendientes.remove('direccion');
    _chat.revisar.remove('direccion');
    safeSetState(() {
      _direccionGuardada = null;
      if (_model.coordenadas != null) _revisionMapa++;
      _model.coordenadas = null;
      _model.direccionSugeridaPorCliente = false;
      _direccionSugeridaPorHistorial = false;
      _model.direccionEditadaManualmente = true;
    });
  }

  void _seleccionarCiudadManualmente(String? ciudadId,
      {bool desdeChat = false}) {
    _chat.pendientes.remove('ciudad');
    _chat.revisar.remove('ciudad');
    safeSetState(() {
      if (ciudadId != _model.ciudadSeleccValue) {
        if (_direccionSugeridaPorHistorial) {
          _model.direccionTextController?.clear();
          _direccionSugeridaPorHistorial = false;
        }
        _direccionGuardada = null;
        _model.coordenadas = null;
        _revisionMapa++;
      }
      _model.ciudadSeleccValue = ciudadId;
      _model.ciudadSugeridaPorCliente = false;
      _model.ciudadSugeridaPorHistorial = false;
      _model.ciudadEditadaManualmente = true;
      _model.ciudadPerfilNoDisponible = null;
      _model.ciudadHistorialNoDisponible = null;
    });
    if (!desdeChat) _reevaluarProfesionalDelChat();
  }

  void _seleccionarServicioManualmente(String? servicioId,
      {bool desdeChat = false}) {
    safeSetState(() {
      _establecerServicioSeleccionado(servicioId);
      if (servicioId == null) _model.precioss = null;
      if (!desdeChat) {
        _chat.servicios.clear();
        _chat.pendientes.remove('servicio');
        _chat.revisar.remove('servicio');
      }
      _model.servicioSugeridoPorHistorial = false;
      _model.servicioEditadoManualmente = true;
      _model.servicioHistorialNoDisponible = null;
    });
    if (servicioId == null) return;
    unawaited(_cargarPrecioServicio(servicioId));
    if (!desdeChat) _reevaluarProfesionalDelChat();
  }

  Future<void> _cargarPrecioServicio(String servicioId) async {
    final servicios = await _consultarServiciosDisponibles();
    if (!mounted || _model.servicioSeleccValue != servicioId) return;
    final servicio =
        servicios.where((item) => item.id == servicioId).firstOrNull;
    if (servicio == null) return;
    safeSetState(() {
      _model.precioss = [servicio];
      _model.precio = servicio.precio.toString();
      _model.preciobaseTextController?.text = servicio.precio.toString();
    });
  }

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => CrearSolicitudModel());
    unawaited(initializeDateFormatting('es_CO'));
    if (_permiteLote) {
      _lotes = SolicitudesLotes();
      _cargandoEnvio = true;
      unawaited(_cargarEnvioPendiente());
    }

    _model.descripcionTextController ??= TextEditingController();
    _model.descripcionFocusNode ??= FocusNode();

    _model.direccionTextController ??= TextEditingController();
    _model.direccionFocusNode ??= FocusNode();

    _model.preciobaseTextController ??= TextEditingController();
    _model.preciobaseFocusNode ??= FocusNode();

    _model.notasTextController ??= TextEditingController();
    _model.notasFocusNode ??= FocusNode();

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _chat.texto.dispose();
    _model.maybeDispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_guardando,
      child: Align(
        alignment: AlignmentDirectional.center,
        child: Padding(
          padding: EdgeInsets.symmetric(
              vertical: 12,
              horizontal: MediaQuery.sizeOf(context).width < 700 ? 8 : 0),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 1200.0),
            decoration: BoxDecoration(
              color: FlutterFlowTheme.of(context).secondaryBackground,
              borderRadius: BorderRadius.circular(20.0),
            ),
            child: Form(
              key: _model.formKey,
              autovalidateMode: AutovalidateMode.disabled,
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(context),
                    const SizedBox(height: 8),
                    if (_cargandoEnvio) const LinearProgressIndicator(),
                    if (_clavePendiente != null) _buildEnvioPendiente(),
                    _buildTabs(context),
                    const SizedBox(height: 20),
                    Flexible(
                      child: AbsorbPointer(
                        absorbing: _bloquearDatos,
                        child: ExcludeFocus(
                          excluding: _bloquearDatos,
                          child: IndexedStack(
                            index: _tabSeleccionado,
                            children: [
                              SingleChildScrollView(
                                key: const PageStorageKey(
                                    'crear-solicitud-datos'),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_permiteLote) ...[
                                      _buildTextoChat(context),
                                      const SizedBox(height: 16),
                                    ],
                                    if (_esLote) ...[
                                      _buildTablaFechas(context),
                                      const SizedBox(height: 16),
                                    ],
                                    _buildTwoColumnRow(
                                      _marcarCampoChat('cliente',
                                          _buildUsuarioField(context)),
                                      _buildProfesionalField(context),
                                    ),
                                    const SizedBox(height: 16),
                                    _buildTwoColumnRow(
                                      _buildServicioField(context),
                                      _marcarCampoChat(
                                          'ciudad', _buildCiudadField(context)),
                                    ),
                                    const SizedBox(height: 16),
                                    _buildTwoColumnRow(
                                      _marcarCampoChat('fecha',
                                          _buildFechaHoraField(context)),
                                      _marcarCampoChat(
                                          'direccion',
                                          _buildDireccionYUbicacionField(
                                              context)),
                                    ),
                                    const SizedBox(height: 16),
                                    _buildTwoColumnRow(
                                      _marcarCampoChat('descripcion',
                                          _buildDescripcionField(context)),
                                      _buildNotasField(context),
                                    ),
                                    const SizedBox(height: 16),
                                    _buildMensajesAlta(context),
                                  ],
                                ),
                              ),
                              SingleChildScrollView(
                                key: const PageStorageKey(
                                    'crear-solicitud-finanzas'),
                                child: _buildFinanzasAlta(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildFooter(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFinanzasAlta(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final fecha = !_esLote
        ? null
        : _fechas.contains(_fechaFinanzasSeleccionada)
            ? _fechaFinanzasSeleccionada
            : _fechas.first;
    final servicio = fecha == null
        ? null
        : _chat.servicios[fecha] ?? _model.precioss?.firstOrNull;
    if (fecha != null && servicio != null && _tabSeleccionado == 1) {
      _finanzasPorFecha.putIfAbsent(
          (fecha, servicio.id), () => GlobalKey<SolicitudFinanzasFormState>());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (fecha != null) ...[
          DefaultTabController(
            key: ValueKey((
              _fechas.map(claveDiaAgenda).join(','),
              _revisionPestanasFinanzas
            )),
            length: _fechas.length,
            initialIndex: _fechas.indexOf(fecha),
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: theme.primary,
              unselectedLabelColor: theme.secondaryText,
              indicatorColor: theme.primary,
              dividerColor: theme.alternate,
              onTap: (indice) =>
                  setState(() => _fechaFinanzasSeleccionada = _fechas[indice]),
              tabs: [
                for (final dia in _fechas) Tab(text: _fechaCorta(dia)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (servicio != null) Text(servicio.nombre, style: theme.titleMedium),
          const SizedBox(height: 12),
        ],
        if (SupaFlow.finanzasV1Habilitadas) ...[
          Offstage(
            offstage: _esLote,
            child: ExcludeFocus(
              excluding: _esLote,
              child: SolicitudFinanzasForm(
                key: _finanzasKey,
                disposicionCrear: true,
                clienteId: _model.usuarioSeleccionadoValue,
                precioLista: _model.precioss?.firstOrNull?.precio ?? 0,
              ),
            ),
          ),
          if (_esLote)
            for (final dia in _fechas) _buildFinanzasFecha(dia, fecha),
          if (_esLote && servicio == null)
            const Text(
                'Selecciona el servicio para ver su desglose financiero.'),
        ] else
          _buildTwoColumnRow(_buildPrecioField(context),
              _buildPreciosAdicionalesSection(context)),
      ],
    );
  }

  Widget _buildFinanzasFecha(DateTime dia, DateTime? seleccionada) {
    final servicio = _chat.servicios[dia] ?? _model.precioss?.firstOrNull;
    final key = servicio == null ? null : _finanzasPorFecha[(dia, servicio.id)];
    if (key == null || servicio == null) return const SizedBox.shrink();
    final visible = dia == seleccionada;
    final comun = _loteConTarifasPorFecha ? null : _finanzasKey.currentState;
    return Offstage(
      offstage: !visible,
      child: ExcludeFocus(
        excluding: !visible,
        child: SolicitudFinanzasForm(
          key: key,
          disposicionCrear: true,
          clienteId: _model.usuarioSeleccionadoValue,
          precioLista: servicio.precio,
          borradorInicial:
              comun == null || comun.widget.precioLista != servicio.precio
                  ? null
                  : (entradas: comun.entradas, items: comun.itemsGuardado),
        ),
      ),
    );
  }

  Widget _buildTabs(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.alternate, width: 0.5)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (index, label) in [
              (0, 'Datos'),
              (1, 'Desglose financiero'),
              (2, 'Historial'),
            ])
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 3,
                      color: _tabSeleccionado == index
                          ? theme.primary
                          : Colors.transparent,
                    ),
                  ),
                ),
                child: TextButton(
                  onPressed: index == 2 || _guardando
                      ? null
                      : () => safeSetState(() => _tabSeleccionado = index),
                  style: TextButton.styleFrom(
                    foregroundColor: _tabSeleccionado == index
                        ? theme.primary
                        : theme.secondaryText,
                    disabledForegroundColor:
                        theme.secondaryText.withValues(alpha: 0.45),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                    shape: const RoundedRectangleBorder(),
                    textStyle: theme.bodyMedium.copyWith(
                      fontWeight: _tabSeleccionado == index
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                  child: Text(label),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.alternate, width: 0.5)),
      ),
      child: hulpModalActionRow(
        actions: [
          hulpModalCloseButton(
            text: 'Limpiar todos los campos',
            onPressed:
                _bloquearDatos || _cargandoEnvio ? null : widget.onLimpiar,
          ),
          hulpModalCloseButton(
            text: 'Cancelar',
            onPressed: _guardando ? null : () => Navigator.pop(context),
          ),
          hulpModalPrimaryButton(
            context: context,
            onPressed: _bloquearDatos ||
                    _chat.procesando ||
                    _cargandoEnvio ||
                    (_permiteLote && _fechas.isEmpty)
                ? null
                : () => _guardarSolicitud(context),
            text: _guardando
                ? 'Guardando…'
                : _esLote
                    ? 'Crear ${_fechas.length} solicitudes'
                    : 'Crear solicitud',
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SizedBox(width: 48.0, height: 48.0),
        Flexible(
            child: Text(
          'Crear solicitud',
          style: FlutterFlowTheme.of(context).bodyMedium.override(
                font: GoogleFonts.inter(fontWeight: FontWeight.w500),
                fontSize: 22.0,
                letterSpacing: 0.0,
              ),
        )),
        IconButton(
          tooltip: 'Cerrar',
          constraints: const BoxConstraints(minWidth: 48.0, minHeight: 48.0),
          padding: const EdgeInsets.all(12.0),
          onPressed: _guardando ? null : () => Navigator.pop(context),
          icon: Icon(
            Icons.close,
            color: FlutterFlowTheme.of(context).primaryText,
            size: 24.0,
          ),
        ),
      ],
    );
  }

  Widget _buildTwoColumnRow(Widget left, Widget right,
      {CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start}) {
    return SolicitudResponsiveFields(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Expanded(child: left),
        const SizedBox(width: 16.0),
        Expanded(child: right),
      ],
    );
  }

  Widget _buildFieldLabel(BuildContext context, String text) => Text(
        text,
        style: FlutterFlowTheme.of(context).bodyMedium.override(
              font: GoogleFonts.inter(fontWeight: FontWeight.normal),
              fontSize: 16.0,
              letterSpacing: 0.0,
            ),
      );

  InputDecoration _inputDecoration(BuildContext context, String hint) {
    final border = OutlineInputBorder(
      borderSide:
          BorderSide(color: FlutterFlowTheme.of(context).alternate, width: 0.5),
      borderRadius: BorderRadius.circular(8.0),
    );
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: FlutterFlowTheme.of(context).labelMedium.override(
            font: GoogleFonts.inter(),
            color: const Color(0xFF8A8A8A),
            fontSize: 16.0,
            letterSpacing: 0.0,
          ),
      enabledBorder: border,
      focusedBorder: border,
      errorBorder: border.copyWith(
        borderSide: BorderSide(
          color: FlutterFlowTheme.of(context).error,
          width: 0.5,
        ),
      ),
      focusedErrorBorder: border.copyWith(
        borderSide: BorderSide(
          color: FlutterFlowTheme.of(context).error,
          width: 0.5,
        ),
      ),
      filled: true,
      fillColor: const Color(0xFFFBFAF9),
    );
  }

  Widget _buildUsuarioField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(context, 'Usuario *'),
        const SizedBox(height: 8.0),
        BuscadorClienteDirecciones(
          key: _buscadorClienteKey,
          clienteSeleccionado: _clienteSeleccionado,
          ciudadInicial: _model.ciudadSeleccValue,
          onSeleccion: (seleccion) {
            _chat.pendientes.remove('cliente');
            _chat.revisar.remove('cliente');
            _seleccionarCliente(seleccion.cliente);
            if (seleccion.direccion != null) {
              _aplicarDireccionGuardada(seleccion.direccion!);
            }
            safeSetState(() => _revisionDirecciones++);
            final revision = ++_revisionHistorial;
            unawaited(
              _abrirHistorialSolicitudes(seleccion.cliente.id, revision),
            );
          },
        ),
        if ((_chat.pendientes.containsKey('cliente') ||
                _chat.revisar.contains('cliente')) &&
            _chat.clientes.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              for (final candidato in _chat.clientes.take(8))
                OutlinedButton(
                  onPressed: () => _elegirClienteDesdeChat(candidato),
                  child: Text(
                      '${candidato.nombreVisible} · ${candidato.telefono ?? ''}'),
                ),
            ],
          )
        else if (_chat.pendientes.containsKey('cliente') &&
            (_chat.telefono != null || _chat.nombre != null)) ...[
          Text('${_chat.nombre ?? ''} ${_chat.telefono ?? ''} (cliente nuevo)'
              .trim()),
          TextButton(
              onPressed: _altaClienteDesdeChat,
              child: const Text('Crear cliente nuevo')),
        ],
      ],
    );
  }

  Widget _buildProfesionalField(BuildContext context) {
    if (SupaFlow.sprint4Habilitado) {
      final directa = _tipoAsignacion == 'directa';
      final coincidencias =
          directa ? const <String, String>{} : _profesionalesDelChat;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 46,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildFieldLabel(context, 'Tipo de asignación *'),
                const SizedBox(height: 8.0),
                _buildTipoAsignacionSelector(context),
              ],
            ),
          ),
          const SizedBox(width: 16.0),
          Expanded(
            flex: 54,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildFieldLabel(
                    context, directa ? 'Profesional *' : 'Profesional'),
                const SizedBox(height: 8.0),
                if (coincidencias.isNotEmpty) ...[
                  _marcarCampoChat(
                    'profesional',
                    _profesionalInactivo(
                        _chat.profesional ?? 'Seleccionar profesional...'),
                    pendiente: 'Selecciona una coincidencia para asignar.',
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final opcion in coincidencias.entries)
                        OutlinedButton(
                          onPressed: _bloquearDatos || _chat.procesando
                              ? null
                              : () => _elegirProfesionalDelChat(opcion.key),
                          child: Text(opcion.value),
                        ),
                    ],
                  ),
                ] else
                  _marcarCampoChat(
                    'profesional',
                    directa
                        ? (_model.servicioSeleccValue == null &&
                                _model.proveedorSeleccionadoValue != null &&
                                _chat.profesionalResuelta != null
                            ? _profesionalInactivo(_chat.profesionalResuelta!)
                            : _buildProfesionalSelector(context))
                        : _profesionalInactivo(_chat.mismaProfesional && _esLote
                            ? 'La misma para los ${_fechas.length} días'
                            : _chat.profesional ??
                                'Seleccionar profesional...'),
                  ),
                if (directa && _model.proveedorSeleccionadoValue != null)
                  AvisoCruceAsignacion(
                    profesionalId: _model.proveedorSeleccionadoValue,
                    horarios: _horariosAsignacion(),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(context, 'Profesional (Opcional)'),
        const SizedBox(height: 8.0),
        _buildProfesionalSelector(context),
      ],
    );
  }

  List<HorarioAsignacion> _horariosAsignacion() {
    final hora = _selectedServiceTime;
    final horaComun = hora == null ? null : TimeOfDay.fromDateTime(hora);
    final fechas = _fechas.isNotEmpty
        ? _fechas
        : <DateTime>[if (_selectedServiceDate != null) _selectedServiceDate!];
    final horarios = <HorarioAsignacion>[];
    for (final fecha in fechas) {
      final servicio = _chat.servicios[fecha]?.id ?? _model.servicioSeleccValue;
      final horaFecha = _chat.horas[fecha] ?? horaComun;
      if (servicio != null && horaFecha != null) {
        horarios.add((fecha: fecha, hora: horaFecha, servicioId: servicio));
      }
    }
    return horarios;
  }

  Widget _buildTipoAsignacionSelector(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 13.0),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFAF9),
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: theme.alternate, width: 0.5),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          isDense: true,
          value: _tipoAsignacion,
          icon: Icon(Icons.keyboard_arrow_down_rounded,
              color: theme.secondaryText, size: 24.0),
          borderRadius: BorderRadius.circular(8.0),
          style: GoogleFonts.inter(color: theme.primaryText, fontSize: 16.0),
          items: [
            for (final tipo in tiposAsignacionSprint4.entries)
              if (tipo.key != 'sin_asignar')
                DropdownMenuItem(
                  value: tipo.key,
                  child: Text(tipo.value, overflow: TextOverflow.ellipsis),
                ),
          ],
          onChanged: (tipo) => setState(() {
            _tipoAsignacionSeleccionada = tipo;
            _chat.profesionales = {};
            _tipoAsignacionSugeridoPorHistorial = false;
            _chat.aplicados.remove('asignacion');
            if (tipo != 'directa') {
              _model.proveedorSeleccionadoValue = null;
              _proveedorSugeridoPorHistorial = false;
              _chat.aplicados.remove('profesional');
            }
          }),
        ),
      ),
    );
  }

  Widget _profesionalInactivo(String hint) => Tooltip(
        message: hint,
        child: SearchableDropdown(
          values: const [],
          labels: const [],
          onChanged: null,
          hint: hint,
        ),
      );

  Widget _buildProfesionalSelector(BuildContext context) {
    final servicioId = _model.servicioSeleccValue;
    final sprint4 = SupaFlow.sprint4Habilitado;
    if (sprint4 &&
        ((servicioId?.isEmpty ?? true) ||
            (_model.ciudadSeleccValue?.isEmpty ?? true))) {
      return _profesionalInactivo('Selecciona servicio y ciudad');
    }
    if (servicioId == null || servicioId.isEmpty) {
      final theme = FlutterFlowTheme.of(context);
      return Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.fromSTEB(12.0, 13.0, 12.0, 13.0),
        decoration: BoxDecoration(
          color: const Color(0xFFFBFAF9),
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(color: theme.alternate, width: 0.5),
        ),
        child: Text(
          'Seleccione un servicio para ver profesionales',
          style: theme.bodyMedium.override(color: theme.secondaryText),
        ),
      );
    }

    return FutureBuilder<List<VwProfesionalesCompletoRow>>(
      future: _consultarProfesionalesDisponibles(servicioId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          if (sprint4) {
            return _profesionalInactivo(
                'No se pudieron cargar los profesionales');
          }
          return Text(
            'No se pudieron cargar los profesionales',
            style: FlutterFlowTheme.of(context).bodySmall,
          );
        }
        if (sprint4 && snapshot.connectionState != ConnectionState.done) {
          return _profesionalInactivo('Cargando profesionales...');
        }
        if (!snapshot.hasData) {
          return const Center(
            child: SizedBox(
              width: 20.0,
              height: 20.0,
              child: CircularProgressIndicator(strokeWidth: 2.0),
            ),
          );
        }
        final proveedores = porProveedor(snapshot.data!).toList()
          ..sort((a, b) => a.nombreVisible.compareTo(b.nombreVisible));
        if (sprint4 && proveedores.isEmpty) {
          return _profesionalInactivo('No hay profesionales disponibles');
        }
        return SearchableDropdown(
          values: proveedores
              .map((p) => p.profesionalId ?? '')
              .where((id) => id.isNotEmpty)
              .toList(),
          labels: proveedores
              .where((p) => (p.profesionalId ?? '').isNotEmpty)
              .map((p) => p.nombreCompleto ?? p.nombreVisible)
              .toList(),
          selectedValue: _model.proveedorSeleccionadoValue,
          onChanged: (val) => safeSetState(() {
            _model.proveedorSeleccionadoValue = val;
            _proveedorSugeridoPorHistorial = false;
            _proveedorEditadoManualmente = true;
            _chat.aplicados.remove('profesional');
          }),
          hint: sprint4 ? 'Seleccionar profesional...' : 'Sin asignar',
        );
      },
    );
  }

  Widget _buildServicioField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(context, 'Servicio *'),
        const SizedBox(height: 8.0),
        FutureBuilder<List<ServiciosRow>>(
          future: _consultarServiciosDisponibles(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return _buildLoadingField(context);
            }
            final servicios = snapshot.data!;
            final resumeServicios =
                _esLote && _fechas.any(_chat.duraciones.containsKey);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _marcarCampoChat(
                    'servicio',
                    SearchableDropdown(
                      values: servicios.map((s) => s.id).toList(),
                      labels: servicios.map((s) => s.nombre).toList(),
                      selectedValue: _model.servicioSeleccValue,
                      onChanged: _seleccionarServicioManualmente,
                      displayLabel: resumeServicios
                          ? '${_fechas.length} servicios (ver arriba)'
                          : null,
                      hint: _chat.servicio ?? 'Seleccione el servicio',
                    )),
                if (_chat.pendientes.containsKey('servicio') &&
                    _chat.opciones.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final opcion in _chat.opciones.take(8))
                        OutlinedButton(
                          onPressed: () => _elegirJornadaDelChat(opcion),
                          child: Text(opcion.nombre),
                        ),
                    ],
                  ),
                if (_model.servicioSugeridoPorHistorial) ...[
                  const SizedBox(height: 6.0),
                  Text(
                    'Sugerido según la solicitud seleccionada',
                    style: FlutterFlowTheme.of(context).bodySmall,
                  ),
                ],
                if (_model.servicioHistorialNoDisponible != null) ...[
                  const SizedBox(height: 6.0),
                  Text(
                    _model.servicioHistorialNoDisponible!,
                    style: FlutterFlowTheme.of(context).bodySmall.override(
                          color: FlutterFlowTheme.of(context).error,
                        ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildCiudadField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(context, 'Ciudad *'),
        const SizedBox(height: 8.0),
        FutureBuilder<List<CiudadesRow>>(
          future: _consultarCiudadesActivas(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return _buildLoadingField(context);
            }
            final ciudades = snapshot.data!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SearchableDropdown(
                  values: ciudades.map((c) => c.id).toList(),
                  labels: ciudades.map((c) => c.nombre).toList(),
                  selectedValue: _model.ciudadSeleccValue,
                  onChanged: _seleccionarCiudadManualmente,
                  hint: 'Seleccione la ciudad',
                ),
                if (_model.ciudadSugeridaPorHistorial) ...[
                  const SizedBox(height: 6.0),
                  Text(
                    'Sugerida según la solicitud seleccionada',
                    style: FlutterFlowTheme.of(context).bodySmall,
                  ),
                ] else if (_model.ciudadSugeridaPorCliente) ...[
                  const SizedBox(height: 6.0),
                  Text(
                    'Ciudad sugerida desde el perfil',
                    style: FlutterFlowTheme.of(context).bodySmall,
                  ),
                ],
                if (_model.ciudadPerfilNoDisponible != null) ...[
                  const SizedBox(height: 6.0),
                  Text(
                    _model.ciudadPerfilNoDisponible!,
                    style: FlutterFlowTheme.of(context).bodySmall.override(
                          color: FlutterFlowTheme.of(context).error,
                        ),
                  ),
                ],
                if (_model.ciudadHistorialNoDisponible != null) ...[
                  const SizedBox(height: 6.0),
                  Text(
                    _model.ciudadHistorialNoDisponible!,
                    style: FlutterFlowTheme.of(context).bodySmall.override(
                          color: FlutterFlowTheme.of(context).error,
                        ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildLoadingField(BuildContext context) => const SizedBox(
        height: 48.0,
        child: Center(
          child: SizedBox(
            width: 20.0,
            height: 20.0,
            child: CircularProgressIndicator(strokeWidth: 2.0),
          ),
        ),
      );

  Widget _buildPrecioField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(context, 'Precio *'),
        const SizedBox(height: 8.0),
        TextFormField(
          controller: _model.preciobaseTextController,
          focusNode: _model.preciobaseFocusNode,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [HulpNumericInput.decimalFormatter],
          decoration: decorarInputHulp(
              context,
              _inputDecoration(
                context,
                valueOrDefault<String>(_model.precio, '0'),
              ),
              etiqueta: 'Precio'),
          cursorColor: FlutterFlowTheme.of(context).primaryText,
          validator:
              _model.preciobaseTextControllerValidator.asValidator(context),
        ),
      ],
    );
  }

  Widget _buildFechaHoraField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(context,
            _permiteLote ? 'Fechas * · puedes elegir varias' : 'Fecha *'),
        const SizedBox(height: 8.0),
        FechaHoraSolicitudWidget(
          key: _fechaHoraKey,
          firstDate:
              _permiteLote ? diaBogota(DateTime.now()) : getCurrentTimestamp,
          calendarioCompacto: _permiteLote,
          selectedDates: _fechasBase,
          generatedDates: _fechas.toSet().difference(_fechasBase),
          maxDates: maxFechasLote,
          onDatesChanged: _permiteLote
              ? (fechas) {
                  _chat.fechasPendientes = false;
                  _chat.pendientes.remove('fecha');
                  _chat.revisar.remove('fecha');
                  _chat.servicios
                      .removeWhere((fecha, _) => !fechas.contains(fecha));
                  _chat.horas
                      .removeWhere((fecha, _) => !fechas.contains(fecha));
                  _chat.duraciones
                      .removeWhere((fecha, _) => !fechas.contains(fecha));
                  _actualizarFechas(fechas,
                      repetirCadaSemana: _repetirCadaSemana);
                }
              : null,
          onRepeatWeekly: _permiteLote
              ? () => _actualizarFechas(_fechasBase, repetirCadaSemana: true)
              : null,
          onClearRepeat: _repetirCadaSemana
              ? () => _actualizarFechas(_fechasBase, repetirCadaSemana: false)
              : null,
          lastDate: _permiteLote ? DateTime(2050, 1, 31) : null,
          initialTime: _horaSugeridaPorHistorial,
          showInstructions: false,
          timeLabel: _esLote ? 'Hora * (todas las fechas)' : 'Hora *',
          onDateChanged: (date) {
            _selectedServiceDate = date;
            _updateSelectedServiceDateTime();
          },
          onTimeChanged: (time) {
            _chat.horas.clear();
            if (!_chat.fechasPendientes) _chat.pendientes.remove('fecha');
            _horaEditadaManualmente = true;
            _selectedServiceTime = time;
            _updateSelectedServiceDateTime();
          },
        ),
      ],
    );
  }

  String _fechaCorta(DateTime fecha) =>
      DateFormat('EEE d MMM y', 'es_CO').format(fecha);

  Widget _buildTablaFechas(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final hora = formatHoraSolicitud(_selectedServiceTime);
    final servicio = _model.precioss?.firstOrNull?.nombre;
    final hoy = diaBogota(DateTime.now());
    const ventanaPublicacion = Duration(days: 3);
    final publicaciones = <DateTime, DateTime>{};
    if (_tipoAsignacion == 'abierta') {
      for (final fecha in _fechas) {
        final publicacion = DateTime.utc(fecha.year, fecha.month, fecha.day)
            .subtract(ventanaPublicacion);
        if (publicacion.isAfter(hoy)) publicaciones[fecha] = publicacion;
      }
    }
    String avisoPublicacion(DateTime? fecha) {
      if (fecha == null) return '';
      final dia = DateFormat('EEE', 'es_CO').format(fecha).replaceAll('.', '');
      return 'Faltan más de 3 días: se publica sola el $dia. ${fecha.day}';
    }

    const espacio = EdgeInsets.symmetric(horizontal: 12, vertical: 8);
    final borde = theme.primary.withValues(alpha: 0.25);
    final fondo = theme.primary.withValues(alpha: 0.08);
    Widget celda(String texto, {bool titulo = false}) => Padding(
          padding: espacio,
          child: Text(
            texto,
            style: theme.bodySmall.copyWith(
              fontWeight: titulo ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: fondo,
            padding: espacio,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 4,
              children: [
                Text(
                    _chat.duraciones.isNotEmpty
                        ? '${_fechas.length} servicios detectados en el chat'
                        : '${_fechas.length} servicios por crear',
                    style: theme.bodyMedium.copyWith(
                      color: theme.primary,
                      fontWeight: FontWeight.w600,
                    )),
                Text('Una solicitud por fecha, cada una con su propio ticket.',
                    style: theme.bodySmall),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: SingleChildScrollView(
              child: Table(
                columnWidths: {
                  0: const FlexColumnWidth(2),
                  1: const FlexColumnWidth(1),
                  2: const FlexColumnWidth(2.5),
                  if (publicaciones.isNotEmpty) 3: const FlexColumnWidth(3),
                },
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                border: TableBorder(horizontalInside: BorderSide(color: borde)),
                children: [
                  TableRow(children: [
                    celda('Fecha', titulo: true),
                    celda('Hora', titulo: true),
                    celda('Servicio', titulo: true),
                    if (publicaciones.isNotEmpty)
                      celda('Publicación', titulo: true),
                  ]),
                  for (final fecha in _fechas)
                    TableRow(
                      decoration: fecha == _fechaConError
                          ? BoxDecoration(
                              color: theme.error.withValues(alpha: 0.08))
                          : null,
                      children: [
                        celda(_fechaCorta(fecha)),
                        celda(_chat.horas[fecha]?.format(context) ??
                            (hora.isEmpty ? '—' : hora)),
                        celda(_chat.servicios[fecha]?.nombre ??
                            servicio ??
                            (_chat.duraciones[fecha] == null
                                ? '—'
                                : '${_chat.servicio ?? 'Servicio'} ${_chat.duraciones[fecha]} horas')),
                        if (publicaciones.isNotEmpty)
                          celda(avisoPublicacion(publicaciones[fecha])),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _aplicarDireccionGuardada(DireccionCliente direccion) {
    _chat.pendientes.remove('direccion');
    _chat.revisar.remove('direccion');
    safeSetState(() {
      _direccionGuardada = direccion;
      _model.direccionTextController.text = direccion.completa;
      _model.ciudadSeleccValue = direccion.ciudadId;
      _model.coordenadas = direccion.punto;
      _model.ciudadEditadaManualmente = true;
      _model.ciudadSugeridaPorHistorial = false;
      _model.ciudadSugeridaPorCliente = false;
      _model.direccionSugeridaPorCliente = false;
      _direccionSugeridaPorHistorial = false;
      _model.direccionEditadaManualmente = true;
      _model.ciudadHistorialNoDisponible = null;
      _model.ciudadPerfilNoDisponible = null;
      _revisionMapa++;
    });
  }

  Widget _buildDireccionYUbicacionField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_model.usuarioSeleccionadoValue != null)
          DireccionesClienteSelector(
            key: ValueKey(
                (_model.usuarioSeleccionadoValue, _revisionDirecciones)),
            usuarioId: _model.usuarioSeleccionadoValue!,
            nombreCliente: _clienteNombre,
            seleccionada: _direccionGuardada?.id,
            onSinDirecciones: () {
              if (_chat.aplicados['cliente'] != null) return;
              final clienteId = _model.usuarioSeleccionadoValue;
              UsuariosTable()
                  .queryRows(queryFn: (q) => q.eqOrNull('id', clienteId))
                  .then((rows) {
                if (mounted &&
                    clienteId == _model.usuarioSeleccionadoValue &&
                    !_model.direccionEditadaManualmente &&
                    rows.isNotEmpty) {
                  _aplicarDireccionCliente(rows.first);
                }
              }).catchError((Object _) {});
            },
            onSeleccion: _aplicarDireccionGuardada,
          ),
        Row(
          children: [
            _buildFieldLabel(context, 'Dirección *'),
            if (_model.direccionSugeridaPorCliente) ...[
              const SizedBox(width: 8.0),
              Expanded(
                child: Text(
                  'Sugerida desde el perfil',
                  overflow: TextOverflow.ellipsis,
                  style: FlutterFlowTheme.of(context).bodySmall,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8.0),
        TextFormField(
          controller: _model.direccionTextController,
          focusNode: _model.direccionFocusNode,
          minLines: 2,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          decoration: decorarInputHulp(
              context, _inputDecoration(context, 'Digite la dirección'),
              etiqueta: 'Dirección'),
          cursorColor: FlutterFlowTheme.of(context).primaryText,
          onChanged: (_) => _marcarDireccionComoManual(),
          validator:
              _model.direccionTextControllerValidator.asValidator(context),
        ),
        const SizedBox(height: 8.0),
        SelectorUbicacionWidget(
          key: ValueKey('direccion_$_revisionMapa'),
          coordenadasIniciales: _model.coordenadas,
          ciudadId: _model.ciudadSeleccValue,
          direccionActual: () => _model.direccionTextController.text,
          onCambio: (punto) {
            if (punto == _model.coordenadas) return;
            safeSetState(() {
              _direccionGuardada = null;
              _model.coordenadas = punto;
              _model.direccionSugeridaPorCliente = false;
              _direccionSugeridaPorHistorial = false;
              _model.direccionEditadaManualmente = true;
            });
          },
          onDireccionSugerida: (valor) {
            safeSetState(() {
              _chat.pendientes.remove('direccion');
              _chat.revisar.remove('direccion');
              _direccionGuardada = null;
              _model.direccionTextController?.text = valor;
              _model.direccionSugeridaPorCliente = false;
              _direccionSugeridaPorHistorial = false;
              _model.direccionEditadaManualmente = true;
            });
          },
        ),
      ],
    );
  }

  Widget _buildDescripcionField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(context, 'Descripción *'),
        const SizedBox(height: 8.0),
        TextFormField(
          controller: _model.descripcionTextController,
          focusNode: _model.descripcionFocusNode,
          minLines: 5,
          maxLines: 5,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          decoration: decorarInputHulp(
            context,
            _inputDecoration(context, 'Describe la solicitud...'),
            etiqueta: 'Descripción',
          ),
          cursorColor: FlutterFlowTheme.of(context).primaryText,
          onChanged: (texto) => setState(() {
            if (texto.trim().isNotEmpty) _chat.pendientes.remove('descripcion');
            _chat.revisar.remove('descripcion');
          }),
          validator:
              _model.descripcionTextControllerValidator.asValidator(context),
        ),
      ],
    );
  }

  Widget _buildNotasField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(context, 'Notas internas'),
        const SizedBox(height: 8.0),
        TextFormField(
          controller: _model.notasTextController,
          focusNode: _model.notasFocusNode,
          minLines: 5,
          maxLines: 5,
          decoration: decorarInputHulp(
            context,
            _inputDecoration(context, 'Agrega notas adicionales...'),
            etiqueta: 'Notas adicionales',
          ),
          cursorColor: FlutterFlowTheme.of(context).primaryText,
          validator: _model.notasTextControllerValidator.asValidator(context),
        ),
      ],
    );
  }

  Future<void> _cargarEnvioPendiente() async {
    try {
      final clave = await _lotes.clavePendiente();
      if (mounted) setState(() => _clavePendiente = clave);
    } catch (_) {
      _mostrarError('No se pudo leer el último envío de este navegador.');
    } finally {
      if (mounted) setState(() => _cargandoEnvio = false);
    }
  }

  Widget _buildEnvioPendiente() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_errorEnvio ??
                (_guardando
                    ? 'Guardando el lote…'
                    : 'Hay un envío pendiente de verificar.')),
            if (!_guardando)
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => _resolverLote('recuperar_lote_admin'),
                    child: const Text('Consultar tickets'),
                  ),
                  if (_lotePendiente != null)
                    OutlinedButton(
                      onPressed: () => _resolverLote('crear_lote_admin'),
                      child: const Text('Reintentar guardado'),
                    ),
                  if (_consultaSinResultado)
                    TextButton(
                      onPressed: () => _resolverLote('descartar_lote_admin'),
                      child: const Text('Cerrar envío sin tickets'),
                    ),
                ],
              ),
          ],
        ),
      );

  void _mostrarError(String mensaje, {DateTime? fecha}) {
    if (!mounted) return;
    setState(() => _fechaConError = fecha);
    final dia = fecha == null
        ? ''
        : '${MaterialLocalizations.of(context).formatCompactDate(fecha)} · ';
    unawaited(showMapSafeDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = FlutterFlowTheme.of(dialogContext);
        return Dialog(
          backgroundColor: theme.secondaryBackground,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          constraints: const BoxConstraints(maxWidth: 520),
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ModalConEncabezadoFijo(
              fijarPie: true,
              encabezado: EncabezadoModal(
                titulo: Text('Revisa la solicitud',
                    textAlign: TextAlign.center, style: theme.titleLarge),
              ),
              cuerpo: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Text('$dia$mensaje', style: theme.bodyMedium),
                  const SizedBox(height: 20),
                  KeyedSubtree(
                    key: modalFixedFooterKey,
                    child: hulpModalActionRow(actions: [
                      hulpModalPrimaryButton(
                        context: dialogContext,
                        text: 'Entendido',
                        onPressed: () => Navigator.of(dialogContext).pop(),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ));
  }

  Future<void> _resolverLote(String accion) async {
    final clave = _clavePendiente;
    if (_guardando || clave == null) return;
    final crear = accion == 'crear_lote_admin';
    setState(() {
      _guardando = true;
      _errorEnvio = null;
      _consultaSinResultado = false;
    });
    try {
      if (crear) await _lotes.recordar(clave);
      final resultado = await _lotes.enviar(accion, clave,
          lote: crear ? _lotePendiente : null);
      if (!mounted) return;
      if (resultado == null) {
        setState(() {
          _consultaSinResultado = true;
          _errorEnvio = 'Todavía no hay tickets para este envío.';
        });
        return;
      }
      if (resultado.isNotEmpty) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('${resultado.length} solicitudes creadas'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final fila in resultado)
                    Text('${fila['fecha']} · Ticket #${fila['ticket']}'),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Volver a solicitudes'),
              ),
            ],
          ),
        );
      }
      await _lotes.olvidar(clave);
      final siguiente =
          resultado.isEmpty ? await _lotes.clavePendiente() : null;
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _clavePendiente = siguiente;
        _lotePendiente = null;
      });
      if (resultado.isNotEmpty) Navigator.pop(context);
    } on FunctionException catch (error) {
      final detalle = error.details;
      final mensaje = detalle is Map ? detalle['message'] as String? : null;
      if (error.status == 422 && crear) {
        try {
          await _lotes.olvidar(clave);
        } catch (_) {
          if (mounted) {
            setState(
                () => _errorEnvio = 'Consulta el estado del último envío.');
          }
          return;
        }
        if (!mounted) return;
        final fecha =
            detalle is Map ? DateTime.tryParse('${detalle['fecha']}') : null;
        setState(() {
          _clavePendiente = null;
          _lotePendiente = null;
          _tabSeleccionado = 0;
        });
        _mostrarError(mensaje ?? 'Revisa los datos del lote.', fecha: fecha);
      } else if (mounted) {
        setState(
            () => _errorEnvio = mensaje ?? 'No se pudo confirmar el envío.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorEnvio =
            'No se pudo confirmar el envío. Consulta los tickets antes de continuar.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Map<String, dynamic> _datosComunes({required bool tieneProfesional}) => {
        'usuario_id': _model.usuarioSeleccionadoValue,
        'descripcion': _model.descripcionTextController.text,
        'ubicacion': _model.direccionTextController.text,
        'direccion_usuario_id': _direccionGuardada?.id,
        'informacion_adicional': _model.notasTextController.text,
        if (tieneProfesional)
          'profesional_id': _model.proveedorSeleccionadoValue,
        'ciudad_id': _model.ciudadSeleccValue,
        'latitud': _model.coordenadas?.latitud,
        'longitud': _model.coordenadas?.longitud,
      };

  String _horaApi(TimeOfDay hora) =>
      '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}';

  Map<String, dynamic> _finanzasPredeterminadas(ServiciosRow servicio) => {
        'precio_base': servicio.precio,
        'precio': servicio.precio,
        'adelanto_proveedor': 0,
        'aplica_wompi': false,
        'aplica_ajuste_iva': false,
      };

  Future<void> _guardarLote({
    required bool tieneProfesional,
    required ServiciosRow? servicio,
    required TimeOfDay? hora,
  }) async {
    final ahora = relojBogota(DateTime.now());
    final finanzasComunes =
        _loteConTarifasPorFecha ? null : _finanzasKey.currentState;
    final ocurrencias = <Map<String, dynamic>>[];
    for (final fecha in _fechas) {
      final servicioFecha = _chat.servicios[fecha] ?? servicio;
      final horaFecha = _chat.horas[fecha] ?? hora;
      if (servicioFecha == null ||
          servicioFecha.estado != 'activo' ||
          horaFecha == null) {
        _mostrarError('Completa el servicio y la hora.', fecha: fecha);
        return;
      }
      if (_tipoAsignacion != 'sin_asignar' &&
          !DateTime.utc(fecha.year, fecha.month, fecha.day, horaFecha.hour,
                  horaFecha.minute)
              .isAfter(ahora)) {
        _mostrarError('La hora del servicio debe estar en el futuro.',
            fecha: fecha);
        return;
      }
      final claveFinanzas = (fecha, servicioFecha.id);
      final finanzas = _finanzasPorFecha[claveFinanzas]?.currentState ??
          (finanzasComunes?.widget.precioLista == servicioFecha.precio
              ? finanzasComunes
              : null);
      if (finanzas != null && !finanzas.validar()) {
        setState(() {
          _tabSeleccionado = 1;
          _fechaFinanzasSeleccionada = fecha;
          _revisionPestanasFinanzas++;
        });
        if (identical(finanzas, finanzasComunes)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted)
              _finanzasPorFecha[claveFinanzas]?.currentState?.validar();
          });
        }
        return;
      }
      ocurrencias.add({
        'clave': const Uuid().v4(),
        'fecha': claveDiaAgenda(fecha),
        'hora': _horaApi(horaFecha),
        'servicio_id': servicioFecha.id,
        'entradas':
            finanzas?.entradas ?? _finanzasPredeterminadas(servicioFecha),
        'items': finanzas?.itemsGuardado ?? [],
      });
    }
    setState(() {
      _clavePendiente = const Uuid().v4();
      _lotePendiente = {
        'comunes': _datosComunes(tieneProfesional: tieneProfesional),
        'tipo_asignacion': _tipoAsignacion,
        'ocurrencias': ocurrencias,
      };
    });
    await _resolverLote('crear_lote_admin');
  }

  Future<void> _guardarSolicitud(BuildContext context) async {
    if (_bloquearDatos || _chat.procesando) return;
    if (_chat.conflicto || _chat.fechasPendientes || _chat.revisar.isNotEmpty) {
      setState(() => _tabSeleccionado = 0);
      _mostrarError(
          'Confirma o corrige los datos marcados antes de crear la solicitud.');
      return;
    }
    if (_model.formKey.currentState == null ||
        !_model.formKey.currentState!.validate() ||
        (_model.servicioSeleccValue == null && !_serviciosChatCompletos)) {
      return;
    }
    if (_model.usuarioSeleccionadoValue == null ||
        _model.usuarioSeleccionadoValue!.isEmpty) {
      _mostrarError('Selecciona un cliente.');
      return;
    }
    if (_model.ciudadSeleccValue == null || _model.ciudadSeleccValue == '') {
      _mostrarError('Selecciona la ciudad.');
      return;
    }
    if (!(_fechaHoraKey.currentState
            ?.validate(requireTime: !_horasChatCompletas) ??
        false)) {
      return;
    }
    if (_selectedServiceDate == null ||
        DateUtils.dateOnly(_selectedServiceDate!).isBefore(DateUtils.dateOnly(
            _permiteLote ? diaBogota(DateTime.now()) : getCurrentTimestamp))) {
      _mostrarError('Selecciona una fecha de hoy en adelante.');
      return;
    }

    final finanzas = _finanzasKey.currentState;
    if (!_esLote && finanzas != null && !finanzas.validar()) {
      setState(() => _tabSeleccionado = 1);
      return;
    }

    try {
      final tieneProfesional =
          (!SupaFlow.sprint4Habilitado || _tipoAsignacion == 'directa') &&
              _model.proveedorSeleccionadoValue != null &&
              _model.proveedorSeleccionadoValue != '';
      if (SupaFlow.sprint4Habilitado &&
          _tipoAsignacion == 'directa' &&
          !tieneProfesional) {
        _mostrarError('Selecciona un profesional para la asignación directa.');
        return;
      }
      final servicio = _model.precioss?.firstOrNull;
      if (!_serviciosChatCompletos &&
          (servicio == null || servicio.id != _model.servicioSeleccValue)) {
        _mostrarError('Selecciona un servicio antes de guardar.');
        return;
      }
      final horaSeleccionada = _selectedServiceTime;
      final hora = horaSeleccionada == null
          ? null
          : TimeOfDay.fromDateTime(horaSeleccionada);
      if (_esLote) {
        await _guardarLote(
            tieneProfesional: tieneProfesional, servicio: servicio, hora: hora);
        return;
      }
      if (servicio == null || hora == null) return;
      setState(() => _guardando = true);
      if (tieneProfesional &&
          !await profesionalPuedeRecibirSolicitudes(
              _model.proveedorSeleccionadoValue)) {
        if (context.mounted) {
          _mostrarError(
              'El profesional seleccionado ya no está disponible. Elige otro o cambia a asignación abierta.');
        }
        return;
      }
      await SolicitudesServicioTable().insert({
        ..._datosComunes(tieneProfesional: tieneProfesional),
        if (SupaFlow.finanzasV1Habilitadas)
          '_finanzas': finanzas?.entradas ?? _finanzasPredeterminadas(servicio),
        if (SupaFlow.finanzasV1Habilitadas)
          '_items': finanzas?.itemsGuardado ?? [],
        'fecha': claveDiaAgenda(_selectedServiceDate!),
        'hora': _horaApi(hora),
        'precio': servicio.precio,
        'estado':
            tieneProfesional && !usaEstadosSprint3 ? 'aceptadas' : 'entrantes',
        'servicio_id': servicio.id,
        'estado_pago': 'pendiente',
        'precio_base': servicio.precio,
        'precio_adicionales':
            _model.preciosAdicionalesSolicitud.fold(0.0, (s, e) => s + e.total),
        'servicio_nombre': servicio.nombre,
        'tipo': 'externo',
        if (SupaFlow.sprint4Habilitado) 'tipo_asignacion': _tipoAsignacion,
      });
      if (!context.mounted) return;
      setState(() => _guardando = false);
      Navigator.pop(context);
      context.goNamed(SolicitudesWidget.routeName);
      safeSetState(() {});
    } catch (e) {
      if (!context.mounted) return;
      _mostrarError('Error al crear la solicitud: $e');
    } finally {
      if (mounted && _guardando) setState(() => _guardando = false);
    }
  }

  Widget _buildLegacy(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional(0.0, 0.0),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(0.0, 20.0, 0.0, 20.0),
        child: Container(
          constraints: BoxConstraints(
            maxWidth: 800.0,
          ),
          decoration: BoxDecoration(
            color: FlutterFlowTheme.of(context).secondaryBackground,
            borderRadius: BorderRadius.circular(20.0),
          ),
          child: FutureBuilder<List<UsuariosRow>>(
            future: UsuariosTable().queryRows(
              queryFn: (q) => q,
            ),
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
              List<UsuariosRow> formUsuariosRowList = snapshot.data!;

              return Form(
                key: _model.formKey,
                autovalidateMode: AutovalidateMode.disabled,
                child: Padding(
                  padding: EdgeInsets.all(20.0),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.max,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Opacity(
                              opacity: 0.0,
                              child: Icon(
                                Icons.close,
                                color: FlutterFlowTheme.of(context).primaryText,
                                size: 24.0,
                              ),
                            ),
                            Align(
                              alignment: AlignmentDirectional(0.0, 0.0),
                              child: Text(
                                'Crear solicitud',
                                textAlign: TextAlign.center,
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
                            ),
                            InkWell(
                              splashColor: Colors.transparent,
                              focusColor: Colors.transparent,
                              hoverColor: Colors.transparent,
                              highlightColor: Colors.transparent,
                              onTap: () async {
                                Navigator.pop(context);
                              },
                              child: Icon(
                                Icons.close,
                                color: FlutterFlowTheme.of(context).primaryText,
                                size: 24.0,
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: EdgeInsetsDirectional.fromSTEB(
                              0.0, 24.0, 0.0, 0.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.max,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.max,
                                children: [
                                  Flexible(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.max,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Usuario *',
                                          style: FlutterFlowTheme.of(context)
                                              .bodyMedium
                                              .override(
                                                font: GoogleFonts.inter(
                                                  fontWeight: FontWeight.normal,
                                                  fontStyle:
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .bodyMedium
                                                          .fontStyle,
                                                ),
                                                fontSize: 16.0,
                                                letterSpacing: 0.0,
                                                fontWeight: FontWeight.normal,
                                                fontStyle:
                                                    FlutterFlowTheme.of(context)
                                                        .bodyMedium
                                                        .fontStyle,
                                              ),
                                        ),
                                        Builder(builder: (context) {
                                          final users = formUsuariosRowList
                                              .sortedList(
                                                  keyOf: (e) => e.nombreVisible,
                                                  desc: false)
                                              .where((e) => e.rol == 'usuario')
                                              .toList();
                                          return SearchableDropdown(
                                            values: users
                                                .map((u) => u.id!)
                                                .toList(),
                                            labels: users
                                                .map((u) => u.nombreVisible)
                                                .toList(),
                                            selectedValue:
                                                _model.usuarioSeleccionadoValue,
                                            onChanged: (val) => safeSetState(() =>
                                                _model.usuarioSeleccionadoValue =
                                                    val),
                                            hint: 'Seleccionar usuario...',
                                          );
                                        }),
                                        if (currentUserUid == '-1')
                                          Builder(builder: (context) {
                                            final users = formUsuariosRowList
                                                .where(
                                                    (e) => e.rol == 'usuario')
                                                .toList();
                                            return SearchableDropdown(
                                              values: users
                                                  .map((u) => u.id!)
                                                  .toList(),
                                              labels: users
                                                  .map((u) => u.nombreVisible)
                                                  .toList(),
                                              selectedValue: _model
                                                  .usuarioSeleccionado2Value,
                                              onChanged: (val) => safeSetState(
                                                  () => _model
                                                          .usuarioSeleccionado2Value =
                                                      val),
                                              hint: 'Seleccionar usuario...',
                                            );
                                          }),
                                      ].divide(SizedBox(height: 8.0)),
                                    ),
                                  ),
                                  Flexible(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.max,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Profesional (Opcional)',
                                          style: FlutterFlowTheme.of(context)
                                              .bodyMedium
                                              .override(
                                                font: GoogleFonts.inter(
                                                  fontWeight: FontWeight.normal,
                                                  fontStyle:
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .bodyMedium
                                                          .fontStyle,
                                                ),
                                                fontSize: 16.0,
                                                letterSpacing: 0.0,
                                                fontWeight: FontWeight.normal,
                                                fontStyle:
                                                    FlutterFlowTheme.of(context)
                                                        .bodyMedium
                                                        .fontStyle,
                                              ),
                                        ),
                                        _buildProfesionalSelector(context),
                                      ].divide(SizedBox(height: 8.0)),
                                    ),
                                  ),
                                ].divide(SizedBox(width: 8.0)),
                              ),
                              Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    0.0, 24.0, 0.0, 0.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.max,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: double.infinity,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.max,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Descripcion *',
                                            style: FlutterFlowTheme.of(context)
                                                .bodyMedium
                                                .override(
                                                  font: GoogleFonts.inter(
                                                    fontWeight:
                                                        FontWeight.normal,
                                                    fontStyle:
                                                        FlutterFlowTheme.of(
                                                                context)
                                                            .bodyMedium
                                                            .fontStyle,
                                                  ),
                                                  fontSize: 16.0,
                                                  letterSpacing: 0.0,
                                                  fontWeight: FontWeight.normal,
                                                  fontStyle:
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .bodyMedium
                                                          .fontStyle,
                                                ),
                                          ),
                                          Container(
                                            // Antes pedia el ancho entero de la
                                            // pantalla dentro de una columna que
                                            // ocupa la mitad: el Row lo recortaba
                                            // igualmente, asi que solo servia
                                            // para confundir.
                                            width: double.infinity,
                                            child: TextFormField(
                                              controller: _model
                                                  .descripcionTextController,
                                              focusNode:
                                                  _model.descripcionFocusNode,
                                              autofocus: false,
                                              obscureText: false,
                                              // Es lo que el proveedor lee para
                                              // saber a que va: cabe mas de una
                                              // linea y crece hasta seis.
                                              minLines: 4,
                                              maxLines: 6,
                                              keyboardType:
                                                  TextInputType.multiline,
                                              textInputAction:
                                                  TextInputAction.newline,
                                              decoration: decorarInputHulp(
                                                  context,
                                                  InputDecoration(
                                                    isDense: true,
                                                    labelStyle: FlutterFlowTheme
                                                            .of(context)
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
                                                    hintText:
                                                        'Digite la descripción',
                                                    hintStyle: FlutterFlowTheme
                                                            .of(context)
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
                                                          color:
                                                              Color(0xFF8A8A8A),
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
                                                        color:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .alternate,
                                                        width: 0.5,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.0),
                                                    ),
                                                    focusedBorder:
                                                        OutlineInputBorder(
                                                      borderSide: BorderSide(
                                                        color:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .alternate,
                                                        width: 0.5,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.0),
                                                    ),
                                                    errorBorder:
                                                        OutlineInputBorder(
                                                      borderSide: BorderSide(
                                                        color:
                                                            FlutterFlowTheme.of(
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
                                                        color:
                                                            FlutterFlowTheme.of(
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
                                                        Color(0xFFFBFAF9),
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
                                                        fontSize: 16.0,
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
                                                  .descripcionTextControllerValidator
                                                  .asValidator(context),
                                            ),
                                          ),
                                        ].divide(SizedBox(height: 8.0)),
                                      ),
                                    ),
                                    SizedBox(
                                      width: double.infinity,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.max,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Dirección *',
                                            style: FlutterFlowTheme.of(context)
                                                .bodyMedium
                                                .override(
                                                  font: GoogleFonts.inter(
                                                    fontWeight:
                                                        FontWeight.normal,
                                                    fontStyle:
                                                        FlutterFlowTheme.of(
                                                                context)
                                                            .bodyMedium
                                                            .fontStyle,
                                                  ),
                                                  fontSize: 16.0,
                                                  letterSpacing: 0.0,
                                                  fontWeight: FontWeight.normal,
                                                  fontStyle:
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .bodyMedium
                                                          .fontStyle,
                                                ),
                                          ),
                                          Container(
                                            width: MediaQuery.sizeOf(context)
                                                    .width *
                                                1.0,
                                            child: TextFormField(
                                              controller: _model
                                                  .direccionTextController,
                                              focusNode:
                                                  _model.direccionFocusNode,
                                              autofocus: false,
                                              obscureText: false,
                                              decoration: decorarInputHulp(
                                                  context,
                                                  InputDecoration(
                                                    isDense: true,
                                                    labelStyle: FlutterFlowTheme
                                                            .of(context)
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
                                                    hintText:
                                                        'Digite la dirección',
                                                    hintStyle: FlutterFlowTheme
                                                            .of(context)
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
                                                          color:
                                                              Color(0xFF8A8A8A),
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
                                                        color:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .alternate,
                                                        width: 0.5,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.0),
                                                    ),
                                                    focusedBorder:
                                                        OutlineInputBorder(
                                                      borderSide: BorderSide(
                                                        color:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .alternate,
                                                        width: 0.5,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.0),
                                                    ),
                                                    errorBorder:
                                                        OutlineInputBorder(
                                                      borderSide: BorderSide(
                                                        color:
                                                            FlutterFlowTheme.of(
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
                                                        color:
                                                            FlutterFlowTheme.of(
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
                                                        Color(0xFFFBFAF9),
                                                  ),
                                                  etiqueta: 'Dirección'),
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
                                                        fontSize: 16.0,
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
                                                  .direccionTextControllerValidator
                                                  .asValidator(context),
                                            ),
                                          ),
                                          SelectorUbicacionWidget(
                                            ciudadId: _model.ciudadSeleccValue,
                                            direccionActual: () => _model
                                                .direccionTextController.text,
                                            onCambio: (punto) =>
                                                _model.coordenadas = punto,
                                            // Al fijar el punto se rellena la
                                            // direccion con el nombre que le
                                            // da Google, para que el texto y
                                            // el punto no se contradigan.
                                            onDireccionSugerida: (valor) =>
                                                safeSetState(() => _model
                                                    .direccionTextController
                                                    ?.text = valor),
                                          ),
                                        ].divide(SizedBox(height: 8.0)),
                                      ),
                                    ),
                                  ].divide(SizedBox(height: 24.0)),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    0.0, 24.0, 0.0, 0.0),
                                child: Row(
                                  mainAxisSize: MainAxisSize.max,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Flexible(
                                      flex: 2,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.max,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Precio *',
                                            style: FlutterFlowTheme.of(context)
                                                .bodyMedium
                                                .override(
                                                  font: GoogleFonts.inter(
                                                    fontWeight:
                                                        FontWeight.normal,
                                                    fontStyle:
                                                        FlutterFlowTheme.of(
                                                                context)
                                                            .bodyMedium
                                                            .fontStyle,
                                                  ),
                                                  fontSize: 16.0,
                                                  letterSpacing: 0.0,
                                                  fontWeight: FontWeight.normal,
                                                  fontStyle:
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .bodyMedium
                                                          .fontStyle,
                                                ),
                                          ),
                                          Container(
                                            width: double.infinity,
                                            child: TextFormField(
                                              controller: _model
                                                  .preciobaseTextController,
                                              focusNode:
                                                  _model.preciobaseFocusNode,
                                              keyboardType: const TextInputType
                                                  .numberWithOptions(
                                                decimal: true,
                                              ),
                                              inputFormatters: [
                                                HulpNumericInput
                                                    .decimalFormatter,
                                              ],
                                              autofocus: false,
                                              obscureText: false,
                                              decoration: decorarInputHulp(
                                                  context,
                                                  InputDecoration(
                                                    isDense: true,
                                                    labelStyle: FlutterFlowTheme
                                                            .of(context)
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
                                                    hintText:
                                                        valueOrDefault<String>(
                                                      _model.precio,
                                                      '0',
                                                    ),
                                                    hintStyle: FlutterFlowTheme
                                                            .of(context)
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
                                                          color:
                                                              Color(0xFF8A8A8A),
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
                                                        color:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .alternate,
                                                        width: 0.5,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.0),
                                                    ),
                                                    focusedBorder:
                                                        OutlineInputBorder(
                                                      borderSide: BorderSide(
                                                        color:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .alternate,
                                                        width: 0.5,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.0),
                                                    ),
                                                    errorBorder:
                                                        OutlineInputBorder(
                                                      borderSide: BorderSide(
                                                        color:
                                                            FlutterFlowTheme.of(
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
                                                        color:
                                                            FlutterFlowTheme.of(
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
                                                        Color(0xFFFBFAF9),
                                                  ),
                                                  etiqueta: 'Precio'),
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
                                                        fontSize: 16.0,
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
                                                  .preciobaseTextControllerValidator
                                                  .asValidator(context),
                                            ),
                                          ),
                                        ].divide(SizedBox(height: 8.0)),
                                      ),
                                    ),
                                    Flexible(
                                      flex: 3,
                                      child: _buildPreciosAdicionalesSection(
                                          context),
                                    ),
                                  ].divide(SizedBox(width: 12.0)),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    0.0, 24.0, 0.0, 0.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.max,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: double.infinity,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.max,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Servicio *',
                                            style: FlutterFlowTheme.of(context)
                                                .bodyMedium
                                                .override(
                                                  font: GoogleFonts.inter(
                                                    fontWeight:
                                                        FontWeight.normal,
                                                    fontStyle:
                                                        FlutterFlowTheme.of(
                                                                context)
                                                            .bodyMedium
                                                            .fontStyle,
                                                  ),
                                                  fontSize: 16.0,
                                                  letterSpacing: 0.0,
                                                  fontWeight: FontWeight.normal,
                                                  fontStyle:
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .bodyMedium
                                                          .fontStyle,
                                                ),
                                          ),
                                          FutureBuilder<List<ServiciosRow>>(
                                            future: ServiciosTable().queryRows(
                                              queryFn: (q) => q,
                                            ),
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
                                              List<ServiciosRow>
                                                  servicioSeleccServiciosRowList =
                                                  snapshot.data!;

                                              return SearchableDropdown(
                                                values:
                                                    servicioSeleccServiciosRowList
                                                        .map((s) => s.id)
                                                        .toList(),
                                                labels:
                                                    servicioSeleccServiciosRowList
                                                        .map((s) =>
                                                            s.nombre ?? '')
                                                        .toList(),
                                                selectedValue:
                                                    _model.servicioSeleccValue,
                                                onChanged:
                                                    _seleccionarServicioManualmente,
                                                hint: 'Seleccione el servicio',
                                              );
                                            },
                                          ),
                                          Padding(
                                            padding:
                                                EdgeInsetsDirectional.fromSTEB(
                                                    0.0, 8.0, 0.0, 0.0),
                                            child: Text(
                                              'Ciudad*',
                                              style:
                                                  FlutterFlowTheme.of(context)
                                                      .bodyMedium
                                                      .override(
                                                        font: GoogleFonts.inter(
                                                          fontWeight:
                                                              FontWeight.normal,
                                                          fontStyle:
                                                              FlutterFlowTheme.of(
                                                                      context)
                                                                  .bodyMedium
                                                                  .fontStyle,
                                                        ),
                                                        fontSize: 16.0,
                                                        letterSpacing: 0.0,
                                                        fontWeight:
                                                            FontWeight.normal,
                                                        fontStyle:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .bodyMedium
                                                                .fontStyle,
                                                      ),
                                            ),
                                          ),
                                          FutureBuilder<List<CiudadesRow>>(
                                            future: CiudadesTable().queryRows(
                                              queryFn: (q) =>
                                                  q.eqOrNull('activo', true),
                                            ),
                                            builder: (context, snapshot) {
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
                                              List<CiudadesRow>
                                                  ciudadSeleccCiudadesRowList =
                                                  snapshot.data!;

                                              return SearchableDropdown(
                                                values:
                                                    ciudadSeleccCiudadesRowList
                                                        .map((c) => c.id)
                                                        .toList(),
                                                labels:
                                                    ciudadSeleccCiudadesRowList
                                                        .map((c) => c.nombre)
                                                        .toList(),
                                                selectedValue:
                                                    _model.ciudadSeleccValue,
                                                onChanged: (val) {
                                                  safeSetState(() => _model
                                                      .ciudadSeleccValue = val);
                                                },
                                                hint: 'Seleccione la ciudad',
                                              );
                                            },
                                          ),
                                        ].divide(SizedBox(height: 8.0)),
                                      ),
                                    ),
                                    SizedBox(
                                      width: double.infinity,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.max,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Fecha*',
                                            style: FlutterFlowTheme.of(context)
                                                .bodyMedium
                                                .override(
                                                  font: GoogleFonts.inter(
                                                    fontWeight:
                                                        FontWeight.normal,
                                                    fontStyle:
                                                        FlutterFlowTheme.of(
                                                                context)
                                                            .bodyMedium
                                                            .fontStyle,
                                                  ),
                                                  fontSize: 16.0,
                                                  letterSpacing: 0.0,
                                                  fontWeight: FontWeight.normal,
                                                  fontStyle:
                                                      FlutterFlowTheme.of(
                                                              context)
                                                          .bodyMedium
                                                          .fontStyle,
                                                ),
                                          ),
                                          ConstrainedBox(
                                            constraints:
                                                BoxConstraints(maxWidth: 480.0),
                                            child: FechaHoraSolicitudWidget(
                                              key: _fechaHoraKey,
                                              firstDate: getCurrentTimestamp,
                                              onDateChanged: (date) {
                                                _selectedServiceDate = date;
                                                _updateSelectedServiceDateTime();
                                              },
                                              onTimeChanged: (time) {
                                                _selectedServiceTime = time;
                                                _updateSelectedServiceDateTime();
                                              },
                                            ),
                                          ),
                                          if (_legacyDateTimePickerEnabled)
                                            InkWell(
                                              splashColor: Colors.transparent,
                                              focusColor: Colors.transparent,
                                              hoverColor: Colors.transparent,
                                              highlightColor:
                                                  Colors.transparent,
                                              onTap: () async {
                                                final _datePickedDate =
                                                    await showDatePicker(
                                                  context: context,
                                                  initialDate:
                                                      getCurrentTimestamp,
                                                  firstDate:
                                                      getCurrentTimestamp,
                                                  lastDate: DateTime(2050),
                                                  builder: (context, child) {
                                                    return wrapInMaterialDatePickerTheme(
                                                      context,
                                                      child!,
                                                      headerBackgroundColor:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .primary,
                                                      headerForegroundColor:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .info,
                                                      headerTextStyle:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .headlineLarge
                                                              .override(
                                                                font: GoogleFonts
                                                                    .interTight(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  fontStyle: FlutterFlowTheme.of(
                                                                          context)
                                                                      .headlineLarge
                                                                      .fontStyle,
                                                                ),
                                                                fontSize: 32.0,
                                                                letterSpacing:
                                                                    0.0,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                fontStyle: FlutterFlowTheme.of(
                                                                        context)
                                                                    .headlineLarge
                                                                    .fontStyle,
                                                              ),
                                                      pickerBackgroundColor:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .secondaryBackground,
                                                      pickerForegroundColor:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .primaryText,
                                                      selectedDateTimeBackgroundColor:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .primary,
                                                      selectedDateTimeForegroundColor:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .info,
                                                      actionButtonForegroundColor:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .primaryText,
                                                      iconSize: 24.0,
                                                    );
                                                  },
                                                );

                                                TimeOfDay? _datePickedTime;
                                                if (_datePickedDate != null) {
                                                  _datePickedTime =
                                                      await showTimePicker(
                                                    context: context,
                                                    initialTime:
                                                        TimeOfDay.fromDateTime(
                                                            getCurrentTimestamp),
                                                    builder: (context, child) {
                                                      return wrapInMaterialTimePickerTheme(
                                                        context,
                                                        child!,
                                                        headerBackgroundColor:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .primary,
                                                        headerForegroundColor:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .info,
                                                        headerTextStyle:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .headlineLarge
                                                                .override(
                                                                  font: GoogleFonts
                                                                      .interTight(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    fontStyle: FlutterFlowTheme.of(
                                                                            context)
                                                                        .headlineLarge
                                                                        .fontStyle,
                                                                  ),
                                                                  fontSize:
                                                                      32.0,
                                                                  letterSpacing:
                                                                      0.0,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  fontStyle: FlutterFlowTheme.of(
                                                                          context)
                                                                      .headlineLarge
                                                                      .fontStyle,
                                                                ),
                                                        pickerBackgroundColor:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .secondaryBackground,
                                                        pickerForegroundColor:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .primaryText,
                                                        selectedDateTimeBackgroundColor:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .primary,
                                                        selectedDateTimeForegroundColor:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .info,
                                                        actionButtonForegroundColor:
                                                            FlutterFlowTheme.of(
                                                                    context)
                                                                .primaryText,
                                                        iconSize: 24.0,
                                                      );
                                                    },
                                                  );
                                                }

                                                if (_datePickedDate != null &&
                                                    _datePickedTime != null) {
                                                  safeSetState(() {
                                                    _model.datePicked =
                                                        DateTime(
                                                      _datePickedDate.year,
                                                      _datePickedDate.month,
                                                      _datePickedDate.day,
                                                      _datePickedTime!.hour,
                                                      _datePickedTime.minute,
                                                    );
                                                  });
                                                } else if (_model.datePicked !=
                                                    null) {
                                                  safeSetState(() {
                                                    _model.datePicked =
                                                        getCurrentTimestamp;
                                                  });
                                                }
                                              },
                                              child: Container(
                                                width: double.infinity,
                                                padding: EdgeInsetsDirectional
                                                    .fromSTEB(
                                                        12.0, 13.0, 12.0, 13.0),
                                                decoration: BoxDecoration(
                                                  color: Color(0xFFFBFAF9),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          8.0),
                                                  border: Border.all(
                                                    color: FlutterFlowTheme.of(
                                                            context)
                                                        .alternate,
                                                    width: 0.5,
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        _model.datePicked !=
                                                                null
                                                            ? dateTimeFormat(
                                                                "d/M/yyyy  HH:mm",
                                                                _model
                                                                    .datePicked)
                                                            : 'Seleccione fecha y hora',
                                                        style: FlutterFlowTheme
                                                                .of(context)
                                                            .bodyMedium
                                                            .override(
                                                              font: GoogleFonts
                                                                  .inter(),
                                                              color: _model
                                                                          .datePicked !=
                                                                      null
                                                                  ? FlutterFlowTheme.of(
                                                                          context)
                                                                      .primaryText
                                                                  : Color(
                                                                      0xFF8A8A8A),
                                                              fontSize: 16.0,
                                                              letterSpacing:
                                                                  0.0,
                                                            ),
                                                      ),
                                                    ),
                                                    Icon(
                                                      Icons
                                                          .calendar_month_outlined,
                                                      color:
                                                          FlutterFlowTheme.of(
                                                                  context)
                                                              .secondaryText,
                                                      size: 20.0,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                        ].divide(SizedBox(height: 8.0)),
                                      ),
                                    ),
                                  ].divide(SizedBox(height: 24.0)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsetsDirectional.fromSTEB(
                              0.0, 24.0, 0.0, 0.0),
                          child: Row(
                            mainAxisSize: MainAxisSize.max,
                            children: [
                              Flexible(
                                flex: 3,
                                child: Column(
                                  mainAxisSize: MainAxisSize.max,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Notas',
                                      style: FlutterFlowTheme.of(context)
                                          .bodyMedium
                                          .override(
                                            font: GoogleFonts.inter(
                                              fontWeight: FontWeight.normal,
                                              fontStyle:
                                                  FlutterFlowTheme.of(context)
                                                      .bodyMedium
                                                      .fontStyle,
                                            ),
                                            fontSize: 16.0,
                                            letterSpacing: 0.0,
                                            fontWeight: FontWeight.normal,
                                            fontStyle:
                                                FlutterFlowTheme.of(context)
                                                    .bodyMedium
                                                    .fontStyle,
                                          ),
                                    ),
                                    Container(
                                      width: MediaQuery.sizeOf(context).width *
                                          1.0,
                                      child: TextFormField(
                                        controller: _model.notasTextController,
                                        focusNode: _model.notasFocusNode,
                                        autofocus: false,
                                        obscureText: false,
                                        decoration: decorarInputHulp(
                                            context,
                                            InputDecoration(
                                              isDense: true,
                                              labelStyle:
                                                  FlutterFlowTheme.of(context)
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
                                              hintText: 'Ingresa notas',
                                              hintStyle:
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
                                                        fontSize: 16.0,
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
                                              enabledBorder: OutlineInputBorder(
                                                borderSide: BorderSide(
                                                  color: FlutterFlowTheme.of(
                                                          context)
                                                      .alternate,
                                                  width: 0.5,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8.0),
                                              ),
                                              focusedBorder: OutlineInputBorder(
                                                borderSide: BorderSide(
                                                  color: FlutterFlowTheme.of(
                                                          context)
                                                      .alternate,
                                                  width: 0.5,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8.0),
                                              ),
                                              errorBorder: OutlineInputBorder(
                                                borderSide: BorderSide(
                                                  color: FlutterFlowTheme.of(
                                                          context)
                                                      .error,
                                                  width: 0.5,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8.0),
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
                                                    BorderRadius.circular(8.0),
                                              ),
                                              filled: true,
                                              fillColor: Color(0xFFFBFAF9),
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
                                              fontSize: 16.0,
                                              letterSpacing: 0.0,
                                              fontWeight:
                                                  FlutterFlowTheme.of(context)
                                                      .bodyMedium
                                                      .fontWeight,
                                              fontStyle:
                                                  FlutterFlowTheme.of(context)
                                                      .bodyMedium
                                                      .fontStyle,
                                            ),
                                        maxLines: 5,
                                        minLines: 5,
                                        cursorColor:
                                            FlutterFlowTheme.of(context)
                                                .primaryText,
                                        validator: _model
                                            .notasTextControllerValidator
                                            .asValidator(context),
                                      ),
                                    ),
                                  ].divide(SizedBox(height: 8.0)),
                                ),
                              ),
                            ].divide(SizedBox(width: 8.0)),
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional(0.0, 0.0),
                          child: Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 42.0, 0.0, 0.0),
                            child: FFButtonWidget(
                              onPressed: () async {
                                if (_model.formKey.currentState == null ||
                                    !_model.formKey.currentState!.validate()) {
                                  return;
                                }
                                if (_model.servicioSeleccValue == null) {
                                  return;
                                }
                                if (_model.ciudadSeleccValue == null ||
                                    _model.ciudadSeleccValue == '') {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Seleccione la ciudad'),
                                    ),
                                  );
                                  return;
                                }
                                if (!(_fechaHoraKey.currentState?.validate() ??
                                    false)) {
                                  return;
                                }
                                try {
                                  // El `ticket` lo autogenera la secuencia
                                  // `ticket_seq` (DEFAULT de la columna). Ya no se
                                  // calcula "último+1" aquí: ese cálculo manual
                                  // insertaba el ticket sin avanzar la secuencia,
                                  // la desincronizaba y rompía el agendamiento en
                                  // la app de usuarios (ver migración 0002).
                                  if (_model.proveedorSeleccionadoValue ==
                                          null ||
                                      _model.proveedorSeleccionadoValue == '') {
                                    await SolicitudesServicioTable().insert({
                                      'usuario_id':
                                          _model.usuarioSeleccionadoValue,
                                      'descripcion':
                                          _model.descripcionTextController.text,
                                      'ubicacion':
                                          _model.direccionTextController.text,
                                      'fecha': supaSerialize<DateTime>(
                                          functions.formatTimestamp(
                                              _model.datePicked!, true)),
                                      'hora': supaSerialize<PostgresTime>(
                                          PostgresTime(
                                              functions.formatTimestamp(
                                                  _model.datePicked!, false))),
                                      'precio': valueOrDefault<double>(
                                        _model.precioss?.firstOrNull?.precio,
                                        0.0,
                                      ),
                                      'estado': 'entrantes',
                                      'servicio_id': _model.servicioSeleccValue,
                                      'estado_pago': 'pendiente',
                                      'precio_base': valueOrDefault<double>(
                                        _model.precioss?.firstOrNull?.precio,
                                        0.0,
                                      ),
                                      'precio_adicionales': _model
                                          .preciosAdicionalesSolicitud
                                          .fold(0.0, (s, e) => s + e.total),
                                      'servicio_nombre':
                                          _model.precioss?.firstOrNull?.nombre,
                                      'tipo': 'externo',
                                      'informacion_adicional':
                                          _model.notasTextController.text,
                                      'ciudad_id': _model.ciudadSeleccValue,
                                      // Van juntas o no van: la restriccion
                                      // de la tabla rechaza media coordenada.
                                      'latitud': _model.coordenadas?.latitud,
                                      'longitud': _model.coordenadas?.longitud,
                                    });
                                  } else {
                                    await SolicitudesServicioTable().insert({
                                      'usuario_id':
                                          _model.usuarioSeleccionadoValue,
                                      'descripcion':
                                          _model.descripcionTextController.text,
                                      'ubicacion':
                                          _model.direccionTextController.text,
                                      'fecha': supaSerialize<DateTime>(
                                          functions.formatTimestamp(
                                              _model.datePicked!, true)),
                                      'hora': supaSerialize<PostgresTime>(
                                          PostgresTime(
                                              functions.formatTimestamp(
                                                  _model.datePicked!, false))),
                                      'precio': valueOrDefault<double>(
                                        _model.precioss?.firstOrNull?.precio,
                                        0.0,
                                      ),
                                      'estado': usaEstadosSprint3
                                          ? 'entrantes'
                                          : 'aceptadas',
                                      'servicio_id': _model.servicioSeleccValue,
                                      'estado_pago': 'pendiente',
                                      'precio_base': valueOrDefault<double>(
                                        _model.precioss?.firstOrNull?.precio,
                                        0.0,
                                      ),
                                      'precio_adicionales': _model
                                          .preciosAdicionalesSolicitud
                                          .fold(0.0, (s, e) => s + e.total),
                                      'servicio_nombre':
                                          _model.precioss?.firstOrNull?.nombre,
                                      'tipo': 'externo',
                                      'informacion_adicional':
                                          _model.notasTextController.text,
                                      'profesional_id':
                                          _model.proveedorSeleccionadoValue,
                                      'ciudad_id': _model.ciudadSeleccValue,
                                      // Van juntas o no van: la restriccion
                                      // de la tabla rechaza media coordenada.
                                      'latitud': _model.coordenadas?.latitud,
                                      'longitud': _model.coordenadas?.longitud,
                                    });
                                  }

                                  Navigator.pop(context);
                                  context.goNamed(SolicitudesWidget.routeName);
                                  safeSetState(() {});
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Error al crear la solicitud: $e',
                                        style: TextStyle(
                                          color: FlutterFlowTheme.of(context)
                                              .primaryText,
                                        ),
                                      ),
                                      duration: Duration(milliseconds: 4000),
                                      backgroundColor:
                                          FlutterFlowTheme.of(context).error,
                                    ),
                                  );
                                }
                              },
                              text: 'Continuar',
                              options: FFButtonOptions(
                                height: 48.0,
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    16.0, 0.0, 16.0, 0.0),
                                iconPadding: EdgeInsetsDirectional.fromSTEB(
                                    0.0, 0.0, 0.0, 0.0),
                                color: FlutterFlowTheme.of(context).primary,
                                textStyle: FlutterFlowTheme.of(context)
                                    .titleSmall
                                    .override(
                                      font: GoogleFonts.interTight(
                                        fontWeight: FontWeight.w500,
                                        fontStyle: FlutterFlowTheme.of(context)
                                            .titleSmall
                                            .fontStyle,
                                      ),
                                      color: Colors.white,
                                      letterSpacing: 0.0,
                                      fontWeight: FontWeight.w500,
                                      fontStyle: FlutterFlowTheme.of(context)
                                          .titleSmall
                                          .fontStyle,
                                    ),
                                elevation: 0.0,
                                borderRadius: BorderRadius.circular(8.0),
                              ),
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildPreciosAdicionalesSection(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Precios adicionales',
          style: FlutterFlowTheme.of(context).bodyMedium.override(
                font: GoogleFonts.inter(fontWeight: FontWeight.normal),
                fontSize: 16.0,
                letterSpacing: 0.0,
              ),
        ),
        Builder(
          builder: (context) => InkWell(
            splashColor: Colors.transparent,
            focusColor: Colors.transparent,
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            onTap: () async {
              await showMapSafeDialog<void>(
                context: context,
                builder: (dialogContext) => Dialog(
                  elevation: 0,
                  insetPadding:
                      EdgeInsets.symmetric(horizontal: 40.0, vertical: 24.0),
                  backgroundColor: Colors.transparent,
                  alignment: AlignmentDirectional(0.0, 0.0)
                      .resolve(Directionality.of(context)),
                  child: ItemWidget(
                    action: (item) async {
                      safeSetState(() {
                        _model.addToPreciosAdicionalesSolicitud(item);
                      });
                    },
                  ),
                ),
              );
            },
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Color(0xFFFBFAF9),
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(
                  color: FlutterFlowTheme.of(context).alternate,
                  width: 0.5,
                ),
              ),
              child: Padding(
                padding: EdgeInsets.all(12.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Agregar ítem',
                      style: FlutterFlowTheme.of(context).bodyMedium.override(
                            font: GoogleFonts.inter(),
                            color: Color(0xFF8A8A8A),
                            fontSize: 16.0,
                            letterSpacing: 0.0,
                          ),
                    ),
                    Icon(Icons.add_circle_outline,
                        color: FlutterFlowTheme.of(context).primary,
                        size: 20.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_model.preciosAdicionalesSolicitud.isNotEmpty)
          Builder(
            builder: (context) {
              final items = _model.preciosAdicionalesSolicitud.toList();
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(items.length, (i) {
                  final item = items[i];
                  return Row(
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: FlutterFlowTheme.of(context)
                                      .primaryBackground,
                                  borderRadius: BorderRadius.circular(4.0),
                                ),
                                child: Padding(
                                  padding: EdgeInsetsDirectional.fromSTEB(
                                      6.0, 2.0, 6.0, 2.0),
                                  child: Text(item.tipoItem,
                                      style: FlutterFlowTheme.of(context)
                                          .bodySmall
                                          .override(
                                              font: GoogleFonts.inter(),
                                              letterSpacing: 0.0)),
                                ),
                              ),
                              SizedBox(width: 6.0),
                              Flexible(
                                child: Text(item.descripcion,
                                    style: FlutterFlowTheme.of(context)
                                        .bodyMedium
                                        .override(
                                            font: GoogleFonts.inter(),
                                            letterSpacing: 0.0)),
                              ),
                            ]),
                            Text(
                              functions.formatPrices(item.total),
                              style: FlutterFlowTheme.of(context)
                                  .bodyMedium
                                  .override(
                                    font: GoogleFonts.inter(
                                        fontWeight: FontWeight.w600),
                                    color: FlutterFlowTheme.of(context).primary,
                                    letterSpacing: 0.0,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        splashColor: Colors.transparent,
                        onTap: () async {
                          _model
                              .removeAtIndexFromPreciosAdicionalesSolicitud(i);
                          safeSetState(() {});
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: Color(0xFFD80715),
                            borderRadius: BorderRadius.circular(4.0),
                          ),
                          child: Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                                8.0, 4.0, 8.0, 4.0),
                            child: Icon(
                              Icons.delete_forever,
                              color: FlutterFlowTheme.of(context)
                                  .secondaryBackground,
                              size: 16.0,
                            ),
                          ),
                        ),
                      ),
                    ].divide(SizedBox(width: 12.0)),
                  );
                }).divide(SizedBox(height: 8.0)),
              );
            },
          ),
        if (_model.preciosAdicionalesSolicitud.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total adicionales:',
                  style: FlutterFlowTheme.of(context).bodyMedium.override(
                      font: GoogleFonts.inter(fontWeight: FontWeight.w500),
                      letterSpacing: 0.0,
                      fontWeight: FontWeight.w500)),
              Text(
                functions.formatPrices(_model.preciosAdicionalesSolicitud
                    .fold(0.0, (s, e) => s + e.total)),
                style: FlutterFlowTheme.of(context).bodyMedium.override(
                    font: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    color: FlutterFlowTheme.of(context).primary,
                    letterSpacing: 0.0,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
      ].divide(SizedBox(height: 8.0)),
    );
  }

  InputDecoration _fieldDecoration(BuildContext context, String hint) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: FlutterFlowTheme.of(context).bodyMedium.override(
            font: GoogleFonts.inter(),
            color: Color(0xFF8A8A8A),
            fontSize: 16.0,
            letterSpacing: 0.0,
          ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(
            color: FlutterFlowTheme.of(context).alternate, width: 0.5),
        borderRadius: BorderRadius.circular(8.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide:
            BorderSide(color: FlutterFlowTheme.of(context).primary, width: 1.0),
        borderRadius: BorderRadius.circular(8.0),
      ),
      errorBorder: OutlineInputBorder(
        borderSide:
            BorderSide(color: FlutterFlowTheme.of(context).error, width: 0.5),
        borderRadius: BorderRadius.circular(8.0),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderSide:
            BorderSide(color: FlutterFlowTheme.of(context).error, width: 0.5),
        borderRadius: BorderRadius.circular(8.0),
      ),
      filled: true,
      fillColor: Color(0xFFFBFAF9),
      contentPadding: EdgeInsetsDirectional.fromSTEB(12.0, 14.0, 12.0, 14.0),
    );
  }
}
