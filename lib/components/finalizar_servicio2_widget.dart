import '/flutter_flow/solicitud_status_helpers.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/actions/index.dart' as actions;
import 'package:flutter/material.dart';
import 'modal_con_encabezado_fijo.dart';
import 'seleccionar_profesional_widget.dart';
import 'finalizar_servicio2_model.dart';
export 'finalizar_servicio2_model.dart';

enum _MetodoPago { disponible, sinRegistrar, sinPredeterminado }

class _ResumenFinalizacion {
  _ResumenFinalizacion(Map<String, dynamic> datos)
      : formaPago = datos['forma_pago'] as String?,
        pagado = datos['pagado'] == true,
        cambioAApp = datos['cambio_a_app'] == true,
        monto = datos['monto'] as num?,
        revision = (datos['revision'] as num?)?.toInt(),
        metodo = switch (datos['metodo_pago']) {
          'disponible' => _MetodoPago.disponible,
          'sin_registrar' => _MetodoPago.sinRegistrar,
          'sin_predeterminado' => _MetodoPago.sinPredeterminado,
          _ => null,
        };

  final String? formaPago;
  final bool pagado;
  final bool cambioAApp;
  final num? monto;
  final int? revision;
  final _MetodoPago? metodo;

  bool get puedeCobrar =>
      (formaPago == 'app' || cambioAApp) &&
      !pagado &&
      metodo == _MetodoPago.disponible &&
      (monto ?? 0) > 0;
}

class FinalizarServicio2Widget extends StatefulWidget {
  const FinalizarServicio2Widget({
    super.key,
    required this.servicioId,
  });

  final String? servicioId;

  @override
  State<FinalizarServicio2Widget> createState() =>
      _FinalizarServicio2WidgetState();
}

class _FinalizarServicio2WidgetState extends State<FinalizarServicio2Widget> {
  late FinalizarServicio2Model _model;
  late Future<_ResumenFinalizacion> _resumen;
  bool _finalizando = false;

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => FinalizarServicio2Model());

    _resumen = _consultarResumen();
  }

  @override
  void dispose() {
    _model.maybeDispose();

    super.dispose();
  }

  void _avisar(String mensaje, {bool esError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mensaje,
          style: TextStyle(
            color: FlutterFlowTheme.of(context).primaryBackground,
          ),
        ),
        duration: const Duration(milliseconds: 3000),
        backgroundColor: esError
            ? FlutterFlowTheme.of(context).error
            : FlutterFlowTheme.of(context).primary,
      ),
    );
  }

  String _mensajeErrorPago(dynamic respuesta, String alternativa) {
    if (respuesta is! Map) return alternativa;

    var mensaje = alternativa;
    for (final valor in [
      respuesta['error'],
      respuesta['statusMessage'],
      respuesta['message'],
    ]) {
      if (valor is String && valor.trim().isNotEmpty) {
        mensaje = valor.trim();
        break;
      }
    }

    final codigo = int.tryParse('${respuesta['statusCode'] ?? ''}');
    if (codigo != null && codigo >= 100 && codigo <= 599) {
      return '$mensaje (HTTP $codigo)';
    }
    return mensaje;
  }

  /// Resuelve con que profesional se cierra la solicitud.
  ///
  /// Si ya tiene uno asignado se respeta y no se molesta al administrador. Si
  /// no lo tiene —lo que ocurre en toda solicitud cuyo proveedor fue dado de
  /// baja, porque al borrarlo su `profesional_id` queda a nulo— se abre el
  /// selector, que ademas permite finalizar sin asignar a nadie.
  ///
  /// Devuelve `false` si el administrador cancela: entonces no se finaliza.
  Future<bool> _resolverProfesional(SolicitudesServicioRow solicitud) async {
    final asignado = solicitud.profesionalId;
    if (asignado != null && asignado.isNotEmpty) {
      _model.profesionalResuelto = asignado;
      return true;
    }

    if (!mounted) return false;
    final seleccion = await mostrarSelectorDeProfesional(
      context,
      ciudadId: solicitud.ciudadId,
      servicioId: solicitud.servicioId,
      servicioNombre: solicitud.servicioNombre,
    );
    if (seleccion == null) return false;

    _model.profesionalResuelto = seleccion.profesionalId;
    return true;
  }

  Future<_ResumenFinalizacion> _consultarResumen() async {
    final respuesta = await SupaFlow.client.functions.invoke(
      'solicitudes-finanzas',
      body: {'accion': 'resumen_finalizacion_admin', 'id': widget.servicioId},
    ).timeout(const Duration(seconds: 15));
    return _ResumenFinalizacion(
        Map<String, dynamic>.from(respuesta.data as Map));
  }

  Future<bool> _confirmarCierreSinCobro() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Finalizar sin cobrar'),
            content: const Text(
              'El servicio quedará finalizado y el pago seguirá pendiente.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Volver'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: FlutterFlowTheme.of(context).primary,
                ),
                child: const Text('Confirmar'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _finalizarServicio({
    required bool conCobro,
    required _ResumenFinalizacion? resumen,
  }) async {
    if (_finalizando) return;
    if (widget.servicioId == null || widget.servicioId!.isEmpty) {
      _avisar('No se encontró la solicitud.', esError: true);
      return;
    }
    setState(() => _finalizando = true);
    try {
      final solicitudes = await SolicitudesServicioTable().queryRows(
        queryFn: (q) => q.eqOrNull('id', widget.servicioId),
      );
      if (!mounted) return;
      final solicitud = solicitudes.firstOrNull;
      if (solicitud == null) {
        _avisar('No se encontró la solicitud.', esError: true);
        return;
      }
      if (!conCobro &&
          solicitud.getField<String>('forma_pago') == 'app' &&
          solicitud.estadoPago != 'pagado' &&
          resumen?.pagado != true &&
          !await _confirmarCierreSinCobro()) {
        return;
      }
      if (!await _resolverProfesional(solicitud) || !mounted) {
        return;
      }

      _ResumenFinalizacion? cotizacion;
      if (conCobro) {
        final actual = await _consultarResumen();
        if (!mounted) return;
        if (!actual.puedeCobrar ||
            actual.formaPago != resumen?.formaPago ||
            actual.cambioAApp != resumen?.cambioAApp ||
            actual.monto != resumen?.monto ||
            actual.revision != resumen?.revision) {
          setState(() => _resumen = Future.value(actual));
          _avisar('El resumen de pago cambió. Revísalo antes de finalizar.');
          return;
        }
        cotizacion = actual;
      }
      final cambiarPagoApp = cotizacion?.cambioAApp == true;
      if (usaEstadosSprint3 || cambiarPagoApp) {
        final respuesta = await SupaFlow.client.functions.invoke(
          'solicitudes-finanzas',
          body: {
            'accion': 'finalizar_admin',
            'id': solicitud.id,
            'profesional_id': _model.profesionalResuelto,
            if (cotizacion != null && cambiarPagoApp) ...{
              'cambiar_pago_app': true,
              'revision': cotizacion.revision,
              'monto_centavos': (cotizacion.monto! * 100).round(),
            },
          },
        );
        if (respuesta.data == false) {
          _avisar('El servicio ya estaba finalizado.');
          if (mounted) Navigator.pop(context, false);
          return;
        }
        if (respuesta.data != true) {
          throw const FormatException('El cierre no se pudo confirmar.');
        }
      } else {
        await SolicitudesServicioTable().update(
          data: {
            'estado': 'finalizadas',
            'profesional_id': _model.profesionalResuelto,
          },
          matchingRows: (rows) => rows.eqOrNull('id', solicitud.id),
        );
      }
      final resultado = cotizacion != null
          ? await _cobrarAlFinalizar(solicitud, cotizacion)
          : 'Se conservó el estado del pago; no se realizó ningún cobro.';
      if (!mounted) return;
      _avisar('Servicio finalizado. $resultado');
      Navigator.pop(context, true);
    } catch (e) {
      _avisar('No se pudo finalizar el servicio: $e', esError: true);
    } finally {
      if (mounted) setState(() => _finalizando = false);
    }
  }

  Future<String> _cobrarAlFinalizar(
    SolicitudesServicioRow solicitud,
    _ResumenFinalizacion cotizacion,
  ) async {
    try {
      final centavos = (cotizacion.monto! * 100).round();
      final tokens = await actions.getAcceptanceToken(
        FFDevEnvironmentValues().publicKey,
        FFDevEnvironmentValues().isProduction,
      );
      if (tokens is! Map || tokens['success'] != true) {
        return 'Pago sin confirmar. ${_mensajeErrorPago(tokens, 'No se pudieron obtener los tokens de pago.')}';
      }
      final pago = await actions.createTransaction(
        FFDevEnvironmentValues().privateKey,
        FFDevEnvironmentValues().publicKey,
        0, // La Edge Function selecciona el método predeterminado del cliente.
        tokens['acceptanceToken']?.toString() ?? '',
        centavos,
        'COP',
        '', // El backend obtiene el correo del cliente.
        '${solicitud.id}-${DateTime.now().millisecondsSinceEpoch}',
        FFDevEnvironmentValues().integrityKey,
        FFDevEnvironmentValues().isProduction,
        revisionFinanciera: cotizacion.revision,
        montoCotizado: cotizacion.revision == null ? null : centavos,
        personalDataAuthToken:
            tokens['personalDataAuthToken']?.toString() ?? '',
      );
      if (pago is! Map ||
          pago['success'] != true ||
          pago['status'] != 'APPROVED') {
        return 'Pago sin confirmar. ${_mensajeErrorPago(pago, 'El cobro no fue aprobado.')}';
      }
      return 'Pago aprobado y registrado.';
    } catch (e) {
      return 'Pago sin confirmar: $e';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return PopScope(
      canPop: !_finalizando,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Material(
            color: theme.secondaryBackground,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 600),
              padding: const EdgeInsets.all(22),
              child: FutureBuilder<_ResumenFinalizacion>(
                future: _resumen,
                builder: (context, snapshot) {
                  final cargando =
                      snapshot.connectionState != ConnectionState.done;
                  final resumen = cargando ? null : snapshot.data;
                  return ModalConEncabezadoFijo(
                    fijarPie: true,
                    encabezado: EncabezadoModal(
                      habilitado: !_finalizando,
                      titulo: Text(
                        'Finalizar servicio',
                        textAlign: TextAlign.center,
                        style: theme.headlineSmall.copyWith(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    cuerpo: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        if (cargando)
                          const LinearProgressIndicator(
                            semanticsLabel: 'Consultando estado del pago',
                          )
                        else if (resumen == null)
                          _avisoPago(
                            theme,
                            'No se pudo verificar el pago',
                            'Puedes reintentar la consulta o finalizar sin cobrar.',
                            reintentar: true,
                          )
                        else ...[
                          _tarjetaPago(theme, resumen),
                          if (!resumen.pagado)
                            _estadoDisponibilidad(theme, resumen),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          'Al finalizar, aceptas los términos y condiciones.',
                          style: theme.bodyMedium.copyWith(
                            color: theme.secondaryText,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Column(
                          key: modalFixedFooterKey,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _acciones(theme, resumen, cargando: cargando),
                            if (_finalizando) ...[
                              const SizedBox(height: 12),
                              const LinearProgressIndicator(
                                semanticsLabel: 'Finalizando servicio',
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tarjetaPago(
    FlutterFlowTheme theme,
    _ResumenFinalizacion resumen,
  ) {
    final (titulo, descripcion, icono) = switch (resumen.formaPago) {
      'app' => (
          'Pago por la app',
          'Esta solicitud tiene Pago por la app.',
          Icons.credit_card_outlined,
        ),
      'directo' => (
          'Pago directo',
          'El cliente realizó la solicitud con pago directo.',
          Icons.payments_outlined,
        ),
      _ => (
          'Forma de pago sin registrar',
          'Esta solicitud no tiene una forma de pago registrada.',
          Icons.receipt_long_outlined,
        ),
    };
    final monto = resumen.monto;
    final importe = monto == null
        ? '—'
        : '\$${NumberFormat.decimalPatternDigits(locale: 'es_CO', decimalDigits: monto % 1 == 0 ? 0 : 2).format(monto)} COP';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFE2F1E0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono, size: 34, color: theme.customColor1),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OverflowBar(
                      alignment: MainAxisAlignment.spaceBetween,
                      spacing: 12,
                      overflowSpacing: 6,
                      children: [
                        Text(
                          titulo,
                          style: theme.titleLarge.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFC8E7C5),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            child: Text(
                              resumen.pagado
                                  ? 'Pago registrado'
                                  : 'Pendiente de cobro',
                              style: theme.bodySmall.copyWith(
                                color: theme.customColor1,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(descripcion, style: theme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(color: Color(0xFFBDD8BA)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  (resumen.formaPago == 'app' || resumen.cambioAApp) &&
                          !resumen.pagado
                      ? 'Total a cobrar'
                      : 'Total del servicio',
                  style: theme.titleMedium.copyWith(
                    color: theme.customColor1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    importe,
                    textAlign: TextAlign.end,
                    style: theme.titleLarge.copyWith(
                      color: theme.customColor1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _estadoDisponibilidad(
    FlutterFlowTheme theme,
    _ResumenFinalizacion resumen,
  ) {
    if (resumen.cambioAApp) {
      return _avisoPago(
        theme,
        'Cambio a Pago por la app',
        'El cliente eligió Pago directo. Al pulsar «Finalizar y cobrar», la forma de pago cambiará a Pago por la app y se intentará el cobro con su método predeterminado.',
      );
    }
    if (resumen.formaPago == 'directo' &&
        (resumen.metodo == null || resumen.metodo == _MetodoPago.disponible)) {
      return _avisoPago(
        theme,
        'Cobro directo',
        'El pago se gestiona por transferencia o Bre-B.',
      );
    }
    if (resumen.puedeCobrar) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(
          'Confirma el importe antes de cobrar con el método predeterminado.',
          style: theme.bodyMedium,
        ),
      );
    }
    if (resumen.formaPago != 'app' && resumen.formaPago != 'directo') {
      return const SizedBox.shrink();
    }
    return _avisoPago(
      theme,
      switch (resumen.metodo) {
        _MetodoPago.sinRegistrar => 'Sin método de pago registrado',
        _MetodoPago.sinPredeterminado => 'Sin método de pago predeterminado',
        _ => 'Cobro no disponible',
      },
      'El servicio puede finalizarse y el pago quedará pendiente.',
    );
  }

  Widget _avisoPago(
    FlutterFlowTheme theme,
    String titulo,
    String mensaje, {
    bool reintentar = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFCEFDC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF9A590B)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo,
                    style:
                        theme.bodyLarge.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(mensaje, style: theme.bodyMedium),
                if (reintentar)
                  TextButton(
                    onPressed: _finalizando
                        ? null
                        : () => setState(() => _resumen = _consultarResumen()),
                    child: const Text('Reintentar'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _acciones(
    FlutterFlowTheme theme,
    _ResumenFinalizacion? resumen, {
    required bool cargando,
  }) {
    final bloqueadas = cargando || _finalizando;
    final forma =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(9));
    const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    final texto = theme.titleSmall.copyWith(fontWeight: FontWeight.w700);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: bloqueadas
                    ? null
                    : () =>
                        _finalizarServicio(conCobro: false, resumen: resumen),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.customColor1,
                  side: BorderSide(
                    color: bloqueadas ? theme.alternate : theme.customColor1,
                    width: 1.4,
                  ),
                  shape: forma,
                  padding: padding,
                  textStyle: texto,
                ),
                child: const Text('Finalizar sin cobrar',
                    textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: !bloqueadas && resumen?.puedeCobrar == true
                    ? () => _finalizarServicio(conCobro: true, resumen: resumen)
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: theme.primary,
                  foregroundColor: theme.secondaryBackground,
                  disabledBackgroundColor: const Color(0xFFDADADC),
                  disabledForegroundColor: const Color(0xFF57585D),
                  shape: forma,
                  padding: padding,
                  textStyle: texto,
                ),
                child: const Text('Finalizar y cobrar',
                    textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
