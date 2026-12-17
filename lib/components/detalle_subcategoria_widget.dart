import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '/backend/supabase/supabase.dart';
import '/components/hulp_modal_actions.dart';

class DetalleSubcategoriaWidget extends StatelessWidget {
  const DetalleSubcategoriaWidget({
    super.key,
    required this.subcategoria,
    required this.categoria,
  });

  final VwResumenSubcategoriasRow subcategoria;
  final VwResumenCategoriasRow? categoria;

  static const _green = Color(0xFF0B6244);
  static const _ink = Color(0xFF171B1D);
  static const _border = Color(0xFFDDDCD8);
  static const _iconBackground = Color(0xFFE3F2E8);

  String get _name {
    final value = subcategoria.nombre?.trim();
    return value == null || value.isEmpty ? 'Sin nombre' : value;
  }

  String get _categoryName {
    final value = categoria?.nombre?.trim();
    return value == null || value.isEmpty ? 'Sin categoría' : value;
  }

  String get _description {
    final value = subcategoria.descripcion?.trim();
    return value == null || value.isEmpty ? 'Sin descripción' : value;
  }

  String get _status {
    switch (subcategoria.estado?.trim().toLowerCase()) {
      case 'activo':
        return 'Activo';
      case 'inactivo':
        return 'Inactivo';
      default:
        return 'Sin estado';
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.width < 700;

    return Center(
      child: Container(
        width: math.min(1080, screen.width - 32),
        constraints:
            BoxConstraints(maxHeight: math.min(700, screen.height - 32)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 20 : 34,
                compact ? 16 : 26,
                compact ? 12 : 24,
                compact ? 14 : 24,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Detalles de la subcategoría',
                          style: GoogleFonts.inter(
                            color: _ink,
                            fontSize: compact ? 20 : 26,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(Icons.home_rounded,
                                size: 17, color: _green),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _categoryName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  color: _green,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text('/', style: TextStyle(color: _ink)),
                            ),
                            Flexible(
                              child: Text(
                                _name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                    color: _ink, fontSize: 15),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 16),
                    _statusPill(),
                  ],
                  const SizedBox(width: 20),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: _ink),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: _border),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  compact ? 20 : 34,
                  compact ? 20 : 28,
                  compact ? 20 : 34,
                  30,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final image = _imageCard();
                    final details = _details(compact: compact);
                    if (constraints.maxWidth < 820) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (compact) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _statusPill(),
                            ),
                            const SizedBox(height: 18),
                          ],
                          Center(
                            child: SizedBox(
                              width: math.min(360, constraints.maxWidth),
                              child: image,
                            ),
                          ),
                          const SizedBox(height: 24),
                          details,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: math.min(380, constraints.maxWidth * 0.38),
                          child: image,
                        ),
                        const SizedBox(width: 28),
                        Expanded(child: details),
                      ],
                    );
                  },
                ),
              ),
            ),
            const Divider(height: 1, color: _border),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 20 : 34,
                16,
                compact ? 20 : 28,
                16,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: hulpModalCloseButton(
                  text: 'Cerrar',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusPill() {
    final active = _status == 'Activo';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFDDF5D6) : const Color(0xFFEDECE9),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.check_rounded : Icons.remove_circle_outline,
            size: 18,
            color: active ? const Color(0xFF268A23) : const Color(0xFF666666),
          ),
          const SizedBox(width: 7),
          Text(
            _status,
            style: GoogleFonts.inter(
              color: active ? const Color(0xFF268A23) : const Color(0xFF666666),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageCard() {
    final url = subcategoria.imagenUrl?.trim();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: 1,
          child: url == null || url.isEmpty
              ? _imagePlaceholder()
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      _imagePlaceholder(),
                ),
        ),
      ),
    );
  }

  Widget _imagePlaceholder() => const ColoredBox(
        color: Color(0xFFF1F5EF),
        child: Center(
          child: Icon(Icons.image_outlined, color: _green, size: 52),
        ),
      );

  Widget _details({required bool compact}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _name,
            style: GoogleFonts.inter(
              color: _ink,
              fontSize: compact ? 26 : 32,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: _cardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _iconTile(Icons.description_outlined),
                    const SizedBox(width: 16),
                    Text(
                      'Descripción',
                      style: GoogleFonts.inter(
                        color: _ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  _description,
                  style: GoogleFonts.inter(
                      color: const Color(0xFF444444), fontSize: 17),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
            decoration: _cardDecoration(),
            child: Row(
              children: [
                Expanded(
                  child: _metadata(
                      Icons.category_outlined, 'Categoría', _categoryName),
                ),
                const SizedBox(
                  height: 58,
                  child: VerticalDivider(width: 24, color: _border),
                ),
                Expanded(
                  child:
                      _metadata(Icons.check_circle_outline, 'Estado', _status),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _metadata(IconData icon, String label, String value) => Row(
        children: [
          _iconTile(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: GoogleFonts.inter(color: _ink, fontSize: 15)),
                const SizedBox(height: 5),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: _ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _iconTile(IconData icon) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: _iconBackground,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: _green, size: 27),
      );

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      );
}
