import 'package:flutter/material.dart';

import '/backend/supabase/supabase.dart';
import '/components/formulario_subcategoria_layout.dart';
import '/components/subcategoria_imagen_upload.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'crear_subcategoria_model.dart';

export 'crear_subcategoria_model.dart';

class CrearSubcategoriaWidget extends StatefulWidget {
  const CrearSubcategoriaWidget({
    super.key,
    required this.categoriaid,
    this.onGuardado,
  });

  final VwResumenCategoriasRow? categoriaid;
  final VoidCallback? onGuardado;

  @override
  State<CrearSubcategoriaWidget> createState() =>
      _CrearSubcategoriaWidgetState();
}

class _CrearSubcategoriaWidgetState extends State<CrearSubcategoriaWidget> {
  late CrearSubcategoriaModel _model;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => CrearSubcategoriaModel());
    _model.textController1 ??= TextEditingController();
    _model.textFieldFocusNode ??= FocusNode();
    _model.descripcionTextController ??= TextEditingController();
    _model.descripcionFocusNode ??= FocusNode();
    _model.dropDownValue ??= 'activo';
  }

  @override
  void dispose() {
    _model.maybeDispose();
    super.dispose();
  }

  Future<void> _seleccionarImagen() async {
    setState(() => _model.isDataUploading_subirfoto = true);
    try {
      final imagen = await subirImagenSubcategoria(context);
      if (!mounted || imagen == null) return;
      setState(() {
        _model.uploadedLocalFile_subirfoto = imagen.file;
        _model.uploadedFileUrl_subirfoto = imagen.url;
      });
    } catch (_) {
      if (mounted) _mostrarError('No se pudo subir la imagen.');
    } finally {
      if (mounted) {
        setState(() => _model.isDataUploading_subirfoto = false);
      }
    }
  }

  Future<void> _guardar() async {
    if (_guardando || !(_model.formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _guardando = true);
    try {
      await SubcategoriasTable().insert({
        'nombre': _model.textController1!.text.trim(),
        'estado': _model.dropDownValue,
        'imagen_url': _model.uploadedFileUrl_subirfoto,
        'categoria_id': widget.categoriaid?.id,
        'descripcion': _model.descripcionTextController!.text.trim(),
      });
      if (!mounted) return;
      widget.onGuardado?.call();
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) _mostrarError('No se pudo crear la subcategoría.');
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
  Widget build(BuildContext context) => FormularioSubcategoriaLayout(
        titulo: 'Crear subcategoría',
        categoria: widget.categoriaid?.nombre ?? 'Categoría',
        rutaActual: 'Nueva subcategoría',
        formKey: _model.formKey,
        nombreController: _model.textController1!,
        descripcionController: _model.descripcionTextController!,
        nombreFocusNode: _model.textFieldFocusNode,
        descripcionFocusNode: _model.descripcionFocusNode,
        nombreValidator: (value) => value == null || value.trim().isEmpty
            ? 'El nombre de la subcategoría es obligatorio'
            : null,
        estado: _model.dropDownValue!,
        onEstadoChanged: (value) =>
            setState(() => _model.dropDownValue = value),
        imagenUrl: _model.uploadedFileUrl_subirfoto,
        onSeleccionarImagen: _seleccionarImagen,
        subiendoImagen: _model.isDataUploading_subirfoto,
        guardando: _guardando,
        onGuardar: _guardar,
        textoGuardar: 'Crear subcategoría',
      );
}
