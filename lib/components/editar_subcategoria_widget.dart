import 'package:flutter/material.dart';

import '/backend/supabase/supabase.dart';
import '/components/detalle_subcategoria_widget.dart';
import '/components/formulario_subcategoria_layout.dart';
import '/components/subcategoria_imagen_upload.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'editar_subcategoria_model.dart';

export 'editar_subcategoria_model.dart';

class EditarSubcategoriaWidget extends StatefulWidget {
  const EditarSubcategoriaWidget({
    super.key,
    required this.subcategoriaid,
    this.ver = false,
    required this.categoriaId,
    this.onGuardado,
  });

  final VwResumenSubcategoriasRow? subcategoriaid;
  final bool ver;
  final VwResumenCategoriasRow? categoriaId;
  final VoidCallback? onGuardado;

  @override
  State<EditarSubcategoriaWidget> createState() =>
      _EditarSubcategoriaWidgetState();
}

class _EditarSubcategoriaWidgetState extends State<EditarSubcategoriaWidget> {
  late EditarSubcategoriaModel _model;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => EditarSubcategoriaModel());
    _model.textController1 ??=
        TextEditingController(text: widget.subcategoriaid?.nombre);
    _model.textFieldFocusNode ??= FocusNode();
    _model.descripcionTextController ??=
        TextEditingController(text: widget.subcategoriaid?.descripcion);
    _model.descripcionFocusNode ??= FocusNode();
    final estado = widget.subcategoriaid?.estado?.toLowerCase();
    _model.dropDownValue = estado == 'inactivo' ? 'inactivo' : 'activo';
  }

  @override
  void dispose() {
    _model.maybeDispose();
    super.dispose();
  }

  Future<void> _seleccionarImagen() async {
    setState(() => _model.isDataUploading_subirfotoedit = true);
    try {
      final imagen = await subirImagenSubcategoria(context);
      if (!mounted || imagen == null) return;
      setState(() {
        _model.uploadedLocalFile_subirfotoedit = imagen.file;
        _model.uploadedFileUrl_subirfotoedit = imagen.url;
      });
    } catch (_) {
      if (mounted) _mostrarError('No se pudo subir la imagen.');
    } finally {
      if (mounted) {
        setState(() => _model.isDataUploading_subirfotoedit = false);
      }
    }
  }

  Future<void> _guardar() async {
    if (_guardando || !(_model.formKey.currentState?.validate() ?? false)) {
      return;
    }
    final id = widget.subcategoriaid?.id;
    if (id == null) {
      _mostrarError('No se encontró la subcategoría.');
      return;
    }
    setState(() => _guardando = true);
    try {
      await SubcategoriasTable().update(
        data: {
          'nombre': _model.textController1!.text.trim(),
          'estado': _model.dropDownValue,
          'descripcion': _model.descripcionTextController!.text.trim(),
          if (_model.uploadedFileUrl_subirfotoedit.isNotEmpty)
            'imagen_url': _model.uploadedFileUrl_subirfotoedit,
        },
        matchingRows: (rows) => rows.eq('id', id),
      );
      if (!mounted) return;
      widget.onGuardado?.call();
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) _mostrarError('No se pudo guardar la subcategoría.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ver && widget.subcategoriaid != null) {
      return DetalleSubcategoriaWidget(
        subcategoria: widget.subcategoriaid!,
        categoria: widget.categoriaId,
      );
    }
    return FormularioSubcategoriaLayout(
      titulo: 'Editar subcategoría',
      categoria: widget.categoriaId?.nombre ?? 'Categoría',
      rutaActual: widget.subcategoriaid?.nombre ?? 'Subcategoría',
      formKey: _model.formKey,
      nombreController: _model.textController1!,
      descripcionController: _model.descripcionTextController!,
      nombreFocusNode: _model.textFieldFocusNode,
      descripcionFocusNode: _model.descripcionFocusNode,
      nombreValidator: (value) => value == null || value.trim().isEmpty
          ? 'El nombre de la subcategoría es obligatorio'
          : null,
      estado: _model.dropDownValue!,
      onEstadoChanged: (value) => setState(() => _model.dropDownValue = value),
      imagenUrl: _model.uploadedFileUrl_subirfotoedit.isNotEmpty
          ? _model.uploadedFileUrl_subirfotoedit
          : widget.subcategoriaid?.imagenUrl,
      onSeleccionarImagen: _seleccionarImagen,
      subiendoImagen: _model.isDataUploading_subirfotoedit,
      guardando: _guardando,
      onGuardar: _guardar,
      textoGuardar: 'Guardar cambios',
    );
  }
}
