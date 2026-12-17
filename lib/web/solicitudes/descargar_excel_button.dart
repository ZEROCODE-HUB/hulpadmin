import 'package:flutter/material.dart';

class DescargarExcelButton extends StatefulWidget {
  const DescargarExcelButton({
    super.key,
    required this.cantidad,
    required this.descargar,
  });

  final int cantidad;
  final Future<void> Function()? descargar;

  @override
  State<DescargarExcelButton> createState() => _DescargarExcelButtonState();
}

class _DescargarExcelButtonState extends State<DescargarExcelButton> {
  bool _descargando = false;

  Future<void> _descargar() async {
    final descargar = widget.descargar;
    if (descargar == null || _descargando) return;
    setState(() => _descargando = true);
    try {
      await descargar();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error is StateError
            ? error.message
            : 'No se pudo descargar el Excel. Intenta de nuevo.'),
      ));
    } finally {
      if (mounted) setState(() => _descargando = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 40,
        child: OutlinedButton.icon(
          onPressed:
              widget.cantidad == 0 || widget.descargar == null || _descargando
                  ? null
                  : _descargar,
          icon: _descargando
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_outlined),
          label: Text(_descargando
              ? 'Descargando…'
              : 'Descargar Excel (${widget.cantidad})'),
        ),
      );
}
