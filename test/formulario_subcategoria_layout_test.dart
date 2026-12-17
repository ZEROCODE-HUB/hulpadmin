import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hulp_admin/components/formulario_subcategoria_layout.dart';
import 'package:hulp_admin/components/editar_subcategoria_widget.dart';
import 'package:hulp_admin/backend/supabase/supabase.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> mostrarFormulario(
    WidgetTester tester, {
    required Size size,
    required TextEditingController nombre,
    required TextEditingController descripcion,
    required VoidCallback onGuardar,
  }) async {
    final formKey = GlobalKey<FormState>();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FormularioSubcategoriaLayout(
            titulo: 'Crear subcategoría',
            categoria: 'Plomería',
            rutaActual: 'Nueva subcategoría',
            formKey: formKey,
            nombreController: nombre,
            descripcionController: descripcion,
            nombreValidator: (value) => value == null || value.trim().isEmpty
                ? 'Nombre obligatorio'
                : null,
            estado: 'activo',
            onEstadoChanged: (_) {},
            imagenUrl: null,
            onSeleccionarImagen: () async {},
            subiendoImagen: false,
            guardando: false,
            onGuardar: () async {
              if (formKey.currentState?.validate() ?? false) onGuardar();
            },
            textoGuardar: 'Crear subcategoría',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('presenta campos y valida nombre en escritorio', (tester) async {
    final nombre = TextEditingController();
    final descripcion = TextEditingController();
    addTearDown(nombre.dispose);
    addTearDown(descripcion.dispose);
    var guardados = 0;
    await mostrarFormulario(
      tester,
      size: const Size(1200, 900),
      nombre: nombre,
      descripcion: descripcion,
      onGuardar: () => guardados++,
    );

    expect(find.text('Nombre de la subcategoría'), findsOneWidget);
    expect(find.text('Descripción'), findsOneWidget);
    expect(find.text('Imagen principal'), findsOneWidget);
    expect(find.text('Estado'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Crear subcategoría'));
    await tester.pump();
    expect(find.text('Nombre obligatorio'), findsOneWidget);
    expect(guardados, 0);

    await tester.enterText(find.byType(TextFormField).first, 'Tuberías');
    await tester.tap(find.widgetWithText(FilledButton, 'Crear subcategoría'));
    await tester.pump();
    expect(guardados, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('permite recorrer el formulario en ancho móvil', (tester) async {
    final nombre = TextEditingController(text: 'Tuberías');
    final descripcion = TextEditingController(text: 'Descripción 1');
    addTearDown(nombre.dispose);
    addTearDown(descripcion.dispose);
    await mostrarFormulario(
      tester,
      size: const Size(390, 844),
      nombre: nombre,
      descripcion: descripcion,
      onGuardar: () {},
    );

    await tester.ensureVisible(find.text('Estado'));
    await tester.pumpAndSettle();
    expect(find.text('Seleccionar imagen'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Crear subcategoría'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editar precarga los datos y el estado existentes',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final categoria = VwResumenCategoriasRow({
      'id': 'categoria-1',
      'nombre': 'Plomería',
    });
    final subcategoria = VwResumenSubcategoriasRow({
      'id': 'subcategoria-1',
      'nombre': 'Tuberías',
      'descripcion': 'Descripción 1',
      'estado': 'inactivo',
    });

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: EditarSubcategoriaWidget(
          subcategoriaid: subcategoria,
          categoriaId: categoria,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final campos = tester.widgetList<TextFormField>(find.byType(TextFormField));
    expect(campos.first.controller?.text, 'Tuberías');
    expect(campos.elementAt(1).controller?.text, 'Descripción 1');
    expect(find.text('Inactivo'), findsOneWidget);
    expect(
        find.widgetWithText(FilledButton, 'Guardar cambios'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
