import 'package:flutter/material.dart';

import '/backend/registro_proveedor_revision.dart';
import '/backend/supabase/supabase.dart';
import '/components/documentos_proveedor.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/tipo_documento.dart';
import '/flutter_flow/flutter_flow_util.dart';

class RegistroDetalleProveedor extends StatelessWidget {
  const RegistroDetalleProveedor({
    super.key,
    required this.usuario,
    required this.registro,
    required this.cuenta,
    required this.documentos,
    required this.editarDatos,
    required this.editarCuenta,
    required this.verDocumentos,
    required this.verReferencias,
  });

  final UsuariosRow usuario;
  final RegistroProveedorRevision? registro;
  final CuentasBancariasRow? cuenta;
  final List<ArchivoRegistroProveedor> documentos;
  final VoidCallback editarDatos;
  final VoidCallback? editarCuenta;
  final VoidCallback verDocumentos;
  final VoidCallback verReferencias;

  @override
  Widget build(BuildContext context) {
    final datos = registro?.datos ?? const <String, dynamic>{};
    final principales = Column(
      children: [
        _TarjetaFicha(
          titulo: 'Datos personales',
          accion: _editar('Editar datos personales', editarDatos),
          children: [
            _campos(context, [
              (
                'Tipo de documento',
                normalizarTipoDocumento(usuario.tipoDocumento)
              ),
              ('Número de documento', usuario.numeroDocumento),
              ('Fecha de expedición', _fecha(datos['fecha_expedicion'])),
              ('Fecha de nacimiento', _fecha(datos['fecha_nacimiento'])),
              ('Correo electrónico', usuario.correoElectronico),
              ('Dirección', usuario.direccion),
              ('País', usuario.pais),
              ('Ciudad', usuario.ciudad),
              (
                'Teléfono',
                [usuario.codigoPais, usuario.telefono]
                    .whereType<String>()
                    .where((s) => s.trim().isNotEmpty)
                    .join(' ')
              ),
            ]),
            const Divider(height: 24),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _red('Instagram', usuario.redesSociales.elementAtOrNull(0)),
                _red('Facebook', usuario.redesSociales.elementAtOrNull(1)),
              ],
            ),
            const Divider(height: 24),
            _subtitulo(context, 'Contacto de emergencia'),
            _campos(context, [
              ('Nombre', datos['emergencia_nombre'] as String?),
              ('Parentesco', datos['emergencia_parentesco'] as String?),
              (
                'Teléfono de emergencia',
                datos['emergencia_telefono'] as String?
              ),
            ]),
          ],
        ),
        const SizedBox(height: 18),
        _TarjetaFicha(
          titulo: 'Datos bancarios y seguridad social',
          accion: _editar('Editar facturación', editarCuenta),
          children: [
            _campos(context, [
              ('Entidad bancaria', cuenta?.entidadBancaria),
              ('Tipo de cuenta', cuenta?.tipoCuenta),
              ('Número de cuenta', cuenta?.numeroCuenta),
              ('RUT / NIT', usuario.registroTributario),
              ('Titular de la cuenta', cuenta?.nombreTitular),
              (
                '¿Cuenta a su nombre?',
                switch (datos['cuenta_propia']) {
                  true => 'Sí',
                  false => 'No',
                  _ => null,
                }
              ),
              if (datos['cuenta_propia'] == false)
                (
                  'Relación con el titular',
                  datos['relacion_titular'] as String?
                ),
            ]),
            const Divider(height: 24),
            _subtitulo(context, 'Seguridad social'),
            _campos(context, [
              ('EPS', datos['eps'] as String?),
              ('ARL', datos['arl'] as String?),
              ('Fondo de pensiones', datos['pension'] as String?),
            ]),
          ],
        ),
      ],
    );
    final secundarios = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DocumentosDetalleProveedor(
          documentos: documentos,
          pie: TextButton(
            onPressed: verDocumentos,
            child: const Text('Ver documentos'),
          ),
        ),
        const SizedBox(height: 18),
        _TarjetaFicha(
          titulo: 'Autorizaciones',
          children: [
            for (final (tipo, titulo) in const [
              ('tratamiento_datos', 'Tratamiento de datos personales'),
              ('consulta_antecedentes', 'Consulta de antecedentes'),
              ('terminos_condiciones', 'Términos y condiciones'),
            ])
              _AutorizacionFicha(
                  titulo: titulo, valor: registro?.autorizaciones[tipo]),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: verReferencias,
            icon: const Icon(Icons.arrow_forward, size: 16),
            label: const Text('Ver servicios y referencias'),
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 850
          ? Column(
              children: [principales, const SizedBox(height: 18), secundarios])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: principales),
                const SizedBox(width: 18),
                Expanded(flex: 3, child: secundarios),
              ],
            ),
    );
  }

  Widget _editar(String tooltip, VoidCallback? onPressed) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: const Icon(Icons.edit_outlined, size: 18),
      );

  Widget _red(String nombre, String? url) {
    final uri = Uri.tryParse(url?.trim() ?? '');
    final esEnlace = uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    final texto = url?.trim().isNotEmpty == true
        ? '$nombre · ${url!.trim()}'
        : '$nombre · No registrado';
    return TextButton(
      onPressed: esEnlace ? () => launchURL(uri.toString()) : null,
      child: Text(texto),
    );
  }
}

class DocumentosDetalleProveedor extends StatelessWidget {
  const DocumentosDetalleProveedor(
      {super.key, required this.documentos, this.pie});

  final List<ArchivoRegistroProveedor> documentos;
  final Widget? pie;

  @override
  Widget build(BuildContext context) => _TarjetaFicha(
        titulo: 'Documentos de registro',
        children: [
          for (final documento in documentos)
            _filaDocumento(context, documento),
          if (pie != null)
            Align(alignment: AlignmentDirectional.centerStart, child: pie!),
        ],
      );

  Widget _filaDocumento(
      BuildContext context, ArchivoRegistroProveedor documento) {
    return Row(
      children: [
        const Icon(Icons.description_outlined, size: 18),
        const SizedBox(width: 9),
        Expanded(child: Text(documento.titulo)),
        if (documento.disponible)
          TextButton.icon(
            onPressed: () => mostrarVistaDocumento(
              context,
              titulo: documento.titulo,
              ruta: documento.ruta,
              bucket: documento.bucket,
            ),
            label: const Text('Abrir'),
            icon: const Icon(Icons.open_in_new, size: 14),
          )
        else
          Text('Sin archivo',
              style:
                  TextStyle(color: FlutterFlowTheme.of(context).secondaryText)),
      ],
    );
  }
}

class _AutorizacionFicha extends StatelessWidget {
  const _AutorizacionFicha({required this.titulo, this.valor});

  final String titulo;
  final Object? valor;

  @override
  Widget build(BuildContext context) {
    final datos = valor is Map ? valor as Map : const {};
    final fecha = _fecha(datos['aceptada_en'], conHora: true);
    final version = datos['version']?.toString();
    final detalles = [
      fecha,
      if (version?.isNotEmpty == true) 'Versión $version'
    ].whereType<String>().join(' · ');
    final aceptada = fecha != null;
    final tema = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: aceptada
                      ? const Color(0xFFE0F2E6)
                      : tema.primaryBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(aceptada ? 'Aceptada' : 'No registrada',
                    style: TextStyle(
                        color: aceptada ? tema.primary : tema.secondaryText,
                        fontSize: 12)),
              ),
              if (detalles.isNotEmpty)
                Text(detalles,
                    style: TextStyle(color: tema.secondaryText, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _TarjetaFicha extends StatelessWidget {
  const _TarjetaFicha(
      {required this.titulo, required this.children, this.accion});

  final String titulo;
  final List<Widget> children;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final tema = FlutterFlowTheme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tema.secondaryBackground,
        border: Border.all(color: tema.alternate),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(titulo,
                      style: tema.titleMedium
                          .copyWith(fontWeight: FontWeight.w700))),
              if (accion != null) accion!,
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

Widget _subtitulo(BuildContext context, String titulo) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(titulo, style: FlutterFlowTheme.of(context).titleSmall),
    );

Widget _campos(BuildContext context, List<(String, String?)> campos) {
  final tema = FlutterFlowTheme.of(context);
  return LayoutBuilder(builder: (context, constraints) {
    final columnas = constraints.maxWidth >= 490
        ? 3
        : constraints.maxWidth >= 310
            ? 2
            : 1;
    const espacio = 12.0;
    final ancho = (constraints.maxWidth - (columnas - 1) * espacio) / columnas;
    return Wrap(
      spacing: espacio,
      runSpacing: 10,
      children: [
        for (final (titulo, valor) in campos)
          SizedBox(
            width: ancho,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo,
                    style: tema.bodySmall.copyWith(color: tema.secondaryText)),
                const SizedBox(height: 2),
                SelectableText(
                    valor?.trim().isNotEmpty == true
                        ? valor!.trim()
                        : 'No registrado',
                    style: tema.bodyMedium),
              ],
            ),
          ),
      ],
    );
  });
}

String? _fecha(Object? valor, {bool conHora = false}) {
  final fecha = DateTime.tryParse(valor?.toString() ?? '');
  if (fecha == null) return null;
  return conHora
      ? DateFormat('dd/MM/yyyy HH:mm')
          .format(fecha.toUtc().subtract(const Duration(hours: 5)))
      : DateFormat('dd/MM/yyyy').format(fecha);
}
