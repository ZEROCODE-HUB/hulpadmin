import 'package:flutter/material.dart';

import '/backend/registro_proveedor_revision.dart';
import '/backend/supabase/supabase.dart';
import 'aprobacion_registro_proveedor.dart';

class AceptarProveedorWidget extends StatefulWidget {
  const AceptarProveedorWidget({
    super.key,
    required this.idproveedor,
    this.nombreProveedor,
    this.onGuardado,
  });

  final String? idproveedor;
  final String? nombreProveedor;
  final VoidCallback? onGuardado;

  @override
  State<AceptarProveedorWidget> createState() => _AceptarProveedorWidgetState();
}

class _AceptarProveedorWidgetState extends State<AceptarProveedorWidget> {
  late var _datos = _cargar();

  Future<(UsuariosRow, RegistroProveedorRevision?, String?)> _cargar() async {
    final id = widget.idproveedor;
    if (id == null || id.isEmpty) {
      throw StateError('Falta el identificador del proveedor');
    }
    final (usuarios, registro, hojaVida) = await (
      UsuariosTable().querySingleRow(queryFn: (q) => q.eq('id', id)),
      RegistroProveedorRevision.consultar(id),
      RegistroProveedorRevision.consultarHojaVida(id),
    ).wait;
    return (usuarios.single, registro, hojaVida);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(UsuariosRow, RegistroProveedorRevision?, String?)>(
      future: _datos,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final datos = snapshot.data;
        if (datos == null) {
          return AlertDialog(
            title: const Text('No se pudo cargar la inscripción'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cerrar'),
              ),
              TextButton(
                onPressed: () => setState(() => _datos = _cargar()),
                child: const Text('Reintentar'),
              ),
            ],
          );
        }
        final (usuario, registro, hojaVida) = datos;
        return AprobacionRegistroProveedor(
          usuario: usuario,
          registro: registro,
          hojaVida: hojaVida,
          nombreProveedor: widget.nombreProveedor,
          onGuardado: widget.onGuardado,
        );
      },
    );
  }
}
