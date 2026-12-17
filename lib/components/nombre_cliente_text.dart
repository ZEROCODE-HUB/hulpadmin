import 'package:flutter/material.dart';
import '/flutter_flow/cliente_nombre_helpers.dart';
import 'tooltip_sin_bloquear_scroll.dart';

/// Conserva el nombre completo accesible incluso en las celdas estrechas.
class NombreClienteText extends StatelessWidget {
  const NombreClienteText({
    super.key,
    required this.nombre,
    this.style,
  });

  final String? nombre;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final visible = nombreClienteVisible(nombre);
    return TooltipSinBloquearScroll(
      message: visible,
      child: Text(
        visible,
        style: style,
        softWrap: true,
        maxLines: null,
        overflow: TextOverflow.visible,
      ),
    );
  }
}
