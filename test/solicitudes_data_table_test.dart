import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hulp_admin/backend/supabase/supabase.dart';
import 'package:hulp_admin/flutter_flow/flutter_flow_data_table.dart';
import 'package:hulp_admin/web/solicitudes/solicitudes_data_table.dart';

void main() {
  late ValueNotifier<Map<String, EstadoConfirmacionWhatsApp>>
      confirmacionesWhatsApp;

  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => confirmacionesWhatsApp = ValueNotifier({}));
  tearDown(() => confirmacionesWhatsApp.dispose());

  testWidgets('permite leer los textos completos y conserva copiar dirección',
      (tester) async {
    tester.view.physicalSize = const Size(2400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const nombre = 'María del Carmen De la Hoz Pérez con todos sus apellidos';
    const direccion = 'Calle 48C sur #43A-50, apto 712, Ciudadela Real / '
        'semáforo de la clínica de la policía y portería del conjunto';
    final item = VwSolicitudesServiciosCompletaRow({
      'ticket': 1488,
      'cliente_nombre_completo': nombre,
      'ubicacion': direccion,
      'solicitud_ciudad': 'Medellín',
      'categoria_nombre': 'Plomería y mantenimiento especializado',
      'estado_solicitud': 'finalizado',
      'estado_pago': 'recibido',
      'proveedor_id_usuario': 1000000022,
    });
    String? copiado;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiado = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final controller =
        FlutterFlowDataTableController<VwSolicitudesServiciosCompletaRow>();
    addTearDown(controller.dispose);
    var ediciones = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SolicitudesDataTable(
          data: [item],
          controller: controller,
          onStatusTap: (anchorContext, item, index) {},
          onDelete: (_) {},
          onViewDetails: (_) {},
          onEdit: (_) => ediciones++,
          onMarkPaymentReceived: (_) {},
          onUndoPaymentReceivedQr: (_) {},
          updatingPaymentIds: const {},
          onEnviarPerfil: (_) {},
          enviandoPerfiles: const {},
          confirmacionesWhatsApp: confirmacionesWhatsApp,
          onConfirmarWhatsApp: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final textoDireccion = tester.widget<Text>(find.text(direccion));
    expect(textoDireccion.maxLines, isNull);
    expect(textoDireccion.overflow, TextOverflow.visible);
    final parrafo = tester.renderObject<RenderParagraph>(find.text(direccion));
    final medicion = TextPainter(
      text: parrafo.text,
      textDirection: parrafo.textDirection,
      textScaler: parrafo.textScaler,
    )..layout(maxWidth: parrafo.size.width);
    expect(parrafo.didExceedMaxLines, isFalse);
    expect(parrafo.size.height, greaterThanOrEqualTo(medicion.height));
    medicion.dispose();

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    for (final texto in [nombre, direccion]) {
      await mouse.moveTo(tester.getCenter(find.text(texto).first));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      // Uno en la fila y el otro completo en la capa del tooltip.
      expect(find.text(texto), findsNWidgets(2));
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(direccion));
    await tester.pumpAndSettle();
    expect(copiado, direccion);

    tester.view.physicalSize = const Size(800, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final horizontal = find.byWidgetPredicate((widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.right);
    expect(horizontal, findsWidgets);
    await tester.drag(horizontal.first, const Offset(-1800, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    expect(ediciones, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('resalta al proveedor pendiente y muestra completos sus detalles',
      (tester) async {
    tester.view.physicalSize = const Size(1880, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller =
        FlutterFlowDataTableController<VwSolicitudesServiciosCompletaRow>();
    addTearDown(controller.dispose);
    const pendiente = 'María Alejandra de los Ángeles Hernández Villamizar';
    const revision = 'Servicio pendiente de aceptación. Contactar al proveedor '
        'para confirmar la asignación antes del servicio.';
    const confirmado = 'Camilo Ruiz';
    const publicado = 'Lucía Torres';
    final clics = <String?>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SolicitudesDataTable(
          data: [
            VwSolicitudesServiciosCompletaRow({
              'ticket': 1159,
              'solicitud_id': 'solicitud-pendiente',
              'profesional_id': 'profesional-pendiente',
              'estado_solicitud': 'entrantes',
              'tipo_asignacion': 'directa',
              'proveedor_nombre_completo': pendiente,
              'revision_asignacion': revision,
              'ubicacion': 'Calle 2',
            }),
            VwSolicitudesServiciosCompletaRow({
              'ticket': 1158,
              'solicitud_id': 'solicitud-aceptada',
              'profesional_id': 'profesional-aceptado',
              'estado_solicitud': 'aceptadas',
              'tipo_asignacion': 'abierta',
              'proveedor_nombre_completo': confirmado,
            }),
            VwSolicitudesServiciosCompletaRow({
              'ticket': 1157,
              'solicitud_id': 'solicitud-publicada',
              'profesional_id': 'profesional-publicado',
              'estado_solicitud': 'aceptadas',
              'tipo_asignacion': 'abierta',
              'proveedor_nombre_completo': publicado,
              'perfil_enviado_en': '2026-11-23T21:00:00Z',
            }),
          ],
          controller: controller,
          onStatusTap: (_, __, ___) {},
          onDelete: (_) {},
          onViewDetails: (_) {},
          onEdit: (_) {},
          onMarkPaymentReceived: (_) {},
          onUndoPaymentReceivedQr: (_) {},
          updatingPaymentIds: const {},
          onEnviarPerfil: (fila) => clics.add(fila.solicitudId),
          enviandoPerfiles: const {},
          confirmacionesWhatsApp: confirmacionesWhatsApp,
          onConfirmarWhatsApp: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(find.text(pendiente)).style!.color,
        const Color(0xFF747474));
    expect(tester.widget<Text>(find.text(confirmado)).style!.color,
        isNot(const Color(0xFF747474)));
    expect(find.text('Asignación directa'), findsOneWidget);
    for (final texto in [pendiente, revision]) {
      final parrafo = tester.renderObject<RenderParagraph>(find.text(texto));
      expect(parrafo.maxLines, isNull);
      expect(parrafo.didExceedMaxLines, isFalse);
    }
    expect(tester.getBottomLeft(find.text(revision)).dy,
        lessThan(tester.getTopLeft(find.text(confirmado)).dy));
    expect(tester.widget<Text>(find.text('$publicado ✓')).style!.color,
        Colors.green.shade800);
    await tester.tap(find.text(pendiente));
    await tester.tap(find.text('$publicado ✓'));
    await tester.tap(find.text(confirmado));
    expect(clics, ['solicitud-aceptada']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra el teléfono según la confirmación y actualiza su ícono',
      (tester) async {
    tester.view.physicalSize = const Size(1880, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller =
        FlutterFlowDataTableController<VwSolicitudesServiciosCompletaRow>();
    addTearDown(controller.dispose);
    final clics = <String>[];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SolicitudesDataTable(
          data: [
            VwSolicitudesServiciosCompletaRow({
              'solicitud_id': 'pendiente',
              'cliente_nombre_completo': 'Diana Martínez',
              'whatsapp_confirmado': false,
            }),
            VwSolicitudesServiciosCompletaRow({
              'solicitud_id': 'confirmada',
              'cliente_nombre_completo': 'Carolina Rodríguez',
              'whatsapp_confirmado': true,
            }),
            VwSolicitudesServiciosCompletaRow({
              'solicitud_id': 'sin-confirmacion',
              'cliente_nombre_completo': 'Mauricio Castaño',
            }),
          ],
          controller: controller,
          onStatusTap: (_, __, ___) {},
          onDelete: (_) {},
          onViewDetails: (_) {},
          onEdit: (_) {},
          onMarkPaymentReceived: (_) {},
          onUndoPaymentReceivedQr: (_) {},
          updatingPaymentIds: const {},
          onEnviarPerfil: (_) {},
          enviandoPerfiles: const {},
          confirmacionesWhatsApp: confirmacionesWhatsApp,
          onConfirmarWhatsApp: clics.add,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    Finder aviso(String mensaje) => find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.tooltip == mensaje);
    final pendiente = aviso('Confirmar por WhatsApp');
    final confirmada = aviso('Confirmada por WhatsApp');
    expect(pendiente, findsOneWidget);
    expect(confirmada, findsOneWidget);
    expect(find.text('Mauricio Castaño'), findsOneWidget);
    BoxDecoration telefono(Finder celda) => tester
        .widget<Container>(find.descendant(
          of: celda,
          matching: find.byWidgetPredicate((widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).border != null),
        ))
        .decoration as BoxDecoration;
    expect(telefono(pendiente).color, Colors.transparent);
    expect(
      (telefono(pendiente).border as Border).top.color,
      const Color(0xFF565656),
    );
    expect(telefono(confirmada).color, const Color(0xFF239B59));

    await tester.tap(confirmada);
    await tester.tap(pendiente);
    expect(clics, ['pendiente']);
    confirmacionesWhatsApp.value = {
      'pendiente': EstadoConfirmacionWhatsApp.guardando,
    };
    await tester.pump();
    expect(aviso('Confirmando por WhatsApp'), findsOneWidget);
    confirmacionesWhatsApp.value = {
      'pendiente': EstadoConfirmacionWhatsApp.confirmada,
    };
    await tester.pumpAndSettle();
    expect(pendiente, findsNothing);
    expect(confirmada, findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
