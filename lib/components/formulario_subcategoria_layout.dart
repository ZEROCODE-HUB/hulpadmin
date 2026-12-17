import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '/components/hulp_modal_actions.dart';

class FormularioSubcategoriaLayout extends StatelessWidget {
  const FormularioSubcategoriaLayout({
    super.key,
    required this.titulo,
    required this.categoria,
    required this.rutaActual,
    required this.formKey,
    required this.nombreController,
    required this.descripcionController,
    required this.nombreValidator,
    required this.estado,
    required this.onEstadoChanged,
    required this.imagenUrl,
    required this.onSeleccionarImagen,
    required this.subiendoImagen,
    required this.guardando,
    required this.onGuardar,
    required this.textoGuardar,
    this.nombreFocusNode,
    this.descripcionFocusNode,
  });

  final String titulo;
  final String categoria;
  final String rutaActual;
  final GlobalKey<FormState> formKey;
  final TextEditingController nombreController;
  final TextEditingController descripcionController;
  final String? Function(String?) nombreValidator;
  final String estado;
  final ValueChanged<String> onEstadoChanged;
  final String? imagenUrl;
  final Future<void> Function() onSeleccionarImagen;
  final bool subiendoImagen;
  final bool guardando;
  final Future<void> Function() onGuardar;
  final String textoGuardar;
  final FocusNode? nombreFocusNode;
  final FocusNode? descripcionFocusNode;

  static const _green = Color(0xFF0B6244);
  static const _ink = Color(0xFF171B1D);
  static const _border = Color(0xFFDDDCD8);
  static const _muted = Color(0xFF687078);

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.width < 700;
    return Center(
      child: Container(
        width: math.min(980, screen.width - 32),
        constraints:
            BoxConstraints(maxHeight: math.min(700, screen.height - 32)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
        ),
        clipBehavior: Clip.antiAlias,
        child: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.disabled,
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
                            titulo,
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
                                  categoria,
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
                                  rutaActual,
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
                    const SizedBox(width: 16),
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
                    28,
                  ),
                  child: LayoutBuilder(builder: (context, constraints) {
                    final image = _imageSection();
                    final fields = _fields(context);
                    if (constraints.maxWidth < 760) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: SizedBox(
                              width: math.min(360, constraints.maxWidth),
                              child: image,
                            ),
                          ),
                          const SizedBox(height: 24),
                          fields,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: math.min(390, constraints.maxWidth * 0.43),
                          child: image,
                        ),
                        const SizedBox(width: 34),
                        Expanded(child: fields),
                      ],
                    );
                  }),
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
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    hulpModalCloseButton(
                      text: 'Cancelar',
                      onPressed:
                          guardando ? null : () => Navigator.of(context).pop(),
                    ),
                    FilledButton(
                      onPressed: guardando || subiendoImagen ? null : onGuardar,
                      style: FilledButton.styleFrom(
                        backgroundColor: _green,
                        minimumSize: const Size(190, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: guardando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              textoGuardar,
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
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
  }

  Widget _imageSection() {
    final hasImage = imagenUrl?.trim().isNotEmpty ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: AspectRatio(
            aspectRatio: 1,
            child: hasImage
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          imagenUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _emptyImage(),
                        ),
                      ),
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: _imageButton('Cambiar imagen'),
                      ),
                    ],
                  )
                : _emptyImage(),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Imagen principal · 400 × 400 px',
          style: GoogleFonts.inter(color: _muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _emptyImage() => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFFBFAF9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: const Color(0xFFE3F2E8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.image_outlined, color: _green, size: 36),
            ),
            const SizedBox(height: 16),
            Text(
              'Imagen principal',
              style: GoogleFonts.inter(
                color: _ink,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            _imageButton('Seleccionar imagen'),
          ],
        ),
      );

  Widget _imageButton(String label) => OutlinedButton(
        onPressed: subiendoImagen ? null : onSeleccionarImagen,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          side: const BorderSide(color: Color(0xFFB8B2A8)),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: subiendoImagen
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(label,
                style: GoogleFonts.inter(fontWeight: FontWeight.w500)),
      );

  Widget _fields(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label('Nombre de la subcategoría'),
          const SizedBox(height: 10),
          TextFormField(
            controller: nombreController,
            focusNode: nombreFocusNode,
            validator: nombreValidator,
            style: GoogleFonts.inter(color: _ink, fontSize: 16),
            decoration: _decoration('Ej. Tuberías', Icons.list_alt_outlined),
          ),
          const SizedBox(height: 22),
          _label('Descripción'),
          const SizedBox(height: 10),
          TextFormField(
            controller: descripcionController,
            focusNode: descripcionFocusNode,
            minLines: 3,
            maxLines: 4,
            maxLength: 100,
            style: GoogleFonts.inter(color: _ink, fontSize: 16),
            decoration: _decoration('Describe la subcategoría', null),
          ),
          const SizedBox(height: 12),
          _label('Estado'),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: estado,
            decoration: _decoration(null, null),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _muted),
            style: GoogleFonts.inter(color: _ink, fontSize: 16),
            items: const [
              DropdownMenuItem(value: 'activo', child: Text('Activo')),
              DropdownMenuItem(value: 'inactivo', child: Text('Inactivo')),
            ],
            onChanged: (value) {
              if (value != null) onEstadoChanged(value);
            },
          ),
        ],
      );

  Widget _label(String text) => Text(
        text,
        style: GoogleFonts.inter(
          color: _ink,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      );

  InputDecoration _decoration(String? hint, IconData? icon) => InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.inter(color: _muted, fontSize: 16),
        prefixIcon: icon == null ? null : Icon(icon, size: 20),
        prefixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.focused) ? _green : _muted,
        ),
        filled: true,
        fillColor: const Color(0xFFFBFAF9),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _green, width: 1.5),
        ),
      );
}
