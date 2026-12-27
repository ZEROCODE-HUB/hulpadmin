part of 'crear_solicitud_widget.dart';

extension _CrearSolicitudMensajes on _CrearSolicitudWidgetState {
  Widget _buildMensajesAlta(BuildContext context) {
    final ciudadId = _model.ciudadSeleccValue;
    final cliente = _clienteNombre.trim();
    final direccion = _model.direccionTextController.text.trim();
    final fechas = _fechas.isEmpty
        ? <DateTime>[if (_selectedServiceDate != null) _selectedServiceDate!]
        : _fechas;
    final servicioCargado = _model.precioss?.firstOrNull;
    final servicioComun = servicioCargado?.id == _model.servicioSeleccValue
        ? servicioCargado
        : null;
    final horaComun = _selectedServiceTime;
    final servicios = [
      for (final fecha in fechas)
        (
          fecha: fecha,
          servicio: _chat.servicios[fecha] ?? servicioComun,
          hora: _chat.horas[fecha] ??
              (horaComun == null ? null : TimeOfDay.fromDateTime(horaComun)),
        ),
    ];
    final horas = servicios.map((s) => s.hora).toSet();
    final horaUnica = horas.length == 1 ? horas.single : null;
    final mostrarHoraComun = servicios.length <= 1 || horaUnica != null;
    final varios = servicios.length > 1;
    final variosAnios = fechas.map((fecha) => fecha.year).toSet().length > 1;
    final duraciones = _chat.opciones
        .map((s) => _duracionServicioChat(s))
        .where((d) => !d.conflicto)
        .map((d) => d.horas)
        .whereType<int>()
        .toSet()
        .toList()
      ..sort();
    final faltaDuracion = duraciones.length > 1 &&
        servicios.any(
            (s) => s.servicio == null && _chat.duraciones[s.fecha] == null);
    final faltante = faltaDuracion
        ? '${_chat.servicio ?? 'Servicio'} [falta: ${duraciones.join(' u ')} horas]'
        : '[falta: servicio]';

    String hora(TimeOfDay? valor) {
      if (valor == null) return '[falta: hora]';
      final texto =
          formatHoraSolicitud(DateTime(1970, 1, 1, valor.hour, valor.minute));
      return '${texto.substring(0, texto.length - 2)} ${texto.substring(texto.length - 2).toUpperCase()}';
    }

    String dato(String valor, String campo) =>
        valor.isEmpty ? '[falta: $campo]' : valor;
    final textoHora = hora(horaUnica ??
        (horaComun == null ? null : TimeOfDay.fromDateTime(horaComun)));
    String fechaLarga(DateTime fecha) =>
        DateFormat("EEEE d 'de' MMMM 'de' y", 'es_CO').format(fecha);
    final fechaUnica = fechas.firstOrNull;
    final servicioUnico = servicios.firstOrNull?.servicio;
    final nombreServicio =
        servicioUnico?.nombre ?? servicioComun?.nombre ?? faltante;
    final lineasFechas = [
      for (final fila in servicios)
        '• ${toBeginningOfSentenceCase(variosAnios ? fechaLarga(fila.fecha) : DateFormat("EEEE d 'de' MMMM", 'es_CO').format(fila.fecha))}: '
            '${fila.servicio?.nombre ?? faltante}${horaUnica == null ? ' · ${hora(fila.hora)}' : ''}',
    ];
    final bloqueoComun = _bloquearDatos || _chat.procesando || _chat.conflicto;
    final falta = cliente.isEmpty
        ? 'Selecciona el cliente para copiar'
        : direccion.isEmpty
            ? 'Completa la dirección para copiar'
            : fechas.isEmpty || _chat.fechasPendientes
                ? 'Completa las fechas para copiar'
                : horas.contains(null)
                    ? 'Completa la hora para copiar'
                    : servicios.any((s) => s.servicio?.estado != 'activo')
                        ? (faltaDuracion
                            ? 'Completa la duración para copiar'
                            : 'Completa el servicio para copiar')
                        : null;
    final fechaHoy = diaBogota(DateTime.now());
    final manana =
        fechaUnica == DateTime(fechaHoy.year, fechaHoy.month, fechaHoy.day + 1);
    final directa = _tipoAsignacion == 'directa';
    final reglasPublicacionTest =
        FFDevEnvironmentValues.currentEnvironment == 'Test';
    final proveedorId = directa ? _model.proveedorSeleccionadoValue : null;
    final servicioConsulta = servicioComun ?? servicioUnico;

    return _buildTwoColumnRow(
      FutureBuilder<List<CiudadesRow>>(
        future: ciudadId == null ? null : _consultarCiudadesActivas(),
        builder: (context, snapshot) {
          final ciudad = snapshot.data
                  ?.where((c) => c.id == ciudadId)
                  .firstOrNull
                  ?.nombre ??
              '';
          final mensaje = [
            'Hola ${dato(cliente, 'cliente')} 😊',
            varios
                ? 'Te confirmamos tus servicios con Hulp:'
                : 'Te confirmamos tu servicio con Hulp:',
            '🏙️ Ciudad: ${dato(ciudad, 'ciudad')}',
            '📍 Dirección: ${dato(direccion, 'dirección')}',
            if (mostrarHoraComun) '🕒 Hora: $textoHora',
            if (varios) ...[
              '📅 Fechas y servicios:',
              ...lineasFechas,
            ] else ...[
              '📅 Fecha: ${fechaUnica == null ? '[falta: fecha]' : fechaLarga(fechaUnica)}',
              '🛠️ Servicio: $nombreServicio',
            ],
            '',
            varios
                ? 'El día anterior a cada servicio te enviaremos el perfil del proveedor que te atenderá. 😊'
                : 'El día anterior al servicio te enviaremos el perfil del proveedor que te atenderá. 😊',
          ].join('\n');
          return _tarjetaMensaje(context, cliente: true, hijos: [
            Row(
              children: [
                const Expanded(
                    child: Text('Mensaje para el cliente',
                        style: TextStyle(fontWeight: FontWeight.w600))),
                Text('Al crear la solicitud',
                    style: FlutterFlowTheme.of(context).bodySmall),
              ],
            ),
            _vistaPreviaMensaje(
                context,
                mensaje,
                bloqueoComun
                    ? 'Copiar mensaje'
                    : (falta ??
                        (ciudad.isEmpty
                            ? 'Selecciona la ciudad para copiar'
                            : null))),
          ]);
        },
      ),
      FutureBuilder<List<VwProfesionalesCompletoRow>>(
        future: proveedorId == null || servicioConsulta == null
            ? null
            : _consultarProfesionalesDisponibles(servicioConsulta.id),
        builder: (context, snapshot) {
          final profesional = snapshot.data
              ?.where((p) => p.profesionalId == proveedorId)
              .firstOrNull;
          final nombre = (profesional?.nombreVisible ??
                  profesional?.nombreCompleto ??
                  (_chat.aplicados['profesional'] == proveedorId &&
                          proveedorId != null
                      ? _chat.profesionalResuelta
                      : null) ??
                  '')
              .trim()
              .split(RegExp(r'\s+'))
              .first;
          final asignacion = directa
              ? nombre.isEmpty
                  ? 'El profesional seleccionado recibe la solicitud en Talento con Aceptar / Rechazar. Su respuesta queda en el Historial.'
                  : 'A $nombre le llega la solicitud en la app con Aceptar / Rechazar y su respuesta queda en el Historial.'
              : _tipoAsignacion == 'abierta'
                  ? reglasPublicacionTest
                      ? 'Asignación abierta: cada fecha se publica en Talento tres días antes, a las 12:00 a. m. Si faltan tres días o menos, se publica al crearla.'
                      : 'Asignación abierta: la solicitud se publica en Talento para los proveedores elegibles.'
                  : 'La solicitud queda sin publicar.';
          final mensaje = [
            'Buenas noches, ${dato(nombre, 'profesional')} 😊',
            varios
                ? 'Te confirmo los datos de los servicios:'
                : 'Te confirmo los datos del servicio${manana ? ' para mañana' : ''}:',
            '👤 Cliente: ${dato(cliente, 'cliente')}',
            '📍 Dirección: ${dato(direccion, 'dirección')}',
            if (mostrarHoraComun) '🕒 Hora: $textoHora',
            if (varios) ...[
              '📅 Fechas y servicios:',
              ...lineasFechas,
            ] else ...[
              if (!manana)
                '📅 Fecha: ${fechaUnica == null ? '[falta: fecha]' : fechaLarga(fechaUnica)}',
              '🧹 Servicio: $nombreServicio',
            ],
            'Me confirmas por favor.',
            varios ? '¿Los aceptas?' : '¿Lo aceptas?',
          ].join('\n');
          return _tarjetaMensaje(context, cliente: false, hijos: [
            Text(
                _tipoAsignacion == 'sin_asignar'
                    ? 'Proveedor'
                    : 'Proveedor: se envía por la app',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              !directa
                  ? asignacion
                  : reglasPublicacionTest
                      ? '$asignacion Si la oferta sigue vigente sin respuesta a las 6:00 p. m. del día anterior, se abre a los proveedores elegibles. Las directas creadas después de ese corte conservan su destinatario hasta la hora del servicio.'
                      : '$asignacion Si la oferta se creó antes del día del servicio y sigue vigente sin respuesta a medianoche, se abre a los proveedores elegibles.',
              style: FlutterFlowTheme.of(context).bodySmall,
            ),
            if (directa && proveedorId != null) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  backgroundColor: const Color(0xFFF8F8F6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                  side: const BorderSide(color: Color(0xFFE0E0DC)),
                ),
                onPressed: () => setState(
                    () => _respaldoWhatsAppAbierto = !_respaldoWhatsAppAbierto),
                child: Text(
                    '${_respaldoWhatsAppAbierto ? '▾' : '▸'} Respaldo por WhatsApp · solo si no responde en la app',
                    style: FlutterFlowTheme.of(context).bodyMedium),
              ),
              if (_respaldoWhatsAppAbierto)
                _vistaPreviaMensaje(
                    context,
                    mensaje,
                    bloqueoComun
                        ? 'Copiar mensaje'
                        : (falta ??
                            (nombre.isEmpty
                                ? 'Selecciona el profesional para copiar'
                                : null))),
            ],
          ]);
        },
      ),
    );
  }

  Widget _tarjetaMensaje(BuildContext context,
      {required bool cliente, required List<Widget> hijos}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cliente ? const Color(0xFFF6F7F8) : Colors.white,
        border: Border.all(
            color: cliente ? const Color(0xFFF2CF78) : const Color(0xFFE0E0DC)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos),
    );
  }

  Widget _vistaPreviaMensaje(
      BuildContext context, String mensaje, String? bloqueo) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFEAFBF2),
            border: Border.all(color: const Color(0xFFC1F2D5)),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(mensaje,
              style: FlutterFlowTheme.of(context)
                  .bodyMedium
                  .copyWith(height: 1.65)),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: FlutterFlowTheme.of(context).primary,
            disabledBackgroundColor: const Color(0xFFB3C4BA),
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white,
            minimumSize: const Size.fromHeight(47),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: bloqueo == null
              ? () => copiarTextoAlPortapapeles(context, mensaje)
              : null,
          icon: const Icon(Icons.copy_outlined, size: 17),
          label: Text(bloqueo ?? 'Copiar mensaje'),
        ),
      ],
    );
  }
}
