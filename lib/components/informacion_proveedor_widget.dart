import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '/backend/supabase/supabase.dart';
import '/backend/registro_proveedor_revision.dart';
import '/components/documentos_proveedor.dart';
import '/components/hulp_modal_actions.dart';
import '/components/modal_con_encabezado_fijo.dart';
import '/custom_code/widgets/index.dart' as custom_widgets;
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/tipo_documento.dart';

export 'informacion_proveedor_model.dart';

class InformacionProveedorWidget extends StatefulWidget {
  const InformacionProveedorWidget({
    super.key,
    required this.proveedorId,
  });

  final String? proveedorId;

  @override
  State<InformacionProveedorWidget> createState() =>
      _InformacionProveedorWidgetState();
}

class _InformacionProveedorWidgetState
    extends State<InformacionProveedorWidget> {
  static const _fondoPerfil = BoxDecoration(
    color: Color(0xFFEAF4EE),
    borderRadius: BorderRadius.all(Radius.circular(10.0)),
  );

  late Future<List<UsuariosRow>> _usuarioFuture;
  late Future<List<CuentasBancariasRow>> _cuentasFuture;
  late Future<List<CertificacionesRow>> _certificacionesFuture;
  late Future<List<ReferenciasLaboralesRow>> _referenciasFuture;
  late Future<List<ProfesionalServiciosRow>> _serviciosFuture;
  late Future<({String? ruta, bool error})> _hojaVidaFuture;
  late Future<RegistroProveedorRevision?> _registroFuture;

  @override
  void initState() {
    super.initState();
    _prepararConsultas();
  }

  @override
  void didUpdateWidget(covariant InformacionProveedorWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.proveedorId != widget.proveedorId) {
      _prepararConsultas();
    }
  }

  void _prepararConsultas() {
    _registroFuture = RegistroProveedorRevision.consultar(widget.proveedorId);
    _hojaVidaFuture = _consultarHojaVida(widget.proveedorId);
    _usuarioFuture = UsuariosTable().querySingleRow(
      queryFn: (q) => q.eqOrNull('id', widget.proveedorId),
    );
    _cuentasFuture = CuentasBancariasTable().queryRows(
      queryFn: (q) => q.eqOrNull('usuario_id', widget.proveedorId),
    );
    _certificacionesFuture = CertificacionesTable().queryRows(
      queryFn: (q) => q.eqOrNull('usuario_id', widget.proveedorId),
    );
    _referenciasFuture = ReferenciasLaboralesTable().queryRows(
      queryFn: (q) => q.eqOrNull('usuario_id', widget.proveedorId),
    );
    _serviciosFuture = ProfesionalServiciosTable().queryRows(
      queryFn: (q) => q.eqOrNull('usuario_id', widget.proveedorId),
    );
  }

  Future<({String? ruta, bool error})> _consultarHojaVida(
    String? proveedorId,
  ) async {
    if (proveedorId == null || proveedorId.isEmpty) {
      return (ruta: null, error: false);
    }
    try {
      final fila = await SupaFlow.client
          .from('hojas_vida_proveedor')
          .select('ruta')
          .eq('proveedor_id', proveedorId)
          .maybeSingle();
      return (ruta: fila?['ruta'] as String?, error: false);
    } catch (_) {
      return (ruta: null, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final theme = FlutterFlowTheme.of(context);
    final modalWidth = math.min(1220.0, size.width - 32.0).toDouble();
    final modalHeight = math.min(920.0, size.height * 0.92).toDouble();

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
        child: SizedBox(
          width: modalWidth,
          height: modalHeight,
          child: Material(
            color: theme.secondaryBackground,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(20.0),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 16.0),
              child: FutureBuilder<List<UsuariosRow>>(
                future: _usuarioFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return _modalFrame(
                      context,
                      const Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return _modalFrame(
                      context,
                      _emptyState(
                        context,
                        'No se pudo cargar la información del proveedor.',
                        icon: Icons.error_outline,
                      ),
                    );
                  }

                  final usuarios = snapshot.data ?? const <UsuariosRow>[];
                  if (usuarios.isEmpty) {
                    return _modalFrame(
                      context,
                      _emptyState(
                        context,
                        'No se encontró la información de este proveedor.',
                        icon: Icons.person_off_outlined,
                      ),
                    );
                  }

                  return _modalFrame(
                    context,
                    _detalleProveedor(context, usuarios.first),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _modalFrame(BuildContext context, Widget contenido) {
    final theme = FlutterFlowTheme.of(context);
    return ModalConEncabezadoFijo(
      encabezado: Row(
        children: [
          Expanded(
            child: Text(
              'Información del proveedor',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: theme.primaryText,
                fontSize:
                    MediaQuery.sizeOf(context).width < 520.0 ? 18.0 : 24.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cerrar',
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close, color: theme.primaryText, size: 24.0),
          ),
        ],
      ),
      fijarPie: true,
      cuerpo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12.0, bottom: 16.0),
            child: contenido,
          ),
          Align(
            key: modalFixedFooterKey,
            alignment: AlignmentDirectional.centerEnd,
            child: hulpModalCloseButton(
              text: 'Cerrar',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detalleProveedor(BuildContext context, UsuariosRow usuario) {
    return FutureBuilder<RegistroProveedorRevision?>(
      future: _registroFuture,
      builder: (context, snapshot) {
        final registro = snapshot.data;
        final datos = registro?.datos ?? const <String, dynamic>{};
        final documentos = registro?.documentos ?? const <String, dynamic>{};
        final autorizaciones = registro?.autorizaciones ?? const {};
        final cargando = snapshot.connectionState != ConnectionState.done;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _resumen(context, usuario, datos, documentos),
            const SizedBox(height: 12.0),
            _datosLaborales(context, documentos),
            const SizedBox(height: 12.0),
            _tarjetaAutorizaciones(
              context,
              autorizaciones,
              cargando: cargando,
              error: snapshot.hasError,
            ),
            const SizedBox(height: 12.0),
            _serviciosOfrecidos(context),
          ],
        );
      },
    );
  }

  Widget _resumen(
    BuildContext context,
    UsuariosRow usuario,
    Map<String, dynamic> datos,
    Map<String, dynamic> documentos,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final perfil = _tarjetaPerfil(context, usuario, datos);
        final detalle = Column(
          key: const ValueKey('detalle-superior-proveedor'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _tarjetaIdentificacion(context, usuario, datos, documentos),
            const SizedBox(height: 8.0),
            _tarjetaContactoEmergencia(context, datos),
            const SizedBox(height: 8.0),
            _tarjetaDatosBancarios(context, usuario, datos, documentos),
          ],
        );

        if (constraints.maxWidth >= 920.0) {
          final anchoPerfil = (constraints.maxWidth * 0.25).clamp(220.0, 270.0);
          return Stack(
            children: [
              // La fila se mide dentro del área desplazable. El fondo usa
              // la altura resultante sin imponerle una altura al contenido.
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: anchoPerfil,
                child: const DecoratedBox(
                  key: ValueKey('fondo-perfil-proveedor'),
                  decoration: _fondoPerfil,
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: anchoPerfil, child: perfil),
                  const SizedBox(width: 12.0),
                  Expanded(child: detalle),
                ],
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(decoration: _fondoPerfil, child: perfil),
            const SizedBox(height: 10.0),
            detalle,
          ],
        );
      },
    );
  }

  Widget _tarjetaIdentificacion(
    BuildContext context,
    UsuariosRow usuario,
    Map<String, dynamic> datos,
    Map<String, dynamic> documentos,
  ) {
    return _panel(
      context,
      titulo: 'Identificación',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cuadriculaDatos(context, [
            _DatoProveedor('Tipo de documento',
                normalizarTipoDocumento(usuario.tipoDocumento)),
            _DatoProveedor('Número de documento', usuario.numeroDocumento),
            _DatoProveedor('Fecha de expedición',
                _formatearFecha(datos['fecha_expedicion'])),
            _DatoProveedor('Número de teléfono', _telefono(usuario)),
          ]),
          const SizedBox(height: 8.0),
          _filaDocumentos(
            context,
            etiqueta: 'Foto de la cédula',
            botones: [
              _botonDocumento(
                context,
                'Ver frente',
                documentos['cedula_frente']?.toString(),
                bucket: bucketRegistroProveedores,
              ),
              _botonDocumento(
                context,
                'Ver reverso',
                documentos['cedula_reverso']?.toString(),
                bucket: bucketRegistroProveedores,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tarjetaContactoEmergencia(
    BuildContext context,
    Map<String, dynamic> datos,
  ) {
    return _panel(
      context,
      titulo: 'Contacto de emergencia',
      child: _cuadriculaDatos(context, [
        _DatoProveedor('Nombre', datos['emergencia_nombre']?.toString()),
        _DatoProveedor(
            'Parentesco', datos['emergencia_parentesco']?.toString()),
        _DatoProveedor('Teléfono', datos['emergencia_telefono']?.toString()),
      ]),
    );
  }

  Widget _tarjetaDatosBancarios(
    BuildContext context,
    UsuariosRow usuario,
    Map<String, dynamic> datos,
    Map<String, dynamic> documentos,
  ) {
    return FutureBuilder<List<CuentasBancariasRow>>(
      future: _cuentasFuture,
      builder: (context, snapshot) {
        final cuentas = snapshot.data ?? const <CuentasBancariasRow>[];
        final cuenta = cuentas.isEmpty ? null : cuentas.first;
        final propia = datos['cuenta_propia'];
        final titularidad = propia == true
            ? 'Sí'
            : propia == false
                ? 'No · ${_valor(datos['relacion_titular']?.toString())}'
                : null;
        return _panel(
          context,
          titulo: 'Datos bancarios',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _cuadriculaDatos(context, [
                _DatoProveedor('Entidad', cuenta?.entidadBancaria),
                _DatoProveedor('Tipo de cuenta', cuenta?.tipoCuenta),
                _DatoProveedor('Número de cuenta', cuenta?.numeroCuenta),
                _DatoProveedor('RUT / NIT', usuario.registroTributario),
              ]),
              const SizedBox(height: 8.0),
              _filaDocumentos(
                context,
                etiqueta:
                    'Nombre del titular: ${_valor(cuenta?.nombreTitular)}',
                botones: [
                  _textoCompacto(
                    context,
                    titularidad == null
                        ? '¿Cuenta a su nombre? No registrado'
                        : '¿Cuenta a su nombre? $titularidad',
                  ),
                  _botonDocumento(
                    context,
                    'Certificado bancario',
                    documentos['certificado_bancario']?.toString(),
                    bucket: bucketRegistroProveedores,
                  ),
                  if (propia == false)
                    _botonDocumento(
                      context,
                      'Cédula del titular',
                      documentos['cedula_titular']?.toString(),
                      bucket: bucketRegistroProveedores,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _filaDocumentos(
    BuildContext context, {
    required String etiqueta,
    required List<Widget> botones,
  }) {
    final theme = FlutterFlowTheme.of(context);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6.0,
      runSpacing: 5.0,
      children: [
        Text(
          etiqueta,
          style: GoogleFonts.inter(
            color: theme.primaryText,
            fontSize: 12.0,
            fontWeight: FontWeight.w600,
          ),
        ),
        ...botones,
      ],
    );
  }

  Widget _botonDocumento(
    BuildContext context,
    String texto,
    String? ruta, {
    String bucket = kBucketDocumentosPrivados,
  }) {
    final theme = FlutterFlowTheme.of(context);
    final disponible = ruta != null && ruta.trim().isNotEmpty;
    return OutlinedButton(
      onPressed: !disponible
          ? null
          : () async {
              final url = await resolverUrlDocumento(
                ruta,
                bucketPrivado: bucket,
              );
              if (url == null) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Documento no disponible.')),
                  );
                }
                return;
              }
              try {
                await abrirDocumento(url);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('No se pudo abrir el documento.')),
                  );
                }
              }
            },
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.customColor1,
        disabledForegroundColor: theme.secondaryText,
        padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 6.0),
        minimumSize: const Size(0, 30.0),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(color: theme.tertiary.withValues(alpha: 0.65)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7.0)),
        textStyle:
            GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
      child: Text(disponible ? texto : '$texto · Sin archivo'),
    );
  }

  Widget _textoCompacto(BuildContext context, String texto) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F5F2),
        borderRadius: BorderRadius.circular(7.0),
        border: Border.all(color: theme.tertiary.withValues(alpha: 0.5)),
      ),
      child: Text(
        texto,
        style: GoogleFonts.inter(fontSize: 11.5, color: theme.primaryText),
      ),
    );
  }

  Widget _tarjetaAutorizaciones(
    BuildContext context,
    Map<String, dynamic> autorizaciones, {
    required bool cargando,
    required bool error,
  }) {
    final theme = FlutterFlowTheme.of(context);
    String detalle(String tipo) {
      if (cargando) return 'Consultando…';
      if (error) return 'No se pudo consultar';
      final raw = autorizaciones[tipo];
      if (raw is! Map) return 'No registrada';
      final fecha = _formatearFechaHora(raw['aceptada_en']);
      final version = raw['version']?.toString();
      return [
        'Aceptada',
        if (fecha != null) fecha,
        if (version != null && version.isNotEmpty) 'versión $version',
      ].join(' · ');
    }

    Widget autorizacion(String titulo, String valor) {
      final aceptada = valor.startsWith('Aceptada');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: GoogleFonts.inter(
              color: theme.primaryText,
              fontSize: 12.0,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4.0),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 3.0),
            decoration: BoxDecoration(
              color:
                  aceptada ? const Color(0xFFDFF3E5) : const Color(0xFFF3F1EE),
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: Text(
              valor,
              style: GoogleFonts.inter(
                color: aceptada ? const Color(0xFF075C4C) : theme.secondaryText,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    return _panel(
      context,
      titulo: 'Autorizaciones',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tratamiento = detalle('tratamiento_datos');
          final terminos = detalle('terminos_condiciones');
          final antecedentes = detalle('consulta_antecedentes');
          final elementos = [
            autorizacion(
                'Tratamiento de datos personales (Ley 1581)', tratamiento),
            autorizacion('Términos y condiciones', terminos),
            autorizacion('Consulta de antecedentes', antecedentes),
          ];
          if (constraints.maxWidth >= 700.0) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < elementos.length; index++) ...[
                  if (index > 0) const SizedBox(width: 12.0),
                  Expanded(child: elementos[index]),
                ],
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < elementos.length; index++) ...[
                if (index > 0) const SizedBox(height: 8.0),
                elementos[index],
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _tarjetaPerfil(
    BuildContext context,
    UsuariosRow usuario,
    Map<String, dynamic> datos,
  ) {
    final theme = FlutterFlowTheme.of(context);
    final correo = _valor(usuario.correoElectronico);
    final nombre = usuario.nombreVisible;
    final iniciales = usuario.nombreVisible
        .split(RegExp(r'\s+'))
        .where((parte) => parte.isNotEmpty)
        .map((parte) => parte.characters.first.toUpperCase())
        .take(2)
        .join();
    final fotoUrl = usuario.fotoPerfilUrl?.trim();
    final avatarIniciales = Center(
      child: Text(
        iniciales.isEmpty ? 'HP' : iniciales,
        style: GoogleFonts.inter(
          color: theme.customColor1,
          fontSize: 30.0,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final nacimiento =
        DateTime.tryParse(datos['fecha_nacimiento']?.toString() ?? '');
    final redes = usuario.redesSociales
        .where((red) => red.trim().isNotEmpty)
        .take(2)
        .toList();

    return Padding(
      padding: const EdgeInsets.all(14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 92.0,
              height: 92.0,
              decoration: const BoxDecoration(
                color: Color(0xFFD0E2D7),
                shape: BoxShape.circle,
              ),
              clipBehavior: Clip.antiAlias,
              child: fotoUrl == null || fotoUrl.isEmpty
                  ? avatarIniciales
                  : Image.network(
                      fotoUrl,
                      fit: BoxFit.cover,
                      semanticLabel: 'Foto de perfil del proveedor',
                      frameBuilder: (context, child, frame, synchronous) =>
                          frame == null ? avatarIniciales : child,
                      errorBuilder: (context, error, stackTrace) =>
                          avatarIniciales,
                    ),
            ),
          ),
          const SizedBox(height: 8.0),
          Text(
            nombre.isEmpty ? 'Proveedor sin nombre' : nombre,
            style: GoogleFonts.inter(
              color: theme.customColor1,
              fontSize: 16.0,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6.0),
          _perfilDato(context, 'Correo electrónico', correo),
          _perfilDato(context, 'Ciudad', _valor(usuario.ciudad)),
          _perfilDato(context, 'Dirección', _valor(usuario.direccion)),
          _perfilDato(
            context,
            'Fecha de nacimiento',
            nacimiento == null
                ? 'No registrado'
                : '${DateFormat('dd/MM/yyyy').format(nacimiento)} · ${_edad(nacimiento)} años',
          ),
          if (redes.isNotEmpty) ...[
            const SizedBox(height: 5.0),
            Text('Redes sociales',
                style: GoogleFonts.inter(
                    fontSize: 11.5, color: theme.secondaryText)),
            for (final red in redes)
              SelectableText(
                red,
                maxLines: 1,
                style: GoogleFonts.inter(
                  color: theme.primaryText,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _perfilDato(
    BuildContext context,
    String label,
    String value,
  ) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 5.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: GoogleFonts.inter(
                  fontSize: 11.5, color: theme.secondaryText)),
          const SizedBox(height: 1.0),
          SelectableText(
            value,
            style: GoogleFonts.inter(
              fontSize: 13.0,
              fontWeight: FontWeight.w600,
              color: theme.primaryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cuadriculaDatos(
    BuildContext context,
    List<_DatoProveedor> datos,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnas = constraints.maxWidth >= 760
            ? 4
            : constraints.maxWidth >= 420
                ? 2
                : 1;
        const gap = 12.0;
        final ancho = (constraints.maxWidth - gap * (columnas - 1)) / columnas;
        return Wrap(
          spacing: gap,
          runSpacing: 10.0,
          children: datos
              .map((dato) => SizedBox(
                    width: ancho,
                    child: _valorDato(context, dato.titulo, dato.valor),
                  ))
              .toList(),
        );
      },
    );
  }

  Widget _valorDato(BuildContext context, String titulo, String? valor) {
    final theme = FlutterFlowTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: GoogleFonts.inter(
            color: theme.secondaryText,
            fontSize: 12.0,
          ),
        ),
        const SizedBox(height: 2.0),
        SelectableText(
          _valor(valor),
          style: GoogleFonts.inter(
            color: theme.primaryText,
            fontSize: 14.0,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _panel(
    BuildContext context, {
    required String titulo,
    required Widget child,
  }) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.secondaryBackground,
        border: Border.all(color: theme.tertiary.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(13.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12.0, vertical: 7.0),
            decoration: const BoxDecoration(
              color: Color(0xFFF2F1EE),
              borderRadius: BorderRadius.vertical(top: Radius.circular(12.0)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: GoogleFonts.inter(
                      color: const Color(0xFF075C4C),
                      fontSize: 14.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(10.0), child: child),
        ],
      ),
    );
  }

  Widget _datosLaborales(
    BuildContext context,
    Map<String, dynamic> documentosRegistro,
  ) {
    return _panel(
      context,
      titulo: 'Datos laborales',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final documentos =
              _tarjetaDocumentosRegistro(context, documentosRegistro);
          final certificaciones = _tarjetaCertificaciones(context);
          final referencias = _tarjetaReferencias(context);
          if (constraints.maxWidth >= 900.0) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: documentos),
                const SizedBox(width: 12.0),
                Expanded(child: certificaciones),
                const SizedBox(width: 12.0),
                Expanded(child: referencias),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              documentos,
              const SizedBox(height: 12.0),
              certificaciones,
              const SizedBox(height: 12.0),
              referencias,
            ],
          );
        },
      ),
    );
  }

  Widget _subtarjeta(
    BuildContext context, {
    required String titulo,
    required Widget child,
    double? alto = 104.0,
  }) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.secondaryBackground,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.tertiary.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10.0, 7.0, 8.0, 7.0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: GoogleFonts.inter(
                      color: theme.primaryText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: alto == null ? null : alto - 32.0,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 9.0, vertical: 5.0),
              child: child,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaDocumentosRegistro(
    BuildContext context,
    Map<String, dynamic> documentosRegistro,
  ) {
    return _subtarjeta(
      context,
      titulo: 'Documentos de registro',
      alto: null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<({String? ruta, bool error})>(
            future: _hojaVidaFuture,
            builder: (context, snapshot) {
              final cargando = snapshot.connectionState != ConnectionState.done;
              return _documentoLaboral(
                context,
                'Hoja de vida',
                cargando ? null : snapshot.data?.ruta,
                mensaje: cargando
                    ? 'Cargando…'
                    : snapshot.data?.error == true
                        ? 'No se pudo consultar'
                        : 'Sin archivo',
                bucket: kBucketHojasDeVida,
              );
            },
          ),
          const SizedBox(height: 3.0),
          _documentoLaboral(
            context,
            'Cédula (frente y reverso)',
            documentosRegistro['cedula_frente']?.toString(),
            segundo: documentosRegistro['cedula_reverso']?.toString(),
          ),
        ],
      ),
    );
  }

  Widget _documentoLaboral(
    BuildContext context,
    String titulo,
    String? ruta, {
    String? segundo,
    String mensaje = 'Sin archivo',
    String bucket = bucketRegistroProveedores,
  }) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9F7),
        borderRadius: BorderRadius.circular(7.0),
        border: Border.all(color: theme.tertiary.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              ruta == null || ruta.isEmpty ? '$titulo · $mensaje' : titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: theme.primaryText,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (ruta != null && ruta.isNotEmpty)
            _botonDocumento(
              context,
              segundo == null ? 'Ver' : 'Frente',
              ruta,
              bucket: bucket,
            ),
          if (segundo != null && segundo.isNotEmpty)
            _botonDocumento(context, 'Reverso', segundo, bucket: bucket),
        ],
      ),
    );
  }

  Widget _tarjetaCertificaciones(BuildContext context) {
    return FutureBuilder<List<CertificacionesRow>>(
      future: _certificacionesFuture,
      builder: (context, snapshot) {
        final certificaciones = snapshot.data ?? const <CertificacionesRow>[];
        return _subtarjeta(
          context,
          titulo: 'Certificaciones',
          child: snapshot.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : snapshot.hasError
                  ? _emptyState(
                      context, 'No se pudieron cargar las certificaciones.',
                      icon: Icons.error_outline, compacto: true)
                  : certificaciones.isEmpty
                      ? _emptyState(
                          context,
                          'No hay certificaciones registradas.',
                          icon: Icons.workspace_premium_outlined,
                          compacto: true,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10.0, vertical: 6.0),
                          itemCount: certificaciones.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1.0),
                          itemBuilder: (context, index) {
                            final certificacion = certificaciones[index];
                            final nombreCertificacion =
                                certificacion.titulo?.trim() ?? '';
                            final tituloDocumento = nombreCertificacion.isEmpty
                                ? certificacion.entidadCertificadora
                                : '$nombreCertificacion · ${certificacion.entidadCertificadora}';
                            return _DocumentoProveedorCompacto(
                              documento: _DocumentoInfo(
                                tituloDocumento,
                                certificacion.documentoUrl,
                                'certificacion',
                              ),
                              proveedorId: certificacion.id,
                            );
                          },
                        ),
        );
      },
    );
  }

  Widget _tarjetaReferencias(BuildContext context) {
    return FutureBuilder<List<ReferenciasLaboralesRow>>(
      future: _referenciasFuture,
      builder: (context, snapshot) {
        final referencias = snapshot.data ?? const <ReferenciasLaboralesRow>[];
        return _subtarjeta(
          context,
          titulo: 'Referencias',
          child: snapshot.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : snapshot.hasError
                  ? _emptyState(
                      context, 'No se pudieron cargar las referencias.',
                      icon: Icons.error_outline, compacto: true)
                  : referencias.isEmpty
                      ? _emptyState(
                          context,
                          'No hay referencias registradas.',
                          icon: Icons.people_outline,
                          compacto: true,
                        )
                      : Scrollbar(
                          thumbVisibility: true,
                          child: ListView.separated(
                            padding:
                                const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 4.0),
                            itemCount: referencias.length,
                            separatorBuilder: (_, __) => Divider(
                              height: 12.0,
                              color: FlutterFlowTheme.of(context)
                                  .tertiary
                                  .withValues(alpha: 0.45),
                            ),
                            itemBuilder: (context, index) {
                              final referencia = referencias[index];
                              return _referencia(context, referencia);
                            },
                          ),
                        ),
        );
      },
    );
  }

  Widget _referencia(
    BuildContext context,
    ReferenciasLaboralesRow referencia,
  ) {
    final theme = FlutterFlowTheme.of(context);
    final resumen = [
      referencia.nombreReferencia,
      referencia.telefonoReferencia,
      referencia.relacionLaboral,
    ].where((valor) => valor.trim().isNotEmpty).join(' · ');
    return Text(
      resumen,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.inter(
        fontSize: 11.5,
        color: theme.primaryText,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _serviciosOfrecidos(BuildContext context) {
    return FutureBuilder<List<ProfesionalServiciosRow>>(
      future: _serviciosFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _panel(
            context,
            titulo: 'Servicios ofrecidos',
            child: const SizedBox(
              height: 96.0,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snapshot.hasError) {
          return _panel(
            context,
            titulo: 'Servicios ofrecidos',
            child: _emptyState(
              context,
              'No se pudieron cargar los servicios.',
              icon: Icons.error_outline,
              compacto: true,
            ),
          );
        }
        return _panel(
          context,
          titulo: 'Servicios ofrecidos',
          child: custom_widgets.CrearProveedor(
            width: double.infinity,
            serviciosid: (snapshot.data ?? const <ProfesionalServiciosRow>[])
                .map((servicio) => servicio.servicioId)
                .toList(),
            readOnly: true,
          ),
        );
      },
    );
  }

  Widget _emptyState(
    BuildContext context,
    String text, {
    required IconData icon,
    bool compacto = false,
  }) {
    final theme = FlutterFlowTheme.of(context);
    if (compacto) {
      return SingleChildScrollView(
        primary: false,
        child: Text(
          text,
          style: GoogleFonts.inter(color: theme.secondaryText, fontSize: 12.0),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 48.0),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: theme.primary.withValues(alpha: 0.7), size: 30.0),
            const SizedBox(height: 8.0),
            Text(
              text,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: theme.secondaryText,
                fontSize: 15.0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _formatearFecha(dynamic value) {
    final fecha = DateTime.tryParse(value?.toString() ?? '');
    return fecha == null ? null : DateFormat('dd/MM/yyyy').format(fecha);
  }

  String? _formatearFechaHora(dynamic value) {
    final fecha = DateTime.tryParse(value?.toString() ?? '');
    if (fecha == null) return null;
    final bogota = fecha.toUtc().subtract(const Duration(hours: 5));
    return DateFormat('dd/MM/yyyy HH:mm').format(bogota);
  }

  int _edad(DateTime nacimiento) {
    final hoy = DateTime.now();
    var edad = hoy.year - nacimiento.year;
    if (hoy.month < nacimiento.month ||
        (hoy.month == nacimiento.month && hoy.day < nacimiento.day)) {
      edad--;
    }
    return edad;
  }

  String _valor(String? value) =>
      value == null || value.trim().isEmpty ? 'No registrado' : value.trim();

  String _telefono(UsuariosRow usuario) {
    final codigo = usuario.codigoPais?.trim() ?? '';
    final numero = usuario.telefono?.trim() ?? '';
    return [codigo, numero].where((parte) => parte.isNotEmpty).join(' ');
  }
}

class _DatoProveedor {
  const _DatoProveedor(this.titulo, this.valor);

  final String titulo;
  final String? valor;
}

class _DocumentoInfo {
  const _DocumentoInfo(this.titulo, this.url, this.prefijo);

  final String titulo;
  final String? url;
  final String prefijo;
}

class _DocumentoProveedorCompacto extends StatefulWidget {
  const _DocumentoProveedorCompacto({
    required this.documento,
    required this.proveedorId,
  });

  final _DocumentoInfo documento;
  final String? proveedorId;

  @override
  State<_DocumentoProveedorCompacto> createState() =>
      _DocumentoProveedorCompactoState();
}

class _DocumentoProveedorCompactoState
    extends State<_DocumentoProveedorCompacto> {
  bool _descargando = false;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final url = widget.documento.url;
    final tieneArchivo = url != null && url.trim().isNotEmpty;
    final nombreArchivo = nombreArchivoDocumento(url);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(Icons.insert_drive_file_outlined,
              size: 20.0, color: theme.customColor1),
          const SizedBox(width: 8.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.documento.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: theme.primaryText,
                    fontSize: 12.0,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  tieneArchivo ? nombreArchivo : 'Sin archivo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: theme.secondaryText,
                    fontSize: 11.0,
                  ),
                ),
              ],
            ),
          ),
          if (tieneArchivo) ...[
            const SizedBox(width: 4.0),
            _accionDocumento(
              context,
              tooltip: 'Ver documento',
              icon: Icons.visibility_outlined,
              onPressed: _abrir,
            ),
            _accionDocumento(
              context,
              tooltip: _descargando ? 'Descargando' : 'Descargar documento',
              icon: _descargando
                  ? Icons.hourglass_top_rounded
                  : Icons.download_outlined,
              onPressed: _descargando ? null : _descargar,
            ),
          ],
        ],
      ),
    );
  }

  Widget _accionDocumento(
    BuildContext context, {
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4.0),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 34.0, height: 34.0),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xFFDFF3E5),
          foregroundColor: theme.primary,
          padding: EdgeInsets.zero,
        ),
        icon: Icon(icon, size: 18.0),
      ),
    );
  }

  Future<void> _abrir() async {
    try {
      final url = await resolverUrlDocumento(widget.documento.url);
      if (url == null) throw Exception('Documento no disponible');
      await abrirDocumento(url);
    } catch (_) {
      _notificar('No se pudo abrir el documento.');
    }
  }

  Future<void> _descargar() async {
    setState(() => _descargando = true);
    try {
      final url = await resolverUrlDocumento(widget.documento.url);
      if (url == null) throw Exception('Documento no disponible');
      final archivo = nombreArchivoDocumento(widget.documento.url);
      final extension = archivo.contains('.') ? archivo.split('.').last : 'bin';
      final nombre =
          '${widget.documento.prefijo}_${widget.proveedorId ?? 'documento'}.$extension';
      await descargarDocumento(url, nombre);
    } catch (_) {
      _notificar('No se pudo descargar el documento.');
    } finally {
      if (mounted) setState(() => _descargando = false);
    }
  }

  void _notificar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje)),
    );
  }
}
