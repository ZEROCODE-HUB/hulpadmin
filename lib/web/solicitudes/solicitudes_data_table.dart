import 'package:data_table_2/data_table_2.dart' show DataRow2;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '/backend/agenda_solicitudes.dart';
import '/backend/supabase/supabase.dart';
import '/backend/marcadores_solicitud.dart';
import '/backend/supabase/profesionales_query.dart';
import '/components/solicitud_status_badge_widget.dart';
import '/flutter_flow/cliente_nombre_helpers.dart';
import '/flutter_flow/flutter_flow_data_table.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/solicitud_payment_helpers.dart';
import '/flutter_flow/direccion_solicitud_helpers.dart';
import '/components/solicitud_facturacion_widgets.dart';
import '/components/texto_tabla_completo.dart';
import '/components/tooltip_sin_bloquear_scroll.dart';
import 'marcadores_fila_solicitud.dart';

enum EstadoConfirmacionWhatsApp { guardando, confirmada }

class SolicitudesDataTable extends StatelessWidget {
  const SolicitudesDataTable({
    super.key,
    required this.data,
    required this.controller,
    required this.onStatusTap,
    required this.onDelete,
    required this.onViewDetails,
    required this.onEdit,
    required this.onMarkPaymentReceived,
    required this.onUndoPaymentReceivedQr,
    required this.updatingPaymentIds,
    required this.onEnviarPerfil,
    required this.enviandoPerfiles,
    required this.confirmacionesWhatsApp,
    required this.onConfirmarWhatsApp,
    this.facturasGuardando = const {},
    this.onFacturar,
    this.onDesmarcarFactura,
    this.resumenFinanciero,
    this.marcadores = const {},
    this.marcadoresGuardando = const {},
    this.erroresMarcador = const {},
    this.onCambiarMarcador,
  });

  final List<VwSolicitudesServiciosCompletaRow> data;
  final FlutterFlowDataTableController<VwSolicitudesServiciosCompletaRow>
      controller;
  final void Function(BuildContext anchorContext,
      VwSolicitudesServiciosCompletaRow item, int index) onStatusTap;
  final void Function(VwSolicitudesServiciosCompletaRow item) onDelete;
  final void Function(VwSolicitudesServiciosCompletaRow item) onViewDetails;
  final void Function(VwSolicitudesServiciosCompletaRow item) onEdit;
  final void Function(VwSolicitudesServiciosCompletaRow item)
      onMarkPaymentReceived;
  final void Function(VwSolicitudesServiciosCompletaRow item)
      onUndoPaymentReceivedQr;
  final Set<String> updatingPaymentIds;
  final ValueChanged<VwSolicitudesServiciosCompletaRow> onEnviarPerfil;
  final Set<String> enviandoPerfiles;
  final ValueListenable<Map<String, EstadoConfirmacionWhatsApp>>
      confirmacionesWhatsApp;
  final ValueChanged<String> onConfirmarWhatsApp;
  final Set<String> facturasGuardando;
  final ValueChanged<String>? onFacturar;
  final ValueChanged<VwSolicitudesServiciosCompletaRow>? onDesmarcarFactura;
  final Widget? resumenFinanciero;
  final Map<String, MarcadoresSolicitud> marcadores;
  final Set<String> marcadoresGuardando;
  final Map<String, String> erroresMarcador;
  final void Function(String solicitudId, MarcadorSolicitud marcador)?
      onCambiarMarcador;

  bool get _muestraMarcadores => onCambiarMarcador != null;
  static const _anchoOrigenPago = 230.0;
  static const _espacioEntreColumnas = 20.0;

  Widget _proveedorSprint4(
    BuildContext context,
    VwSolicitudesServiciosCompletaRow item,
    String? nombre,
    TextStyle estilo,
  ) {
    final pendiente = item.estadoSolicitud == 'entrantes';
    final tieneProveedor = nombre != null && nombre.isNotEmpty;
    final revision = item.getField<String>('revision_asignacion');
    final tipo = item.getField<String>('tipo_asignacion');
    final perfilEnviado = item.getField<String>('perfil_enviado_en') != null;
    final puedeEnviar = tieneProveedor &&
        !perfilEnviado &&
        item.solicitudId != null &&
        item.profesionalId != null &&
        const {'aceptadas', 'iniciadas', 'en camino', 'en proceso'}
            .contains(item.estadoSolicitud);
    final enviando = enviandoPerfiles.contains(item.solicitudId);
    final perfilPendiente = item.getField<bool>('perfil_pendiente') == true;
    final cancelacion = item.getField<String>('proveedor_cancelacion');
    final fecha = item.getField<DateTime>('cancelacion_proveedor_en');
    final tipoVisible = tiposAsignacionSprint4[tipo];
    final datosAsignacion = item.data['asignacion_admin'];
    final asignacion = datosAsignacion is Map ? datosAsignacion : const {};
    final programada = pendiente
        ? DateTime.tryParse(asignacion['programada_para']?.toString() ?? '')
        : null;
    final rechazo = pendiente
        ? DateTime.tryParse(asignacion['rechazado_en']?.toString() ?? '')
        : null;
    final canceloProveedor = _proveedorCanceloSolicitud(item, nombre);
    final detalle = canceloProveedor
        ? 'Canceló $cancelacion${fecha == null ? '' : ' · ${dateTimeFormat('d/M HH:mm', fecha.toUtc().subtract(const Duration(hours: 5)))}'}'
        : rechazo != null
            ? 'Rechazó ${asignacion['rechazado_por']} · ${horaBogotaAgenda(rechazo, incluirFecha: true)}'
            : (programada == null ? revision : null) ??
                (!pendiente && perfilPendiente ? 'Perfil por enviar' : null);
    final estiloDetalle = estilo.copyWith(fontSize: 12);
    final aceptacion = item.getField<DateTime>('agenda_aceptacion_en');
    final nombreVisible = tieneProveedor
        ? (perfilEnviado ? '$nombre ✓' : nombre)
        : programada == null
            ? 'Sin asignar'
            : 'Sin asignar · Se publica el ${DateFormat('d/M/yyyy').format(relojBogota(programada))}';
    final estiloNombre = estilo.copyWith(
      color: pendiente && tieneProveedor
          ? const Color(0xFF747474)
          : perfilEnviado
              ? Colors.green.shade800
              : pendiente
                  ? FlutterFlowTheme.of(context).secondaryText
                  : null,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (puedeEnviar)
          TooltipSinBloquearScroll(
            message:
                enviando ? 'Publicando perfil…' : 'Enviar perfil al cliente',
            child: InkWell(
              onTap: enviando ? null : () => onEnviarPerfil(item),
              borderRadius: BorderRadius.circular(4),
              child: Text(
                nombreVisible,
                style: estiloNombre.copyWith(
                  decoration: enviando ? null : TextDecoration.underline,
                ),
              ),
            ),
          )
        else
          _textoCelda(nombreVisible, style: estiloNombre),
        if (aceptacion != null)
          _textoCelda(
              'Aceptó ${horaBogotaAgenda(aceptacion, incluirFecha: true)}',
              style: estiloDetalle),
        if (aceptacion == null &&
            item.data.containsKey('agenda_aceptacion_en') &&
            tieneProveedor &&
            const {'aceptadas', 'iniciadas'}.contains(item.estadoSolicitud))
          _textoCelda('Aceptado · sin hora registrada', style: estiloDetalle),
        if (tipoVisible != null) _textoCelda(tipoVisible, style: estiloDetalle),
        if (detalle != null && detalle.isNotEmpty)
          _textoCelda(
            detalle,
            style: estiloDetalle.copyWith(
              color: revision != null || canceloProveedor
                  ? Colors.deepOrange.shade800
                  : null,
            ),
          ),
      ],
    );
  }

  bool _proveedorCanceloSolicitud(
    VwSolicitudesServiciosCompletaRow item,
    String? nombreProveedor,
  ) {
    final proveedorCancelacion = item.getField<String>('proveedor_cancelacion');
    final tieneProveedor =
        nombreProveedor != null && nombreProveedor.isNotEmpty;
    return item.estadoSolicitud == 'entrantes' &&
        proveedorCancelacion != null &&
        !tieneProveedor;
  }

  @override
  Widget build(BuildContext context) {
    final count = Text.rich(
      TextSpan(children: [
        const TextSpan(text: 'Solicitudes: '),
        TextSpan(
          text: data.length.toString(),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
        ),
      ]),
      style: FlutterFlowTheme.of(context).bodyMedium.copyWith(
            color: const Color(0xFF0B6244),
            fontSize: 15,
          ),
      maxLines: 1,
    );
    final columns = _buildColumns(context);
    final table = ScrollbarTheme(
        data: ScrollbarTheme.of(context).copyWith(
          thumbVisibility: const WidgetStatePropertyAll(true),
        ),
        child: FlutterFlowDataTable<VwSolicitudesServiciosCompletaRow>(
          controller: controller,
          data: data,
          columnsBuilder: (onSortChanged) => columns,
          dataRowBuilder: (item, index, selected, onSelectChanged) =>
              _buildRow(context, item, index),
          cellBackgroundColorBuilder: (item, rowIndex, columnIndex) {
            if (columnIndex != columns.length - 2) return null;
            if (_muestraMarcadores) {
              final marca = marcadores[item.solicitudId];
              return marca?.revision == true || marca?.cambio == true
                  ? null
                  : const Color(0xFFE9F4EF);
            }
            return _proveedorCanceloSolicitud(
              item,
              item.proveedorNombreCompleto?.trim(),
            )
                ? const Color(0xFFFAEBE1)
                : const Color(0xFFE9F4EF);
          },
          paginated: true,
          selectable: false,
          hidePaginator: false,
          showFirstLastButtons: true,
          width: MediaQuery.sizeOf(context).width * 1.0,
          height: MediaQuery.sizeOf(context).height * 1.0,
          minWidth: (_muestraMarcadores ? 2010.0 : 1880.0) + _anchoOrigenPago,
          headingRowHeight: 56.0,
          dataRowHeight: 60.0,
          columnSpacing: _espacioEntreColumnas,
          headingRowColor: const Color(0xFFFBFAF9),
          borderRadius: BorderRadius.circular(20.0),
          addHorizontalDivider: false,
          addTopAndBottomDivider: false,
          hideDefaultHorizontalDivider: true,
          addVerticalDivider: false,
        ));
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 1200) {
        return Column(children: [
          Expanded(child: table),
          if (resumenFinanciero != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: resumenFinanciero!,
            ),
          if (resumenFinanciero == null)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 16, bottom: 8),
                child: count,
              ),
            ),
        ]);
      }
      return Stack(children: [
        Positioned.fill(child: table),
        Positioned(
          left: 0,
          right: 500,
          bottom: 0,
          height: 56,
          child: resumenFinanciero ??
              Align(
                alignment: Alignment.centerRight,
                child: count,
              ),
        ),
      ]);
    });
  }

  List<DataColumn2> _buildColumns(BuildContext context) {
    final headerStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(fontWeight: FontWeight.w600),
          fontSize: 16.0,
          letterSpacing: 0.0,
          fontWeight: FontWeight.w600,
        );

    return [
      _col('Ticket', headerStyle),
      if (_muestraMarcadores) _col('Marcador', headerStyle, fixedWidth: 130),
      _col('Estado', headerStyle, fixedWidth: 160.0),
      _col('Fecha y hora', headerStyle),
      _col('Usu. Solicitante', headerStyle, fixedWidth: 210.0),
      _col('Origen y forma de pago', headerStyle, fixedWidth: _anchoOrigenPago),
      _col('Ciudad', headerStyle),
      _col('Direccion', headerStyle, fixedWidth: 280.0),
      _col('Servicio', headerStyle),
      _col('Proveedor', headerStyle, fixedWidth: 220.0),
      _col('Precio', headerStyle),
      _col(
        'Pago',
        headerStyle.copyWith(color: Colors.white),
        fixedWidth: 190.0,
        headerBackgroundColor: const Color(0xFF2E6D52),
      ),
      _col('Acciones', headerStyle, fixedWidth: 140.0),
    ];
  }

  DataColumn2 _col(
    String label,
    TextStyle style, {
    double? fixedWidth,
    Color? headerBackgroundColor,
  }) {
    return DataColumn2(
      label: DefaultTextStyle.merge(
        softWrap: true,
        child: headerBackgroundColor == null
            ? Text(label, style: style)
            : Container(
                width: double.infinity,
                height: 56.0,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                decoration: BoxDecoration(
                  color: headerBackgroundColor,
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: Text(label, style: style),
              ),
      ),
      fixedWidth: fixedWidth,
    );
  }

  DataRow _buildRow(
    BuildContext context,
    VwSolicitudesServiciosCompletaRow item,
    int index,
  ) {
    final bodyStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(),
          letterSpacing: 0.0,
          lineHeight: 1.4,
        );
    final ciudad = item.solicitudCiudad?.trim() ?? '';
    final direccion = direccionSolicitudVisible(item.ubicacion, ciudad);
    final origenPago = _origenFormaPago(context, item, bodyStyle);
    final textoOrigenPago = origenPago.toPlainText();
    final servicioNombre = item.servicioNombre?.trim();
    final proveedorNombre = item.proveedorNombreCompleto?.trim();
    final proveedorCancelo = _proveedorCanceloSolicitud(item, proveedorNombre);
    final id = item.solicitudId;
    final marca = marcadores[id] ?? const MarcadoresSolicitud();
    final borde = marca.revision
        ? bordeRevisionSolicitud
        : marca.cambio
            ? bordeCambioSolicitud
            : null;

    double alturaTexto(TextSpan texto, double ancho) {
      final medicion = TextPainter(
        text: texto,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: ancho - _espacioEntreColumnas);
      final altura = medicion.height;
      medicion.dispose();
      return altura;
    }

    final alturaDireccion =
        alturaTexto(TextSpan(text: direccion, style: bodyStyle), 280.0);
    final alturaOrigen = alturaTexto(origenPago, _anchoOrigenPago);
    final alturaFila = max(60.0, max(alturaDireccion, alturaOrigen) + 24.0);

    return DataRow2(
      key: ValueKey((id, item.subcategoriaId, item.categoriaId)),
      specificRowHeight: alturaFila,
      decoration: _muestraMarcadores && borde != null
          ? BoxDecoration(
              color: marca.revision
                  ? fondoRevisionSolicitud
                  : fondoCambioSolicitud,
              border: Border(left: BorderSide(color: borde, width: 3)),
            )
          : null,
      color: WidgetStateProperty.all(
        _muestraMarcadores
            ? marca.revision
                ? fondoRevisionSolicitud
                : marca.cambio
                    ? fondoCambioSolicitud
                    : Colors.white
            : proveedorCancelo
                ? const Color(0xFFFAEBE1)
                : FlutterFlowTheme.of(context).secondaryBackground,
      ),
      cells: [
        // Ticket
        DataCell(TicketFacturacion(
          numero: '#${item.ticket ?? '0000'}',
          facturado: item.marcaFactura != null,
          guardando: facturasGuardando.contains(item.solicitudId),
          requiereFe: item.requiereFe == true,
          apilado: true,
          onFacturar: item.solicitudId == null ||
                  item.ticket == null ||
                  onFacturar == null
              ? null
              : () => onFacturar!(item.solicitudId!),
          onDesmarcar: item.marcaFactura == null ||
                  item.solicitudId == null ||
                  onDesmarcarFactura == null
              ? null
              : () => onDesmarcarFactura!(item),
          estilo: bodyStyle.override(
            font: GoogleFonts.inter(),
            color: const Color(0xFF4A4A4A),
            fontSize: 16.0,
          ),
        )),
        if (_muestraMarcadores)
          DataCell(id == null
              ? const SizedBox.shrink()
              : MarcadoresFilaSolicitud(
                  key: ValueKey('marcadores-$id'),
                  estado: marca,
                  guardando: marcadoresGuardando.contains(id),
                  error: erroresMarcador[id],
                  onCambiar: (tipo) => onCambiarMarcador!(id, tipo),
                )),
        // Estado
        DataCell(Builder(builder: (anchorContext) {
          final estado = SolicitudStatusBadgeWidget(
            estado: item.estadoOperativo ?? '',
            showArrow: true,
            onTap: () => onStatusTap(anchorContext, item, index),
          );
          if (item.data['desplazamiento_por_revisar'] != true) return estado;
          return TooltipSinBloquearScroll(
            message: 'Revisar si el proveedor salió hacia el servicio',
            child: estado,
          );
        })),
        // Fecha y hora
        DataCell(_textoCopiable(
          context,
          valueOrDefault<String>(
            '${dateTimeFormat("jm", item.hora?.time)} -  ${dateTimeFormat("d/M/y", item.fecha)}',
            'sin fecha',
          ),
          style: bodyStyle,
        )),
        // Usuario solicitante
        DataCell(_solicitante(context, item, bodyStyle)),
        DataCell(_copiable(
          context,
          textoOrigenPago,
          TooltipSinBloquearScroll(
            message: textoOrigenPago,
            child: Text.rich(origenPago),
          ),
        )),
        // Ciudad (REQ-006 v1.0.0)
        DataCell(_textoCopiable(
          context,
          ciudad.isEmpty ? 'Sin ciudad' : ciudad,
          style: bodyStyle,
        )),
        // Direccion
        DataCell(_textoCopiable(
          context,
          direccion,
          style: bodyStyle,
          textoOriginal: item.ubicacion ?? '',
        )),
        // Servicio
        DataCell(_textoCopiable(
          context,
          servicioNombre == null || servicioNombre.isEmpty
              ? 'Sin datos'
              : servicioNombre,
          style: bodyStyle,
        )),
        // Proveedor
        DataCell(SupaFlow.sprint4Habilitado
            ? _proveedorSprint4(context, item, proveedorNombre, bodyStyle)
            : _textoCelda(
                proveedorNombre == null || proveedorNombre.isEmpty
                    ? 'Sin asignar'
                    : proveedorNombre,
                style: bodyStyle,
              )),
        // Precio
        DataCell(_textoCopiable(
          context,
          valueOrDefault<String>(
            '\$ ${valueOrDefault<String>(item.precioTotal?.toString(), '0')}',
            'Sin datos',
          ),
          style: bodyStyle.override(
            font: GoogleFonts.inter(fontWeight: FontWeight.w500),
            color: const Color(0xFF0D70E7),
            fontWeight: FontWeight.w500,
          ),
        )),
        // Estado del pago y acción directa para marcarlo recibido.
        DataCell(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: _buildPaymentCell(context, item, bodyStyle),
        )),
        // Acciones
        DataCell(Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            FlutterFlowIconButton(
              borderRadius: 10.0,
              buttonSize: 35.0,
              fillColor: const Color(0xFFB81C2C),
              icon: Icon(Icons.close,
                  color: FlutterFlowTheme.of(context).info, size: 18.0),
              onPressed: () => onDelete(item),
            ),
            FlutterFlowIconButton(
              borderRadius: 10.0,
              buttonSize: 34.0,
              fillColor: const Color(0xFF606060),
              icon: Icon(Icons.search_rounded,
                  color: FlutterFlowTheme.of(context).info, size: 18.0),
              onPressed: () => onViewDetails(item),
            ),
            FlutterFlowIconButton(
              borderRadius: 10.0,
              buttonSize: 34.0,
              fillColor: FlutterFlowTheme.of(context).warning,
              icon: Icon(Icons.edit,
                  color: FlutterFlowTheme.of(context).info, size: 18.0),
              onPressed: () => onEdit(item),
            ),
          ].divide(const SizedBox(width: 3.0)),
        )),
      ],
    );
  }

  Widget _solicitante(
    BuildContext context,
    VwSolicitudesServiciosCompletaRow item,
    TextStyle estilo,
  ) {
    final nombre = _textoCopiable(
      context,
      nombreClienteVisible(item.clienteNombreCompleto),
      style: estilo,
    );
    final id = item.solicitudId;
    if (id == null || (!item.confirmada && !item.puedeConfirmarReserva)) {
      return nombre;
    }

    return Row(
      children: [
        ValueListenableBuilder<Map<String, EstadoConfirmacionWhatsApp>>(
          valueListenable: confirmacionesWhatsApp,
          builder: (context, confirmaciones, _) {
            final estado = confirmaciones[id];
            final confirmada = item.confirmada ||
                estado == EstadoConfirmacionWhatsApp.confirmada;
            final guardando = estado == EstadoConfirmacionWhatsApp.guardando;
            final etiqueta = confirmada
                ? (item.confirmada ? item.textoConfirmacion : 'Confirmada por WhatsApp')
                : guardando
                    ? 'Confirmando por WhatsApp'
                    : 'Confirmar por WhatsApp';
            return TooltipSinBloquearScroll(
              message: etiqueta,
              child: Semantics(
                button: !confirmada,
                child: InkWell(
                  onTap: confirmada || guardando
                      ? null
                      : () => onConfirmarWhatsApp(id),
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 26,
                    height: 32,
                    child: Center(
                      child: guardando
                          ? const SizedBox.square(
                              dimension: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : TelefonoWhatsApp(confirmado: confirmada),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(width: 4),
        Expanded(child: nombre),
      ],
    );
  }

  TextSpan _origenFormaPago(
    BuildContext context,
    VwSolicitudesServiciosCompletaRow item,
    TextStyle estilo,
  ) {
    final origen = switch (item.solicitudOrigen) {
      'externo' => 'Admin',
      'app' => 'App del cliente',
      _ => 'Origen sin registrar',
    };
    final formaPago = switch (item.solicitudFormaPago) {
      'app' => 'Pago por la app',
      'directo' => 'Pago directo',
      _ => 'Forma de pago sin registrar',
    };
    return TextSpan(
      style: estilo,
      children: [
        TextSpan(
          text: '$origen\n',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        TextSpan(
          text: formaPago,
          style: TextStyle(color: FlutterFlowTheme.of(context).secondaryText),
        ),
      ],
    );
  }

  /// Todas las celdas muestran su texto completo y conservan el tooltip.
  Widget _textoCelda(String texto, {required TextStyle style}) {
    return TextoTablaCompleto(texto, style: style);
  }

  Widget _textoCopiable(
    BuildContext context,
    String texto, {
    required TextStyle style,
    String? textoOriginal,
  }) {
    return _copiable(
      context,
      textoOriginal ?? texto,
      _textoCelda(texto, style: style),
    );
  }

  Widget _copiable(BuildContext context, String texto, Widget child) {
    return InkWell(
      splashColor: Colors.transparent,
      onTap: () => _copiarAlPortapapeles(context, texto),
      child: child,
    );
  }

  Future<void> _copiarAlPortapapeles(BuildContext context, String texto) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (!context.mounted) return;

    final theme = FlutterFlowTheme.of(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Copiado al portapapeles',
          style: TextStyle(color: theme.secondaryBackground, fontSize: 14.0)),
      duration: const Duration(seconds: 4),
      backgroundColor: theme.success,
    ));
  }

  Widget _buildPaymentCell(
    BuildContext context,
    VwSolicitudesServiciosCompletaRow item,
    TextStyle bodyStyle,
  ) {
    final status = item.estadoPago;
    final solicitudId = item.solicitudId;
    final paymentReceived = isPaymentReceived(status);
    final etiqueta = paymentStatusLabel(status);
    final puedeCorregirQr = paymentReceived && item.pagoQrRegistrado == true;
    final detalleTransaccion = _detalleTransaccionPago(item, paymentReceived);

    if (!paymentReceived && !isPaymentPending(status)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _textoCopiable(context, etiqueta, style: bodyStyle),
            if (detalleTransaccion != null)
              _detallePagoSecundario(context, detalleTransaccion, bodyStyle),
          ],
        ),
      );
    }

    final isUpdating =
        solicitudId != null && updatingPaymentIds.contains(solicitudId);

    final estiloPago = bodyStyle.copyWith(
      color:
          paymentReceived ? const Color(0xFF2E6D52) : const Color(0xFF6F6F6F),
      fontWeight: paymentReceived ? FontWeight.w700 : FontWeight.w500,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: _contenidoPago(
        context,
        item,
        isUpdating ? 'Guardando...' : etiqueta,
        detalleTransaccion,
        bodyStyle,
        estiloPago,
        paymentReceived: paymentReceived,
        isUpdating: isUpdating,
        puedeCorregirQr: puedeCorregirQr,
      ),
    );
  }

  Widget _contenidoPago(
    BuildContext context,
    VwSolicitudesServiciosCompletaRow item,
    String etiqueta,
    String? detalleTransaccion,
    TextStyle bodyStyle,
    TextStyle estiloPago, {
    required bool paymentReceived,
    required bool isUpdating,
    required bool puedeCorregirQr,
  }) {
    final solicitudId = item.solicitudId;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            TooltipSinBloquearScroll(
              message: paymentReceived
                  ? 'Pago recibido'
                  : isUpdating
                      ? 'Guardando pago'
                      : 'Marcar pago como recibido',
              child: InkWell(
                onTap: paymentReceived || solicitudId == null || isUpdating
                    ? null
                    : () => onMarkPaymentReceived(item),
                borderRadius: BorderRadius.circular(4.0),
                child: Container(
                  width: 24.0,
                  height: 24.0,
                  decoration: BoxDecoration(
                    color: paymentReceived
                        ? const Color(0xFF2E6D52)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(4.0),
                    border: Border.all(
                      color: paymentReceived
                          ? const Color(0xFF2E6D52)
                          : const Color(0xFF8B8B8B),
                      width: 1.5,
                    ),
                  ),
                  child: isUpdating
                      ? const Padding(
                          padding: EdgeInsets.all(4.0),
                          child: CircularProgressIndicator(strokeWidth: 2.0),
                        )
                      : paymentReceived
                          ? const Icon(Icons.check,
                              color: Colors.white, size: 18.0)
                          : null,
                ),
              ),
            ),
            const SizedBox(width: 8.0),
            Flexible(
              child: _textoCopiable(context, etiqueta, style: estiloPago),
            ),
            if (puedeCorregirQr)
              TooltipSinBloquearScroll(
                message: 'Corregir registro del pago QR',
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 30.0,
                    height: 30.0,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed:
                      isUpdating ? null : () => onUndoPaymentReceivedQr(item),
                  icon: isUpdating
                      ? const SizedBox(
                          width: 16.0,
                          height: 16.0,
                          child: CircularProgressIndicator(strokeWidth: 2.0),
                        )
                      : const Icon(
                          Icons.undo_rounded,
                          size: 18.0,
                          color: Color(0xFF9A5A00),
                        ),
                ),
              ),
          ],
        ),
        if (detalleTransaccion != null)
          _detallePagoSecundario(context, detalleTransaccion, bodyStyle),
      ],
    );
  }

  Widget _detallePagoSecundario(
    BuildContext context,
    String detalleTransaccion,
    TextStyle bodyStyle,
  ) {
    return Padding(
      padding: const EdgeInsets.only(left: 32.0, top: 2.0, right: 2.0),
      child: Tooltip(
        message: detalleTransaccion,
        child: Text(
          detalleTransaccion,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: bodyStyle.copyWith(
            fontSize: 11.0,
            color: FlutterFlowTheme.of(context).secondaryText,
          ),
        ),
      ),
    );
  }

  String? _detalleTransaccionPago(
    VwSolicitudesServiciosCompletaRow item,
    bool paymentReceived,
  ) {
    final proveedor = item.transaccionProveedorPago?.trim().toUpperCase();
    final estado = item.estadoTransaccionPasarela?.trim().toUpperCase();
    final metodo = _metodoTransaccionVisible(item.transaccionMetodoPago);
    final paymentPending = isPaymentPending(item.estadoPago);

    if (proveedor == 'QR' || item.pagoQrRegistrado == true) {
      if (paymentReceived) return 'QR · Confirmado manualmente';
      if (paymentPending) return 'QR · Pendiente de confirmación';
      return 'QR · ${paymentStatusLabel(item.estadoPago)}';
    }

    if (proveedor == 'WOMPI') {
      final estadoVisible = _estadoTransaccionVisible(estado);
      final detalleMetodo = metodo == null ? '' : ' · $metodo';
      return 'Wompi$detalleMetodo · $estadoVisible';
    }

    if (item.solicitudFormaPago == 'directo') {
      if (paymentReceived) return 'Pago directo · Confirmado manualmente';
      if (paymentPending) return 'Pago directo · Pendiente de confirmación';
      return 'Pago directo · ${paymentStatusLabel(item.estadoPago)}';
    }

    if (proveedor != null) {
      final estadoVisible =
          estado == null ? null : _estadoTransaccionVisible(estado);
      return estadoVisible == null
          ? proveedor
          : '$proveedor · $estadoVisible';
    }

    return paymentReceived
        ? 'Sin transacción de pasarela'
        : 'Sin transacción registrada';
  }

  String? _metodoTransaccionVisible(String? metodo) {
    final normalizado = metodo?.trim().toUpperCase();
    return switch (normalizado) {
      'CARD' || 'TARJETA' => 'Tarjeta',
      'NEQUI' => 'Nequi',
      'PSE' => 'PSE',
      null || '' => null,
      _ => metodo?.trim(),
    };
  }

  String _estadoTransaccionVisible(String? estado) => switch (estado) {
        'APPROVED' => 'Aprobada',
        'PENDING' || 'PENDING_PAYMENT' => 'Pendiente',
        'DECLINED' || 'REJECTED' => 'Rechazada',
        'VOIDED' || 'CANCELED' || 'CANCELLED' => 'Anulada',
        'FAILED' || 'ERROR' => 'Error',
        'EXPIRED' => 'Vencida',
        null || '' => 'Estado no disponible',
        _ => estado!,
      };
}

class TelefonoWhatsApp extends StatelessWidget {
  const TelefonoWhatsApp({super.key, required this.confirmado});

  final bool confirmado;

  @override
  Widget build(BuildContext context) {
    const gris = Color(0xFF565656);
    return Container(
      width: 13,
      height: 19,
      alignment: Alignment.bottomCenter,
      padding: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: confirmado ? const Color(0xFF239B59) : Colors.transparent,
        border: Border.all(
          color: confirmado ? const Color(0xFF0E683A) : gris,
          width: 1.4,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Container(
        width: 4,
        height: 1.4,
        decoration: BoxDecoration(
          color: confirmado ? Colors.white : gris,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }
}
