import 'package:flutter/material.dart';
import '/backend/facturacion_solicitudes.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/dialog_helpers.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'editar_cliente_modal.dart';
import 'hulp_modal_actions.dart';
import 'modal_con_encabezado_fijo.dart';
import 'texto_copiable.dart';
import 'tooltip_sin_bloquear_scroll.dart';

const _verdeFactura = Color(0xFF0B7046);

class TicketFacturacion extends StatelessWidget {
  const TicketFacturacion({
    super.key,
    required this.numero,
    this.facturado = false,
    this.requiereFe = false,
    this.apilado = false,
    this.guardando = false,
    this.onFacturar,
    this.onDesmarcar,
    this.estilo,
  });

  final String numero;
  final bool facturado, requiereFe, apilado, guardando;
  final VoidCallback? onFacturar, onDesmarcar;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    final accion = guardando ? null : (facturado ? onDesmarcar : onFacturar);
    final texto = Text(numero,
        style: (estilo ?? const TextStyle()).copyWith(
          color: facturado ? _verdeFactura : estilo?.color,
          fontWeight: facturado ? FontWeight.w700 : estilo?.fontWeight,
        ));
    final numeroVisible = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (guardando)
          const SizedBox.square(
              dimension: 13, child: CircularProgressIndicator(strokeWidth: 2))
        else if (facturado)
          const Icon(Icons.check_rounded, color: _verdeFactura, size: 16),
        Flexible(child: texto),
      ],
    );
    final ticket = TooltipSinBloquearScroll(
      message: guardando
          ? 'Actualizando facturación'
          : facturado
              ? (accion == null ? 'Factura registrada' : 'Desmarcar facturación')
              : accion != null
                  ? 'Marcar como facturada'
                  : 'Facturación pendiente',
      child: accion == null
          ? numeroVisible
          : InkWell(
              borderRadius: BorderRadius.circular(4),
              onTap: accion,
              child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: numeroVisible),
            ),
    );
    if (!requiereFe) return ticket;
    const etiqueta = TooltipSinBloquearScroll(
      message: 'Factura personalizada',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(0xFFE9E7E5),
          borderRadius: BorderRadius.all(Radius.circular(5)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          child: Text('FE',
              style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF343434),
                  fontWeight: FontWeight.w600)),
        ),
      ),
    );
    return apilado
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              ticket,
              Padding(padding: const EdgeInsets.only(left: 10), child: etiqueta)
            ],
          )
        : Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [ticket, etiqueta]);
  }
}

Future<bool> editarPerfilFeDesdeSolicitud(
    BuildContext context, String clienteId) async {
  try {
    final perfiles = await UsuariosTable().queryRows(
      queryFn: (q) => q.eq('id', clienteId),
      limit: 1,
    );
    if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
      return false;
    }
    final perfil = perfiles.firstOrNull;
    if (perfil == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cliente no encontrado.')),
      );
      return false;
    }
    final cambio = await showMapSafeDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EditarClienteModal(
        perfil: perfil,
        abrirEnFacturacion: true,
      ),
    );
    return cambio == true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo cargar el perfil.')),
      );
    }
    return false;
  }
}

Future<void> mostrarDatosFe(BuildContext context,
    {String? clienteId, String? solicitudId}) {
  Future<Map<String, dynamic>> cargar() => solicitudId == null
      ? leerPerfilFe(clienteId!)
      : leerFeSolicitud(solicitudId);
  var futuro = cargar();
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, actualizar) {
        final theme = FlutterFlowTheme.of(context);
        void cerrar() => Navigator.pop(dialogContext);

        final contenido = FutureBuilder<Map<String, dynamic>>(
          future: futuro,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                  height: 64,
                  child: Center(child: CircularProgressIndicator()));
            }
            if (snapshot.hasError) {
              return Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('No se pudieron cargar los datos de facturación.'),
                TextButton(
                    onPressed: () => actualizar(() {
                      futuro = cargar();
                    }),
                    child: const Text('Reintentar')),
              ]);
            }
            final datos = snapshot.data;
            if (datos == null) {
              return const SizedBox(
                  height: 64,
                  child: Center(child: CircularProgressIndicator()));
            }
            final verCampos = solicitudId == null ||
                datos['copia_facturada'] == true ||
                datos['perfil_actual'] == true;
            final documento = datos['tipo_documento'];
            final campos = camposPerfilFe.entries.where(
              (campo) =>
                  campo.key != 'digito_verificacion' || documento == 'NIT',
            );
            final avisos = [
              if (datos['copia_facturada'] == true)
                'Datos guardados al registrar la factura.',
              if (datos['factura_sin_copia'] == 'consumidor_final')
                'La factura se registró con Requiere FE en No.',
              if (datos['factura_sin_copia'] == 'sin_datos')
                'La factura se registró sin copia de los datos fiscales.',
              if (datos['perfil_actual'] == true && datos['requiere_fe'] != false)
                'Pendiente de facturar. Se muestran los datos actuales del perfil del cliente.',
              if (datos['perfil_actual'] == true && datos['requiere_fe'] == false)
                'La solicitud no requiere FE. Se muestran los datos actuales del perfil del cliente.',
              if (!verCampos)
                'Esta solicitud no tiene datos de facturación guardados.',
            ];
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 20,
              children: [
                if (avisos.isNotEmpty) _AvisoDatosFacturacion(avisos: avisos),
                if (verCampos)
                  _FichaDatosFacturacion(
                    campos: campos,
                    datos: datos,
                  ),
              ],
            );
          },
        );

        return Dialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          constraints: const BoxConstraints(maxWidth: 680),
          backgroundColor: theme.secondaryBackground,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: 680,
            child: ModalConEncabezadoFijo(
              fijarPie: true,
              encabezado: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: EncabezadoModal(
                  titulo: Text(
                    'Datos de facturación',
                    textAlign: TextAlign.center,
                    style: theme.headlineSmall.copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onCerrar: cerrar,
                ),
              ),
              cuerpo: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                    child: contenido,
                  ),
                  Padding(
                    key: modalFixedFooterKey,
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if (solicitudId != null && clienteId != null)
                          FutureBuilder<Map<String, dynamic>>(
                            future: futuro,
                            builder: (context, snapshot) {
                              if (snapshot.data?['perfil_actual'] != true) {
                                return const SizedBox.shrink();
                              }
                              return TextButton(
                                onPressed: () async {
                                  final cambio = await editarPerfilFeDesdeSolicitud(
                                      dialogContext, clienteId);
                                  if (cambio && dialogContext.mounted) {
                                    actualizar(() {
                                      futuro = cargar();
                                    });
                                  }
                                },
                                child: const Text('Editar facturación del cliente'),
                              );
                            },
                          ),
                        SizedBox(
                          width: 110,
                          child: hulpModalSecondaryButton(
                            context: context,
                            text: 'Cerrar',
                            onPressed: cerrar,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _AvisoDatosFacturacion extends StatelessWidget {
  const _AvisoDatosFacturacion({required this.avisos});

  final List<String> avisos;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFE2EEE7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.description_outlined, color: theme.primary, size: 36),
          const SizedBox(width: 14),
          Container(width: 1, height: 52, color: const Color(0xFF9AB8AB)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                for (final aviso in avisos)
                  Text(
                    aviso,
                    style: theme.bodyMedium.copyWith(fontSize: 17, height: 1.3),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FichaDatosFacturacion extends StatelessWidget {
  const _FichaDatosFacturacion({required this.campos, required this.datos});

  final Iterable<MapEntry<String, String>> campos;
  final Map<String, dynamic> datos;

  @override
  Widget build(BuildContext context) {
    final estilo = FlutterFlowTheme.of(context).bodyMedium.copyWith(
          fontSize: 17,
          height: 1.3,
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFC5C4C0)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: FlexColumnWidth(45),
            1: FlexColumnWidth(55),
          },
          border: const TableBorder(
            horizontalInside: BorderSide(color: Color(0xFFD6D4D0)),
          ),
          children: [
            for (final campo in campos)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 9, 12, 9),
                    child: Text(
                      campo.value,
                      style: estilo.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: TextoCopiable(
                      switch (datos[campo.key]) {
                        'natural' => 'Natural',
                        'juridica' => 'Jurídica',
                        final String valor => valor,
                        _ => 'Sin registrar',
                      },
                      style: estilo,
                      softWrap: true,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
