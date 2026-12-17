import 'package:flutter/material.dart';

import '/backend/marcadores_solicitud.dart';
import '/components/tooltip_sin_bloquear_scroll.dart';

const fondoRevisionSolicitud = Color(0xFFFFF3E8);
const fondoCambioSolicitud = Color(0xFFFFF8E1);
const bordeRevisionSolicitud = Color(0xFFE37825);
const bordeCambioSolicitud = Color(0xFFDAAE30);

class MarcadoresFilaSolicitud extends StatelessWidget {
  const MarcadoresFilaSolicitud({
    super.key,
    required this.estado,
    required this.onCambiar,
    this.guardando = false,
    this.error,
  });

  final MarcadoresSolicitud estado;
  final ValueChanged<MarcadorSolicitud> onCambiar;
  final bool guardando;
  final String? error;

  Widget _menu(Widget child, String etiqueta) {
    return TooltipSinBloquearScroll(
      message: 'Cambiar marcadores · $etiqueta',
      child: TooltipVisibility(
        visible: false,
        child: PopupMenuButton<MarcadorSolicitud>(
          key: ValueKey('menu-marcador-$etiqueta'),
          enabled: !guardando,
          onSelected: onCambiar,
          itemBuilder: (context) => [
            for (final marcador in MarcadorSolicitud.values)
              PopupMenuItem(
                value: marcador,
                child: Text(
                  '${estado.activo(marcador) ? 'Retirar' : 'Activar'} ${marcador.etiqueta}',
                ),
              ),
          ],
          child: child,
        ),
      ),
    );
  }

  Widget _pildora(MarcadorSolicitud marcador, Color fondo, Color texto) =>
      _menu(
        DecoratedBox(
          decoration: BoxDecoration(
            color: fondo,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              '● ${marcador.etiqueta}',
              style: TextStyle(color: texto, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        marcador.etiqueta,
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (estado.revision)
          _pildora(MarcadorSolicitud.revision, const Color(0xFFFFE5D1),
              const Color(0xFF973A0A)),
        if (estado.cambio)
          _pildora(MarcadorSolicitud.cambio, const Color(0xFFFFEFB1),
              const Color(0xFF6B4B00)),
        if (!estado.revision && !estado.cambio)
          _menu(
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 5, horizontal: 4),
              child:
                  Text('+ Marcar', style: TextStyle(color: Color(0xFF0B6244))),
            ),
            'Sin marcador',
          ),
        if (guardando)
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: 'Guardando marcador',
            ),
          ),
        if (error != null)
          TooltipSinBloquearScroll(
            message: error!,
            child: Icon(Icons.error_outline,
                size: 18, color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
