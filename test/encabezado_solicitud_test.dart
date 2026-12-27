import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hulp_admin/components/encabezado_solicitud_widget.dart';
import 'package:hulp_admin/components/solicitud_facturacion_widgets.dart';

void main() {
  testWidgets('el clic de factura y la etiqueta FE son independientes',
      (tester) async {
    var clics = 0;
    Finder aviso(String mensaje) => find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.tooltip == mensaje);
    Future<void> montar({required bool facturado, required bool fe}) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TicketFacturacion(
            numero: '#1201',
            facturado: facturado,
            requiereFe: fe,
            apilado: true,
            onFacturar: () => clics++,
          ),
        ),
      ));
    }

    await montar(facturado: false, fe: true);
    final estiloFe = tester.widget<Text>(find.text('FE')).style;
    await tester.tap(find.text('#1201'));
    expect(clics, 1);
    expect(aviso('Marcar como facturada'), findsOneWidget);
    await montar(facturado: true, fe: true);
    expect(tester.widget<Text>(find.text('FE')).style, estiloFe);
    expect(aviso('Factura registrada'), findsOneWidget);
    await tester.tap(find.text('#1201'));
    expect(clics, 1);
    await montar(facturado: true, fe: false);
    expect(find.text('FE'), findsNothing);
    expect(aviso('Factura registrada'), findsOneWidget);
  });

  testWidgets('el ticket permite desmarcar y se bloquea al guardar',
      (tester) async {
    var desmarcados = 0;
    var marcas = 0;
    Future<void> montar({required bool guardando}) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TicketFacturacion(
                numero: '#1201',
                facturado: true,
                guardando: guardando,
                onFacturar: () => marcas++,
                onDesmarcar: () => desmarcados++,
              ),
            ),
          ),
        );

    await montar(guardando: false);
    expect(
      find.byWidgetPredicate((widget) =>
          widget is Semantics &&
          widget.properties.tooltip == 'Desmarcar facturación'),
      findsOneWidget,
    );
    await tester.tap(find.text('#1201'));
    expect(desmarcados, 1);
    expect(marcas, 0);

    await montar(guardando: true);
    await tester.tap(find.text('#1201'));
    expect(desmarcados, 1);
    expect(marcas, 0);
  });

  for (final width in [320.0, 1200.0]) {
    testWidgets('ticket y estado visibles en encabezado a $width px',
        (tester) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var aperturas = 0, cierres = 0;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: EncabezadoSolicitudWidget(
                      titulo: 'Editar solicitud',
                      ticket: 1060,
                      estado: 'finalizadas',
                      onEstado: (_) => aperturas++,
                      onCerrar: () => cierres++)))));
      expect(find.textContaining('#1060', findRichText: true), findsOneWidget);
      expect(find.text('Finalizado'), findsOneWidget);
      await tester.tap(find.text('Finalizado'));
      expect(aperturas, 1);
      await tester.tap(find.byTooltip('Cerrar'));
      expect(cierres, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
