import '/backend/supabase/supabase.dart';
import '/components/modal_con_encabezado_fijo.dart' show EncabezadoModal;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

export 'ver_servicio_model.dart';

const _verdeHulp = Color(0xFF075E43);
const _verdeTexto = Color(0xFF155E35);
const _verdeClaro = Color(0xFFEAF2E5);
const _borde = Color(0xFFE2E5E1);
const _fondoTarjeta = Color(0xFFFAF9F7);

class VerServicioWidget extends StatefulWidget {
  const VerServicioWidget({
    super.key,
    this.subcategoriaid,
    required this.servicioId,
  });

  final String? subcategoriaid;
  final String? servicioId;

  @override
  State<VerServicioWidget> createState() => _VerServicioWidgetState();
}

class _VerServicioWidgetState extends State<VerServicioWidget> {
  late final Future<List<ServiciosRow>> _servicioFuture;

  @override
  void initState() {
    super.initState();
    _servicioFuture = widget.servicioId == null
        ? Future<List<ServiciosRow>>.value(<ServiciosRow>[])
        : ServiciosTable().querySingleRow(
            queryFn: (query) => query.eqOrNull('id', widget.servicioId),
          );
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final modalWidth = viewport.width < 984 ? viewport.width - 24 : 960.0;

    return Align(
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        child: Container(
          width: modalWidth,
          height: viewport.height * .9,
          constraints: BoxConstraints(
            maxWidth: 960,
            maxHeight: viewport.height * .9,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x26000000),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(viewport.width < 600 ? 16 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EncabezadoModal(
                  alinearTituloIzquierda: true,
                  titulo: Text(
                    'Detalle del servicio',
                    style: GoogleFonts.inter(
                      color: _verdeHulp,
                      fontSize: viewport.width < 600 ? 22 : 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: FutureBuilder<List<ServiciosRow>>(
                      future: _servicioFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const SizedBox(
                            height: 280,
                            child: Center(
                              child: CircularProgressIndicator(color: _verdeHulp),
                            ),
                          );
                        }

                        if (snapshot.hasError) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: Text(
                                'No se pudo cargar la información del servicio.',
                              ),
                            ),
                          );
                        }

                        final rows = snapshot.data ?? const <ServiciosRow>[];
                        if (rows.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: Text(
                                'No se encontró la información del servicio.',
                              ),
                            ),
                          );
                        }

                        return _contenido(rows.first);
                      },
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(top: 16),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: _borde, width: .7),
                    ),
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _verdeHulp,
                        side: const BorderSide(color: _verdeHulp, width: 1.4),
                        minimumSize: const Size(130, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cerrar'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _contenido(ServiciosRow servicio) {
    final fotos = servicio.fotos.take(3).toList();
    final items = servicio.items;

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _resumen(servicio),
          const SizedBox(height: 20),
          _seccionTitulo(Icons.image_outlined, 'Imágenes del servicio'),
          const SizedBox(height: 10),
          _galeria(fotos),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final descripcion = _tarjetaDetalle(
                icono: Icons.description_outlined,
                titulo: 'Descripción',
                contenido: servicio.descripcion,
              );
              final informacion = _tarjetaDetalle(
                icono: Icons.info_outline,
                titulo: 'Información relevante',
                contenido: _textoOpcional(
                  servicio.informacionRelevante,
                  'Sin información relevante',
                ),
                fondoContenido: _verdeClaro,
              );

              if (constraints.maxWidth < 680) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    descripcion,
                    const SizedBox(height: 14),
                    informacion,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: descripcion),
                  const SizedBox(width: 14),
                  Expanded(child: informacion),
                ],
              );
            },
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 14),
            _tarjetaItems(items),
          ],
        ],
      ),
    );
  }

  Widget _resumen(ServiciosRow servicio) {
    final activo = servicio.estado.toLowerCase() == 'activo';
    final estadoFondo = activo ? const Color(0xFFDDF2D5) : const Color(0xFFFFE9C8);
    final estadoTexto = activo ? const Color(0xFF17652E) : const Color(0xFFAE7900);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _verdeClaro,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE5D8)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 650) {
            final cellWidth = constraints.maxWidth < 420
                ? constraints.maxWidth
                : (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 14,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: constraints.maxWidth,
                  child: Text(
                    servicio.nombre,
                    style: _textoEstilo(fontSize: 21, weight: FontWeight.w700),
                  ),
                ),
                SizedBox(
                  width: cellWidth,
                  child: _datoResumen(
                    'Precio base',
                    Text(_formatearPrecio(servicio.precio)),
                    valorGrande: true,
                  ),
                ),
                SizedBox(
                  width: cellWidth,
                  child: _datoResumen(
                    'Estado',
                    _insignia(
                      _capitalizar(servicio.estado),
                      estadoFondo,
                      estadoTexto,
                      Icons.circle,
                    ),
                  ),
                ),
                SizedBox(
                  width: cellWidth,
                  child: _datoResumen(
                    'Servicio destacado',
                    _insignia(
                      servicio.destacado ? 'Sí' : 'No',
                      servicio.destacado ? const Color(0xFFDDF2D5) : const Color(0xFFE9ECEA),
                      servicio.destacado ? const Color(0xFF17652E) : const Color(0xFF626C67),
                      Icons.star,
                    ),
                  ),
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  servicio.nombre,
                  style: _textoEstilo(fontSize: 22, weight: FontWeight.w700),
                ),
              ),
              _separadorResumen(),
              Expanded(
                flex: 1,
                child: _datoResumen(
                  'Precio base',
                  Text(_formatearPrecio(servicio.precio)),
                  valorGrande: true,
                ),
              ),
              _separadorResumen(),
              Expanded(
                flex: 1,
                child: _datoResumen(
                  'Estado',
                  _insignia(
                    _capitalizar(servicio.estado),
                    estadoFondo,
                    estadoTexto,
                    Icons.circle,
                  ),
                ),
              ),
              _separadorResumen(),
              Expanded(
                flex: 1,
                child: _datoResumen(
                  'Servicio destacado',
                  _insignia(
                    servicio.destacado ? 'Sí' : 'No',
                    servicio.destacado ? const Color(0xFFDDF2D5) : const Color(0xFFE9ECEA),
                    servicio.destacado ? const Color(0xFF17652E) : const Color(0xFF626C67),
                    Icons.star,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _datoResumen(String label, Widget valor, {bool valorGrande = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _textoEstilo(fontSize: 13, weight: FontWeight.w600)),
        const SizedBox(height: 5),
        if (valorGrande)
          DefaultTextStyle.merge(
            style: _textoEstilo(
              color: _verdeHulp,
              fontSize: 27,
              weight: FontWeight.w700,
            ),
            child: valor,
          )
        else
          valor,
      ],
    );
  }

  Widget _insignia(String texto, Color fondo, Color color, IconData icono) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 15, color: color),
          const SizedBox(width: 7),
          Text(texto, style: _textoEstilo(color: color, fontSize: 15, weight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _separadorResumen() => Container(
        width: 1,
        height: 52,
        margin: const EdgeInsets.symmetric(horizontal: 14),
        color: const Color(0xFFB9C1B7),
      );

  Widget _galeria(List<String> fotos) {
    if (fotos.isEmpty) {
      return _marcoImagen(null);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 740
            ? 3
            : constraints.maxWidth >= 470
                ? 2
                : 1;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final foto in fotos)
              SizedBox(width: width, child: _marcoImagen(foto)),
          ],
        );
      },
    );
  }

  Widget _marcoImagen(String? url) {
    return Container(
      height: 190,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFCCD2D5)),
        borderRadius: BorderRadius.circular(13),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: SizedBox.expand(
          child: url == null || url.isEmpty
              ? Container(
                  color: const Color(0xFFF1F3F0),
                  child: const Center(
                    child: Icon(Icons.image_outlined,
                        size: 42, color: Color(0xFF8A938E)),
                  ),
                )
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: const Color(0xFFF1F3F0),
                    child: const Center(
                      child: Icon(Icons.broken_image_outlined,
                          size: 42, color: Color(0xFF8A938E)),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _seccionTitulo(IconData icono, String titulo) => Row(
        children: [
          Icon(icono, color: _verdeHulp, size: 24),
          const SizedBox(width: 9),
          Text(
            titulo,
            style: _textoEstilo(color: _verdeHulp, fontSize: 21, weight: FontWeight.w700),
          ),
        ],
      );

  Widget _tarjetaDetalle({
    required IconData icono,
    required String titulo,
    required String contenido,
    Color? fondoContenido,
  }) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 126),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _fondoTarjeta,
        border: Border.all(color: _borde),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, color: _verdeHulp, size: 22),
              const SizedBox(width: 9),
              Text(titulo, style: _textoEstilo(fontSize: 19, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          if (fondoContenido == null)
            Text(contenido, style: _textoEstilo(fontSize: 16, height: 1.4))
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              decoration: BoxDecoration(
                color: fondoContenido,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: _verdeHulp, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(contenido, style: _textoEstilo(fontSize: 15, height: 1.35))),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _tarjetaItems(List<String> items) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _fondoTarjeta,
        border: Border.all(color: _borde),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_box_outlined, color: _verdeHulp, size: 22),
              const SizedBox(width: 9),
              Text('Items incluidos', style: _textoEstilo(fontSize: 19, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [for (final item in items) _itemIncluido(item)],
          ),
        ],
      ),
    );
  }

  Widget _itemIncluido(String item) => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 210, maxWidth: 280),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 27,
              height: 27,
              decoration: const BoxDecoration(
                color: Color(0xFFE1F4B2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, color: _verdeTexto, size: 19),
            ),
            const SizedBox(width: 9),
            Flexible(child: Text(item, style: _textoEstilo(fontSize: 16, height: 1.35))),
          ],
        ),
      );

  TextStyle _textoEstilo({
    Color color = const Color(0xFF171A18),
    double fontSize = 15,
    double height = 1.25,
    FontWeight weight = FontWeight.w400,
  }) =>
      GoogleFonts.inter(
        color: color,
        fontSize: fontSize,
        height: height,
        fontWeight: weight,
      );

  String _formatearPrecio(double precio) {
    final partes = precio.toStringAsFixed(2).split('.');
    final decimales = partes[1].replaceFirst(RegExp(r'0+$'), '');
    final agrupado = partes[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final sufijoDecimal = decimales.isEmpty ? '' : ',$decimales';
    return '\$$agrupado$sufijoDecimal';
  }

  String _capitalizar(String valor) {
    if (valor.isEmpty) return 'Sin estado';
    return '${valor[0].toUpperCase()}${valor.substring(1)}';
  }

  String _textoOpcional(String? valor, String reemplazo) {
    final limpio = valor?.trim();
    return limpio == null || limpio.isEmpty ? reemplazo : limpio;
  }
}
