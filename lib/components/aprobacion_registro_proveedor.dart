import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '/backend/registro_proveedor_revision.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/upload_data.dart';
import 'documentos_proveedor.dart';
import 'hulp_modal_actions.dart';
import 'modal_con_encabezado_fijo.dart';

class AprobacionRegistroProveedor extends StatefulWidget {
  const AprobacionRegistroProveedor({
    super.key,
    required this.usuario,
    required this.registro,
    required this.hojaVida,
    this.nombreProveedor,
    this.onGuardado,
  });

  final UsuariosRow usuario;
  final RegistroProveedorRevision? registro;
  final String? hojaVida;
  final String? nombreProveedor;
  final VoidCallback? onGuardado;

  @override
  State<AprobacionRegistroProveedor> createState() =>
      _AprobacionRegistroProveedorState();
}

class _AprobacionRegistroProveedorState
    extends State<AprobacionRegistroProveedor> {
  static const _controles = {
    'antecedentes': 'Antecedentes',
    'referencias': 'Referencias',
    'certificaciones': 'Certificaciones',
    'datos': 'Datos personales y bancarios',
  };

  final _marcados = <String, bool>{};
  final _archivos = <String, SelectedFile>{};
  final _envioAnterior = const Uuid().v4();
  bool _guardando = false;

  bool get _aprobado =>
      widget.registro?.aprobado ?? (widget.usuario.verificado == 'verificado');

  Map<String, String> get _adjuntosRequeridos {
    if (widget.registro != null)
      return {'contrato_firmado': 'Contrato firmado'};
    final rutas = rutasDocumentosAnteriores(widget.usuario);
    return {
      for (final tipo in documentosAnterioresProveedor.entries)
        if (rutas[tipo.key]?.trim().isNotEmpty != true)
          tipo.key:
              tipo.key == 'contrato' ? 'Contrato firmado' : tipo.value.titulo,
    };
  }

  bool get _listo =>
      _controles.keys.every((clave) => _marcados[clave] == true) &&
      _adjuntosRequeridos.keys.every(_archivos.containsKey);

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _elegir(String tipo) async {
    try {
      final archivo = await RegistroProveedorRevision.seleccionarArchivo();
      if (!mounted || archivo == null) return;
      setState(() => _archivos[tipo] = archivo);
    } on FormatException catch (error) {
      if (mounted) _mensaje(error.message);
    }
  }

  Future<void> _aprobar() async {
    if (_guardando || _aprobado || !_listo) return;
    setState(() => _guardando = true);
    try {
      final proveedor = widget.usuario.id;
      final registro = await RegistroProveedorRevision.consultar(proveedor);
      if (registro != null) {
        if (!registro.aprobado) {
          final contrato = _archivos['contrato_firmado'];
          if (contrato == null) throw StateError('La inscripción cambió');
          await registro.aprobar(
            proveedor,
            _marcados,
            contrato,
            _archivos['seguridad_social'],
          );
        }
      } else {
        final usuarios = await UsuariosTable()
            .querySingleRow(queryFn: (q) => q.eq('id', proveedor));
        final usuario = usuarios.single;
        if (usuario.verificado != 'verificado') {
          await RegistroProveedorRevision.aprobarAnterior(
            usuario,
            _archivos,
            _envioAnterior,
          );
        }
      }
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent == true)
        Navigator.of(context).pop();
      widget.onGuardado?.call();
    } catch (_) {
      if (mounted)
        _mensaje('No se pudo aprobar la inscripción. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  static const _verde = Color(0xFF07533F);
  static const _borde = Color(0xFFDAD6CE);
  static const _cabecera = Color(0xFFF4F2ED);

  @override
  Widget build(BuildContext context) {
    final habilitado = !_aprobado && !_guardando;
    final completadas = _aprobado
        ? _controles.length
        : _marcados.values.where((marcada) => marcada).length;
    final puedeAprobar = habilitado && _listo;
    final nombre =
        widget.nombreProveedor?.trim() ?? widget.usuario.nombreVisible;
    final anchoPantalla = MediaQuery.sizeOf(context).width;
    final margen = anchoPantalla < 600 ? 16.0 : 24.0;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 1040,
          maxHeight: MediaQuery.sizeOf(context).height - 32,
        ),
        child: Material(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.fromLTRB(margen, margen, margen, 16),
            child: ModalConEncabezadoFijo(
              encabezado: EncabezadoModal(
                alinearTituloIzquierda: true,
                habilitado: !_guardando,
                titulo: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Aceptar inscripción',
                        style: TextStyle(
                          color: _verde,
                          fontSize: anchoPantalla < 520 ? 18 : 24,
                          fontWeight: FontWeight.w700,
                        )),
                    if (nombre.isNotEmpty)
                      Text(nombre,
                          style: const TextStyle(
                              fontSize: 21, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              fijarPie: true,
              cuerpo: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 22),
                  if (_aprobado) ...[
                    const Text('Inscripción aprobada',
                        style: TextStyle(
                            color: _verde, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                  ],
                  _columnas(
                    minimo: 720,
                    espacio: 18,
                    izquierda: _verificaciones(habilitado, completadas),
                    derecha: _documentos(),
                  ),
                  if (!_aprobado && _adjuntosRequeridos.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _panel(
                      'Archivos para aprobar',
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: _adjuntosParaAprobar(habilitado),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  KeyedSubtree(
                    key: modalFixedFooterKey,
                    child: _pie(context, puedeAprobar),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _columnas({
    required double minimo,
    required Widget izquierda,
    required Widget derecha,
    double espacio = 14,
  }) =>
      LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < minimo) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [izquierda, SizedBox(height: espacio), derecha],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: izquierda),
            SizedBox(width: espacio),
            Expanded(child: derecha),
          ],
        );
      });

  Widget _panel(String titulo, Widget contenido, {Widget? indicador}) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: _borde),
        borderRadius: BorderRadius.circular(10),
        color: const Color(0xFFFCFBF9),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: _cabecera,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text(titulo,
                      style: const TextStyle(
                          color: _verde,
                          fontSize: 21,
                          fontWeight: FontWeight.w800)),
                  if (indicador != null) indicador,
                ],
              ),
            ),
          ),
          contenido,
        ],
      ),
    );
  }

  Widget _etiqueta(String texto, Color fondo, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration:
          BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
      child: Text(texto,
          style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    );
  }

  Widget _verificaciones(bool habilitado, int completadas) {
    return _panel(
      'Verificaciones',
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (final control in _controles.entries) ...[
              if (control.key != _controles.keys.first)
                const Divider(height: 1, color: _borde),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: CheckboxListTile(
                  title: Text(control.value),
                  activeColor: _verde,
                  value: _aprobado || _marcados[control.key] == true,
                  onChanged: habilitado
                      ? (valor) =>
                          setState(() => _marcados[control.key] = valor == true)
                      : null,
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ],
        ),
      ),
      indicador: _etiqueta(
        '$completadas de ${_controles.length} verificadas',
        const Color(0xFFDFEDDF),
        _verde,
      ),
    );
  }

  Widget _documentos() {
    final documentos = ArchivoRegistroProveedor.delRegistro(
      widget.usuario,
      widget.registro,
      widget.hojaVida,
    );
    return _panel(
      'Documentos del registro',
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (final documento in documentos) ...[
              if (documento != documentos.first)
                const Divider(height: 1, color: _borde),
              _filaDocumento(
                  documento.titulo, documento.ruta, documento.bucket),
            ],
          ],
        ),
      ),
    );
  }

  Widget _filaDocumento(String titulo, String? ruta, String bucket) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 43),
      child: Row(
        children: [
          const Icon(Icons.insert_drive_file_outlined, size: 20, color: _verde),
          const SizedBox(width: 10),
          Expanded(child: Text(titulo, style: const TextStyle(fontSize: 15))),
          if (ruta != null && ruta.trim().isNotEmpty)
            TextButton(
              onPressed: () => mostrarVistaDocumento(context,
                  titulo: titulo, ruta: ruta, bucket: bucket),
              style: TextButton.styleFrom(foregroundColor: _verde),
              child: const Text('Ver',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            )
          else
            const Text('Sin archivo', style: TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _adjuntosParaAprobar(bool habilitado) {
    final adjuntos = {
      ..._adjuntosRequeridos,
      if (widget.registro != null)
        'seguridad_social': 'Soporte de seguridad social',
    };
    return LayoutBuilder(builder: (context, constraints) {
      const espacio = 14.0;
      final ancho = constraints.maxWidth < 670
          ? constraints.maxWidth
          : (constraints.maxWidth - espacio) / 2;
      return Wrap(
        spacing: espacio,
        runSpacing: espacio,
        children: [
          for (final adjunto in adjuntos.entries)
            SizedBox(
              width: ancho,
              child: _adjunto(
                adjunto.value,
                _archivos[adjunto.key],
                obligatorio: adjunto.key != 'seguridad_social',
                onPressed: habilitado ? () => _elegir(adjunto.key) : null,
              ),
            ),
        ],
      );
    });
  }

  Widget _adjunto(String titulo, SelectedFile? archivo,
      {required bool obligatorio, required VoidCallback? onPressed}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _borde),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
                color: _cabecera, borderRadius: BorderRadius.circular(8)),
            padding: const EdgeInsets.all(9),
            child:
                const Icon(Icons.file_upload_outlined, color: _verde, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                _etiqueta(
                  obligatorio ? 'Obligatorio' : 'Opcional',
                  obligatorio ? const Color(0xFFFBE0DC) : _cabecera,
                  obligatorio ? const Color(0xFF8A3221) : Colors.black87,
                ),
                if (archivo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(archivo.originalFilename,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: _verde,
              side: BorderSide(color: onPressed == null ? _borde : _verde),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(archivo == null ? 'Adjuntar' : 'Cambiar'),
          ),
        ],
      ),
    );
  }

  Widget _pie(BuildContext context, bool puedeAprobar) {
    final acciones = Wrap(
      spacing: 10,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      children: [
        hulpModalCloseButton(
          text: 'Cerrar',
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
        ),
        if (!_aprobado)
          hulpModalPrimaryButton(
            context: context,
            onPressed: puedeAprobar ? _aprobar : null,
            child: Text(_guardando ? 'Guardando…' : 'Aceptar inscripción'),
          ),
      ],
    );
    if (_aprobado || puedeAprobar || _guardando) {
      return Align(alignment: AlignmentDirectional.centerEnd, child: acciones);
    }
    final ayuda = Text(widget.registro != null
        ? 'Completa las verificaciones y adjunta el contrato'
        : _adjuntosRequeridos.isEmpty
            ? 'Completa las verificaciones'
            : 'Completa las verificaciones y adjunta los archivos faltantes');
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 680) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ayuda,
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerEnd, child: acciones),
          ],
        );
      }
      return Row(children: [Expanded(child: ayuda), acciones]);
    });
  }
}
