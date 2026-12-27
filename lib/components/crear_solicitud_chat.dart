part of 'crear_solicitud_widget.dart';

class _BorradorSolicitudChat {
  final texto = TextEditingController();
  final aplicados = <String, Object?>{};
  final revisar = <String>{};
  final pendientes = <String, String>{};
  final servicios = <DateTime, ServiciosRow>{};
  final horas = <DateTime, TimeOfDay>{};
  final duraciones = <DateTime, String?>{};
  List<ServiciosRow> opciones = [];
  List<UsuariosRow> clientes = [];
  Map<String, String> profesionales = {};
  (String, String)? contextoProfesionales;
  String? nombre,
      telefono,
      direccion,
      servicio,
      profesional,
      profesionalResuelta,
      aviso;
  bool mismaProfesional = false;
  bool procesando = false;
  bool conflicto = false;
  bool fechasPendientes = false;
  bool lecturaSolicitada = false;
  int revision = 0;
}

extension _CrearSolicitudChat on _CrearSolicitudWidgetState {
  Map<String, Object?> _valoresFormularioChat() => {
        'cliente': _model.usuarioSeleccionadoValue,
        'ciudad': _model.ciudadSeleccValue,
        'direccion': _model.direccionTextController.text,
        'servicio': _model.servicioSeleccValue,
        'hora': formatHoraSolicitud(_selectedServiceTime),
        'fecha': _fechas.map(claveDiaAgenda).join(','),
        'descripcion': _model.descripcionTextController.text,
        'notas': _model.notasTextController.text,
        'profesional': _model.proveedorSeleccionadoValue,
        'asignacion': _tipoAsignacionSeleccionada,
      };

  String _normalizarChat(String texto) => texto
      .toLowerCase()
      .replaceAllMapped(
          RegExp('[áéíóúüñ]'),
          (m) => {
                'á': 'a',
                'é': 'e',
                'í': 'i',
                'ó': 'o',
                'ú': 'u',
                'ü': 'u',
                'ñ': 'n',
              }[m[0]]!)
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  String _ciudadChat(String texto) =>
      _normalizarChat(texto).replaceFirst(RegExp(r' d c$'), '');

  int? _duracionChat(String? valor) {
    final m =
        RegExp(r'^(\d{1,2})(?:\s*(?:h|hr|hrs|horas?))?$', caseSensitive: false)
            .firstMatch(valor?.trim() ?? '');
    return m == null ? null : int.parse(m[1]!);
  }

  ({int? horas, bool conflicto}) _duracionServicioChat(ServiciosRow servicio) {
    final m = RegExp(r'(\d{1,2})\s*(?:h\b|horas?\b)', caseSensitive: false)
        .firstMatch(servicio.nombre);
    final nombre = m == null ? null : int.tryParse(m[1]!);
    final tiempo = _duracionChat(servicio.tiempo);
    return (
      horas: tiempo ?? nombre,
      conflicto: tiempo != null && nombre != null && tiempo != nombre
    );
  }

  ({List<ServiciosRow> opciones, bool revisar}) _coincidenciasServicio(
      List<ServiciosRow> catalogo, String? texto, Object? sugerencias) {
    final activos = catalogo.where((s) => s.estado == 'activo').toList();
    if (sugerencias is Map && sugerencias['ids'] is List) {
      final porId = {for (final servicio in activos) servicio.id: servicio};
      final ids = (sugerencias['ids'] as List).whereType<String>().toSet();
      return (
        opciones: ids.map((id) => porId[id]).whereType<ServiciosRow>().toList(),
        revisar: sugerencias['revisar'] != false
      );
    }

    final nombre = _normalizarChat(texto ?? '');
    if (nombre.isEmpty) return (opciones: [], revisar: false);
    final exactos =
        activos.where((s) => _normalizarChat(s.nombre) == nombre).toList();
    if (exactos.isNotEmpty) return (opciones: exactos, revisar: false);
    final resultados = activos
        .where((s) => RegExp('(?:^| )${RegExp.escape(nombre)}(?: |\$)')
            .hasMatch(_normalizarChat(s.nombre)))
        .toList();
    final jornadas = resultados
        .where((s) => _normalizarChat(s.nombre).startsWith('$nombre jornada '))
        .toList();
    return (
      opciones: jornadas.isNotEmpty ? jornadas : resultados,
      revisar: false
    );
  }

  ServiciosRow? _servicioDetectado(
      ({List<ServiciosRow> opciones, bool revisar}) coincidencias,
      String? horas) {
    if (coincidencias.revisar) return null;
    final horasNumero = _duracionChat(horas);
    final compatibles = coincidencias.opciones.where((s) {
      final duracion = _duracionServicioChat(s);
      return !duracion.conflicto &&
          (horasNumero == null || duracion.horas == horasNumero);
    }).toList();
    return compatibles.length == 1 ? compatibles.first : null;
  }

  ServiciosRow? _jornadaEstandarLimpieza(
      List<ServiciosRow> catalogo, int horas) {
    final nombre = 'limpieza jornada de $horas horas';
    final opciones = catalogo
        .where(
            (s) => s.estado == 'activo' && _normalizarChat(s.nombre) == nombre)
        .toList();
    if (opciones.length != 1) return null;
    final duracion = _duracionServicioChat(opciones.single);
    return !duracion.conflicto && duracion.horas == horas
        ? opciones.single
        : null;
  }

  void _cambioTextoChat(String _) {
    _chat.revision++;
    setState(() => _chat.procesando = false);
  }

  Future<List<UsuariosRow>> _buscarClientesChat(
      String? telefono, String? nombre) async {
    final repo = DireccionesClienteRepository();
    final termino = telefono ?? nombre;
    if (termino == null || termino.isEmpty) return [];
    final resultados = <UsuariosRow>[];
    UsuariosRow? anterior;
    while (true) {
      final pagina = await repo.buscarClientes(termino, desde: anterior);
      resultados.addAll(pagina.take(8));
      if (pagina.length <= 8 || anterior?.id == pagina[7].id) break;
      anterior = pagina[7];
    }
    return resultados;
  }

  Future<void> _leerTextoChat() async {
    final texto = _chat.texto.text.trim();
    if (texto.isEmpty || _bloquearDatos) return;
    final revision = ++_chat.revision;
    final antes = _valoresFormularioChat();
    setState(() {
      _chat.lecturaSolicitada = true;
      _chat.procesando = true;
      _chat.aviso = null;
      _chat.profesionales = {};
    });
    try {
      final respuesta = await SupaFlow.client.functions.invoke(
        'extraer-solicitud-texto',
        body: {'texto': texto},
      );
      if (!mounted || revision != _chat.revision || _bloquearDatos) return;
      final data = Map<String, dynamic>.from(respuesta.data as Map);
      final campos = data['campos'] as Map;
      String? valor(String campo) =>
          (campos[campo] as Map?)?['valor'] as String?;
      bool revisar(String campo) => (campos[campo] as Map?)?['revisar'] == true;
      final telefono = valor('telefono');
      final nombre = valor('cliente');
      final direccion = valor('direccion');
      final ciudad = valor('ciudad');
      final servicio = valor('servicio');
      final profesional = valor('profesional');
      final coincidencias = await _buscarClientesChat(telefono, nombre);
      final exactos = telefono == null
          ? <UsuariosRow>[]
          : coincidencias
              .where((c) =>
                  c.telefono != null &&
                  normalizarCelularCliente(c.telefono!) ==
                      normalizarCelularCliente(telefono))
              .toList();
      final cliente = exactos.length == 1 ? exactos.single : null;
      final proveedorSugeridoPorHistorialAntes = _proveedorSugeridoPorHistorial;
      final actualesAntesDeLeer = _valoresFormularioChat();
      bool campoDisponible(String campo) {
        final valor = actualesAntesDeLeer[campo];
        return valor == antes[campo] &&
            (valor == null || valor == '' || valor == _chat.aplicados[campo]);
      }

      final reemplazarCliente = campoDisponible('cliente') &&
          campoDisponible('direccion') &&
          campoDisponible('ciudad');
      final clienteId = reemplazarCliente && cliente != null
          ? cliente.id
          : _model.usuarioSeleccionadoValue;
      final repositorio = DireccionesClienteRepository();
      final resultados = await Future.wait([
        _consultarServiciosDisponibles(),
        _consultarCiudadesActivas(),
        clienteId == null
            ? Future.value(<DireccionCliente>[])
            : repositorio.cargar(clienteId),
      ]);
      if (!mounted || revision != _chat.revision || _bloquearDatos) return;
      final catalogo = resultados[0] as List<ServiciosRow>;
      final ciudades = resultados[1] as List<CiudadesRow>;
      final direcciones = resultados[2] as List<DireccionCliente>;
      final candidatasCiudad = ciudades
          .where((c) =>
              ciudad != null && _ciudadChat(ciudad) == _ciudadChat(c.nombre))
          .toList();
      final ciudadId =
          candidatasCiudad.length == 1 ? candidatasCiudad.single.id : null;
      final actuales = _valoresFormularioChat();
      bool puede(String campo) =>
          actuales[campo] == antes[campo] &&
          (actuales[campo] == null ||
              actuales[campo] == '' ||
              (_chat.aplicados.containsKey(campo) &&
                  actuales[campo] == _chat.aplicados[campo]) ||
              (campo == 'profesional' &&
                  proveedorSugeridoPorHistorialAntes &&
                  !_proveedorEditadoManualmente) ||
              (campo == 'asignacion' && _tipoAsignacionSugeridoPorHistorial));
      if (data['conflicto'] == true) {
        setState(() {
          _chat.conflicto = true;
          _chat.aviso = data['aviso'] as String? ??
              'El chat contiene datos incompatibles. Corrige el texto o completa el formulario manualmente.';
        });
        return;
      }
      final profesionalAplicable = puede('profesional');
      final asignacionAplicable = puede('asignacion');
      final proveedorAutomatico = _chat.aplicados.containsKey('profesional') ||
          (profesional != null && proveedorSugeridoPorHistorialAntes);
      if (profesionalAplicable &&
          proveedorAutomatico &&
          !_proveedorEditadoManualmente) {
        _limpiarProfesionalSugeridoAutomaticamente();
      }

      if (cliente != null &&
          _model.usuarioSeleccionadoValue != cliente.id &&
          puede('cliente') &&
          puede('direccion') &&
          puede('ciudad')) {
        _seleccionarCliente(cliente, sugerirCiudad: false);
        _revisionHistorial++;
        _revisionDirecciones++;
        _chat.aplicados['cliente'] = cliente.id;
      } else if (cliente == null &&
          puede('cliente') &&
          _chat.aplicados.containsKey('cliente')) {
        final ciudadManual = puede('ciudad') ? null : _model.ciudadSeleccValue;
        final direccionManual =
            puede('direccion') ? '' : _model.direccionTextController.text;
        _limpiarClienteSeleccionado();
        _chat.aplicados.remove('cliente');
        _model.ciudadSeleccValue = ciudadManual;
        _model.direccionTextController.text = direccionManual;
      }

      final filas = data['fechas'] as List? ?? [];
      final coincidenciasComunes = data['coincidencias_servicio'];
      final coincidenciasUnicaFecha = filas.length == 1 && filas.single is Map
          ? (filas.single as Map)['coincidencias_servicio']
          : null;
      final coincidenciasServicio = _coincidenciasServicio(
          catalogo, servicio, coincidenciasUnicaFecha ?? coincidenciasComunes);
      final opciones = coincidenciasServicio.opciones;
      final asignado =
          _servicioDetectado(coincidenciasServicio, valor('duracion'));
      final fechas = <DateTime>{};
      final servicios = <DateTime, ServiciosRow>{};
      final horas = <DateTime, TimeOfDay>{};
      final duraciones = <DateTime, String?>{};
      bool fechasPendientes = false;
      bool revisarFecha = false;
      final hoy = claveDiaAgenda(diaBogota(DateTime.now()));
      for (final item in filas.whereType<Map>()) {
        final dia = item['fecha'] as String?;
        final fecha = dia == null || dia.compareTo(hoy) < 0
            ? null
            : DateTime.tryParse(dia);
        if (fecha == null) {
          fechasPendientes = true;
          continue;
        }
        final local = DateUtils.dateOnly(fecha);
        fechas.add(local);
        final jornada = item['duracion'] as String? ??
            (filas.length == 1 ? valor('duracion') : null);
        final servicioFecha = item['servicio'] as String?;
        final nombreFecha = servicioFecha ?? servicio;
        final horasJornada = _duracionChat(jornada);
        final limpiezaGeneral = RegExp(
                '^(?:limpieza|limpieza general)(?: (?:jornada de )?$horasJornada *horas?)?\$')
            .hasMatch(_normalizarChat(nombreFecha ?? ''));
        final candidato =
            filas.length > 1 && horasJornada != null && limpiezaGeneral
                ? _jornadaEstandarLimpieza(catalogo, horasJornada)
                : _servicioDetectado(
                    _coincidenciasServicio(
                        catalogo,
                        nombreFecha,
                        item['coincidencias_servicio'] ??
                            (servicioFecha == null || servicioFecha == servicio
                                ? coincidenciasComunes
                                : null)),
                    jornada);
        if (candidato != null) servicios[local] = candidato;
        final hora = _horaChat(item['hora'] as String? ?? valor('hora'));
        if (hora != null) horas[local] = TimeOfDay.fromDateTime(hora);
        duraciones[local] = jornada;
        revisarFecha |= item['revisar'] == true;
      }
      final fechasAplicables = puede('fecha');
      final servicioAplicable = puede('servicio');
      final horaAplicable = puede('hora');
      if (fechasAplicables && fechas.isNotEmpty) {
        _actualizarFechas(fechas, repetirCadaSemana: false);
        _fechaHoraKey.currentState?.mostrarMes(_fechas.first);
        _chat.aplicados['fecha'] = _valoresFormularioChat()['fecha'];
      } else if (fechasAplicables && _chat.aplicados.containsKey('fecha')) {
        _actualizarFechas({}, repetirCadaSemana: false);
        _chat.aplicados.remove('fecha');
      }
      final servicioInicial = filas.length == 1 && servicios.isNotEmpty
          ? servicios.values.first
          : (servicios.length == fechas.length &&
                  servicios.isNotEmpty &&
                  servicios.values.map((s) => s.id).toSet().length == 1
              ? servicios.values.first
              : (filas.length > 1 ? null : asignado));
      final horaInicial = horas.values.toSet().length == 1
          ? DateTime(
              1970, 1, 1, horas.values.first.hour, horas.values.first.minute)
          : (horas.isEmpty ? _horaChat(valor('hora')) : null);
      if (servicioAplicable && servicioInicial != null) {
        _seleccionarServicioManualmente(servicioInicial.id, desdeChat: true);
        _chat.aplicados['servicio'] = servicioInicial.id;
      } else if (servicioAplicable && _model.servicioSeleccValue != null) {
        _seleccionarServicioManualmente(null, desdeChat: true);
        _chat.aplicados.remove('servicio');
      }
      if (horaAplicable && horaInicial != null) {
        _aplicarHoraChat(horaInicial);
        _chat.aplicados['hora'] = formatHoraSolicitud(horaInicial);
      } else if (horaAplicable &&
          (horas.values.toSet().length > 1 ||
              _chat.aplicados.containsKey('hora'))) {
        _fechaHoraKey.currentState?.actualizarHora(null);
        _selectedServiceTime = null;
        _model.datePicked = null;
        _chat.aplicados.remove('hora');
      }
      if (puede('ciudad') && ciudadId != null) {
        _seleccionarCiudadManualmente(ciudadId, desdeChat: true);
        _chat.aplicados['ciudad'] = ciudadId;
      } else if (puede('ciudad') && _chat.aplicados.containsKey('ciudad')) {
        _seleccionarCiudadManualmente(null);
        _chat.aplicados.remove('ciudad');
      }
      if (puede('direccion') && direccion != null) {
        final comparables = direcciones
            .where((d) =>
                d.usuarioId == _model.usuarioSeleccionadoValue &&
                d.ciudadId == _model.ciudadSeleccValue &&
                _normalizarChat(d.completa) == _normalizarChat(direccion))
            .toList();
        if (comparables.length == 1) {
          _aplicarDireccionGuardada(comparables.single);
        } else {
          _marcarDireccionComoManual();
          _model.direccionTextController.text = direccion;
          _model.coordenadas = null;
          _revisionMapa++;
        }
        _chat.aplicados['direccion'] = _model.direccionTextController.text;
      } else if (puede('direccion') &&
          _chat.aplicados.containsKey('direccion')) {
        _model.direccionTextController?.clear();
        _marcarDireccionComoManual();
        _chat.aplicados.remove('direccion');
      }
      if (puede('descripcion') && valor('descripcion') != null) {
        _model.descripcionTextController.text = valor('descripcion')!;
        _chat.aplicados['descripcion'] = valor('descripcion');
      } else if (puede('descripcion') &&
          _chat.aplicados.containsKey('descripcion')) {
        _model.descripcionTextController?.clear();
        _chat.aplicados.remove('descripcion');
      }
      final notas = [
        if (profesional != null) 'Prefiere a $profesional.',
        if (data['misma_proveedora'] == true)
          'Prefiere la misma persona para todas las fechas.',
        if (valor('pago') != null)
          'Prefiere pagar con ${valor('pago')!.toLowerCase()}.',
      ].join(' ');
      if (puede('notas') && notas.isNotEmpty) {
        _model.notasTextController.text = notas;
        _chat.aplicados['notas'] = notas;
      } else if (puede('notas') && _chat.aplicados.containsKey('notas')) {
        _model.notasTextController?.clear();
        _chat.aplicados.remove('notas');
      }
      setState(() {
        _chat.conflicto = false;
        _chat.aviso = data['aviso'] as String?;
        _chat.telefono = telefono;
        _chat.nombre = nombre;
        _chat.direccion = direccion;
        _chat.profesional = profesional;
        _chat.mismaProfesional = data['misma_proveedora'] == true;
        _chat.clientes = exactos.isEmpty ? coincidencias : exactos;
        _chat.servicio = servicio;
        _chat.opciones = opciones;
        _chat.fechasPendientes =
            fechasAplicables && (fechasPendientes || filas.isEmpty);
        _chat.pendientes.clear();
        _chat.revisar.clear();
        if (fechasAplicables) {
          _chat.duraciones
            ..clear()
            ..addAll(duraciones);
          if (servicioAplicable) {
            _chat.servicios
              ..clear()
              ..addAll(servicios);
          }
          if (horaAplicable) {
            _chat.horas
              ..clear()
              ..addAll(horas);
          }
        }
        if (revisarFecha && fechasAplicables) _chat.revisar.add('fecha');
        if (revisar('hora') && horaAplicable) _chat.revisar.add('fecha');
        if (ciudadId != null && revisar('ciudad') && puede('ciudad')) {
          _chat.revisar.add('ciudad');
        }
        if (direccion != null && revisar('direccion') && puede('direccion')) {
          _chat.revisar.add('direccion');
        }
        if (valor('descripcion') != null &&
            revisar('descripcion') &&
            puede('descripcion')) {
          _chat.revisar.add('descripcion');
        }
        if (servicioInicial != null &&
            revisar('servicio') &&
            servicioAplicable) {
          _chat.revisar.add('servicio');
        }
        if (_model.usuarioSeleccionadoValue == null) {
          _chat.pendientes['cliente'] = 'Selecciona o crea el cliente.';
        }
        if (cliente != null &&
            _model.usuarioSeleccionadoValue != null &&
            _model.usuarioSeleccionadoValue != cliente.id) {
          _chat.revisar.add('cliente');
        }
        if (_model.ciudadSeleccValue == null) {
          _chat.pendientes['ciudad'] = 'Selecciona la ciudad.';
        }
        if (_model.direccionTextController.text.trim().isEmpty) {
          _chat.pendientes['direccion'] = 'Indica la dirección.';
        }
        if (_model.descripcionTextController.text.trim().isEmpty) {
          _chat.pendientes['descripcion'] = 'Indica la descripción.';
        }
        if (_chat.fechasPendientes ||
            (_selectedServiceTime == null &&
                (_fechas.isEmpty || !_fechas.every(_chat.horas.containsKey)))) {
          _chat.pendientes['fecha'] =
              'Revisa las fechas y la hora solicitadas.';
        }
        if (_model.servicioSeleccValue == null &&
            (_fechas.isEmpty || !_fechas.every(_chat.servicios.containsKey))) {
          if (opciones.any((s) => _duracionServicioChat(s).conflicto)) {
            _chat.pendientes['servicio'] =
                'Revisa la duración: el nombre y la duración del catálogo difieren.';
          } else if (coincidenciasServicio.revisar && opciones.isNotEmpty) {
            _chat.pendientes['servicio'] =
                'Confirma una coincidencia del catálogo.';
          } else {
            _chat.pendientes['servicio'] = opciones.isNotEmpty &&
                    valor('duracion') == null &&
                    duraciones.values.every((d) => d == null)
                ? 'El chat no dice la duración:'
                : 'Selecciona el servicio y la jornada.';
          }
        }
        if (profesional != null || _chat.mismaProfesional) {
          _chat.revisar.add('profesional');
        }
      });
      if (_datosServicioCiudadChatSinConfirmar) {
        setState(_limpiarProfesionalSugeridoAutomaticamente);
      } else if (profesional != null &&
          profesionalAplicable &&
          (asignacionAplicable || _tipoAsignacionSeleccionada == 'directa')) {
        await _sugerirProfesionalDelChat(profesional, revision);
      }
    } catch (_) {
      if (mounted && revision == _chat.revision) {
        setState(() => _chat.aviso =
            'No se pudo leer el chat. Puedes completar el formulario manualmente.');
      }
    } finally {
      if (mounted && revision == _chat.revision) {
        setState(() => _chat.procesando = false);
      }
    }
  }

  DateTime? _horaChat(String? hora) {
    final m = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(hora ?? '');
    return m == null
        ? null
        : DateTime(1970, 1, 1, int.parse(m[1]!), int.parse(m[2]!));
  }

  Set<String> get _serviciosParaProfesionalDelChat {
    final servicio = _model.servicioSeleccValue;
    return {
      if (servicio != null) servicio,
      if (_serviciosChatCompletos)
        for (final fecha in _fechas) _chat.servicios[fecha]!.id,
    };
  }

  (String, String)? get _contextoProfesionalDelChat {
    final ciudad = _model.ciudadSeleccValue;
    final servicios = _serviciosParaProfesionalDelChat;
    if (ciudad == null ||
        servicios.isEmpty ||
        _datosServicioCiudadChatSinConfirmar) {
      return null;
    }
    return (ciudad, (servicios.toList()..sort()).join(','));
  }

  Map<String, String> get _profesionalesDelChat =>
      _chat.contextoProfesionales == _contextoProfesionalDelChat
          ? _chat.profesionales
          : const {};

  Future<void> _sugerirProfesionalDelChat(String nombre, int revision) async {
    if (!mounted) return;
    setState(_limpiarProfesionalSugeridoAutomaticamente);
    final contexto = _contextoProfesionalDelChat;
    final asignacionInicial = _tipoAsignacionSeleccionada;
    if (contexto == null) return;
    final servicios = _serviciosParaProfesionalDelChat;
    bool vigente() =>
        mounted &&
        _chat.revision == revision &&
        !_bloquearDatos &&
        _contextoProfesionalDelChat == contexto &&
        _tipoAsignacionSeleccionada == asignacionInicial &&
        !_proveedorEditadoManualmente;

    if (!vigente()) return;
    final opciones =
        await Future.wait(servicios.map(_consultarProfesionalesDisponibles));
    if (!vigente()) return;
    final buscado = _normalizarChat(nombre);
    final coincidencias = opciones.first.where((p) {
      final id = p.profesionalId;
      final n = _normalizarChat(p.nombreVisible);
      return id != null &&
          (n == buscado || n.startsWith('$buscado ')) &&
          opciones
              .every((lista) => lista.any((item) => item.profesionalId == id));
    }).fold(<String, String>{},
        (resultado, p) => resultado..[p.profesionalId!] = p.nombreVisible);
    setState(() {
      _chat.profesionales = {};
      if (coincidencias.length == 1) {
        final opcion = coincidencias.entries.single;
        _aplicarProfesionalDelChat(opcion.key, opcion.value, confirmado: false);
      } else if (coincidencias.length > 1) {
        _chat.contextoProfesionales = contexto;
        _chat.profesionales = coincidencias;
        if (_chat.aplicados['asignacion'] == _tipoAsignacionSeleccionada &&
            _tipoAsignacionSeleccionada == 'directa') {
          _tipoAsignacionSeleccionada = null;
          _model.proveedorSeleccionadoValue = null;
          _chat.profesionalResuelta = null;
          _chat.aplicados.remove('asignacion');
          _chat.aplicados.remove('profesional');
        }
      }
    });
  }

  void _limpiarProfesionalSugeridoAutomaticamente() {
    if (_proveedorEditadoManualmente) return;
    if (_chat.aplicados.containsKey('profesional') ||
        _proveedorSugeridoPorHistorial) {
      _model.proveedorSeleccionadoValue = null;
      _proveedorSugeridoPorHistorial = false;
      _chat.profesionalResuelta = null;
      _chat.aplicados.remove('profesional');
    }
    final asignacionAutomatica = _tipoAsignacionSugeridoPorHistorial ||
        (_chat.aplicados.containsKey('asignacion') &&
            _chat.aplicados['asignacion'] == _tipoAsignacionSeleccionada);
    if (asignacionAutomatica) {
      _tipoAsignacionSeleccionada = null;
      _tipoAsignacionSugeridoPorHistorial = false;
      _chat.aplicados.remove('asignacion');
    }
  }

  void _elegirProfesionalDelChat(String id) {
    final nombre = _profesionalesDelChat[id];
    if (nombre == null || _bloquearDatos || _chat.procesando) return;
    setState(() => _aplicarProfesionalDelChat(id, nombre, confirmado: true));
  }

  void _aplicarProfesionalDelChat(String id, String nombre,
      {required bool confirmado}) {
    _tipoAsignacionSeleccionada = 'directa';
    _tipoAsignacionSugeridoPorHistorial = false;
    _model.proveedorSeleccionadoValue = id;
    _proveedorSugeridoPorHistorial = false;
    _chat.profesionalResuelta = nombre;
    _chat.profesionales = {};
    if (confirmado) {
      _proveedorEditadoManualmente = true;
      _chat.revisar.remove('profesional');
      _chat.aplicados.remove('asignacion');
      _chat.aplicados.remove('profesional');
    } else {
      _chat.revisar.add('profesional');
      _chat.aplicados['asignacion'] = 'directa';
      _chat.aplicados['profesional'] = id;
    }
  }

  Future<void> _altaClienteDesdeChat() async {
    final repo = DireccionesClienteRepository();
    final resultado = await showDialog<ResultadoQuickAdd>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AgregarDireccionClienteWidget(
        usuarioId: '',
        nombreCliente: '',
        repository: repo,
        quickAdd: QuickAddClienteRepository(),
        nombreCompletoInicial: _chat.nombre ?? '',
        telefonoInicial: _chat.telefono ?? '',
        ciudadInicial: _model.ciudadSeleccValue,
        direccionInicial: _chat.direccion ?? '',
      ),
    );
    if (!mounted || resultado == null) return;
    _elegirClienteDesdeChat(resultado.cliente, direccion: resultado.direccion);
  }

  void _elegirClienteDesdeChat(UsuariosRow cliente,
      {DireccionCliente? direccion}) {
    final ciudad = _model.ciudadSeleccValue;
    final ubicacion = _model.direccionTextController.text;
    _seleccionarCliente(cliente, sugerirCiudad: false);
    if (direccion != null) {
      _aplicarDireccionGuardada(direccion);
    } else {
      _model.ciudadSeleccValue = ciudad;
      _model.direccionTextController.text = ubicacion;
    }
    setState(() {
      _revisionHistorial++;
      _revisionDirecciones++;
      _chat.pendientes.remove('cliente');
      _chat.revisar.remove('cliente');
      _chat.aplicados.remove('cliente');
    });
  }

  void _aplicarHoraChat(DateTime hora) {
    _fechaHoraKey.currentState?.actualizarHora(hora);
    _selectedServiceTime = hora;
    _model.datePicked = _fechaHoraSeleccionada;
  }

  void _elegirJornadaDelChat(ServiciosRow opcion) {
    if (_esLote && _chat.servicios.isNotEmpty) {
      setState(() {
        for (final fecha in _fechas) {
          _chat.servicios.putIfAbsent(fecha, () => opcion);
        }
        _chat.pendientes.remove('servicio');
        _chat.revisar.remove('servicio');
      });
      _reevaluarProfesionalDelChat();
      return;
    }
    _seleccionarServicioManualmente(opcion.id);
  }

  void _reevaluarProfesionalDelChat() {
    final profesional = _chat.profesional;
    if (profesional != null &&
        !_proveedorEditadoManualmente &&
        (_tipoAsignacionSeleccionada == null ||
            _tipoAsignacionSeleccionada == _chat.aplicados['asignacion'])) {
      unawaited(_sugerirProfesionalDelChat(profesional, _chat.revision)
          .catchError((Object _) {}));
    }
  }

  Widget _marcarCampoChat(String clave, Widget hijo, {String? pendiente}) {
    final falta = pendiente ?? _chat.pendientes[clave];
    final revisar = _chat.revisar.contains(clave);
    if (falta == null && !revisar) return hijo;
    final fondo =
        falta != null ? const Color(0xFFFFF3F1) : const Color(0xFFFFFAEB);
    final borde =
        falta != null ? const Color(0xFFCF8B87) : const Color(0xFFD7B163);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
          color: fondo,
          border: Border.all(color: borde),
          borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          hijo,
          if (falta != null)
            Text('Falta · $falta', style: TextStyle(color: Colors.red.shade900))
          else
            Row(
              children: [
                const Expanded(child: Text('Revisar')),
                TextButton(
                  onPressed: () {
                    setState(() => _chat.revisar.remove(clave));
                    if (clave == 'servicio' || clave == 'ciudad') {
                      _reevaluarProfesionalDelChat();
                    }
                  },
                  child: const Text('Confirmar'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildTextoChat(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return CustomPaint(
      foregroundPainter: _BordeTextoChat(theme.primary.withValues(alpha: .5)),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: .04),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Crear con texto',
                    style: theme.titleSmall.copyWith(color: theme.primary)),
                const Text(
                    'Pega el chat de WhatsApp del cliente y pulsa Llenar'),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _chat.texto,
              onChanged: _cambioTextoChat,
              minLines: 4,
              maxLines: 7,
              maxLength: 12000,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
                hintText: 'Pega aquí el chat de WhatsApp',
                counterText: '',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: theme.primary),
                  onPressed: _chat.texto.text.trim().isEmpty || _chat.procesando
                      ? null
                      : _leerTextoChat,
                  child: Text(_chat.procesando
                      ? 'Leyendo chat…'
                      : _chat.lecturaSolicitada
                          ? 'Volver a llenar'
                          : 'Llenar'),
                ),
                const Chip(
                    label: Text('Amarillo = revisar'),
                    backgroundColor: Color(0xFFFFF0D0)),
                const Chip(
                    label: Text('Rojo = falta'),
                    backgroundColor: Color(0xFFFFE4E0)),
              ],
            ),
            if (_chat.aviso != null) ...[
              const SizedBox(height: 8),
              Text(_chat.aviso!),
              if (_chat.conflicto)
                TextButton(
                  onPressed: () => setState(() {
                    _chat.conflicto = false;
                    _chat.aviso = null;
                    _chat.fechasPendientes = false;
                    _chat.pendientes.clear();
                    _chat.revisar.clear();
                    _chat.servicios.clear();
                    _chat.horas.clear();
                    _chat.duraciones.clear();
                    _chat.opciones = [];
                    _chat.clientes = [];
                    _chat.servicio = null;
                    _chat.profesional = null;
                    _chat.mismaProfesional = false;
                  }),
                  child: const Text('Continuar manualmente'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BordeTextoChat extends CustomPainter {
  const _BordeTextoChat(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final contorno = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
            (Offset.zero & size).deflate(.5), const Radius.circular(12)),
      );
    final pincel = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    for (final tramo in contorno.computeMetrics()) {
      for (double i = 0; i < tramo.length; i += 5) {
        canvas.drawPath(
            tramo.extractPath(i, (i + 3).clamp(0, tramo.length).toDouble()),
            pincel);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BordeTextoChat oldDelegate) =>
      oldDelegate.color != color;
}
