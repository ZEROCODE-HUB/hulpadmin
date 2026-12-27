import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hulp_admin/components/aceptar_proveedor_widget.dart';
import 'package:hulp_admin/backend/registro_proveedor_revision.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final consultas = <String>[];
  Map<String, dynamic>? aprobacionAnterior;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://registro.test',
      anonKey: 'test-key',
      debug: false,
      httpClient: MockClient((request) async {
        consultas.add(request.url.path);
        Object? data;
        if (request.url.path.endsWith('/consultar_registro_proveedor_v2')) {
          final proveedor = jsonDecode(request.body)['p_proveedor'];
          if (proveedor == 'titular') {
            data = {
              'envio': 'prueba',
              'documentos': {
                'cedula_frente': 'titular/prueba/cedula_frente.jpg',
              },
            };
          }
        } else if (request.url.path.endsWith('/usuarios')) {
          final id = request.url.queryParameters['id']!.substring(3);
          if (request.method == 'PATCH') {
            aprobacionAnterior =
                jsonDecode(request.body) as Map<String, dynamic>;
            data = [
              {'id': id},
            ];
          } else {
            data = [
              {
                'id': id,
                'rol': 'proveedor',
                'verificado': 'pendiente',
                if (id != 'titular') ...{
                  'nombre_completo': 'Proveedor de Admin',
                  'cedula': 'https://registro.test/cedula.pdf',
                  'cuenta_bancaria': 'cuentas/cuenta.pdf',
                  if (id == 'anterior-completo')
                    'contrato': 'contratos/contrato.pdf',
                },
              },
            ];
          }
        } else {
          data = [
            {'ruta': 'titular/hoja-de-vida.pdf'},
          ];
        }
        return http.Response(jsonEncode(data), 200,
            request: request, headers: {'content-type': 'application/json'});
      }),
    );
  });

  test('la consulta carga el contrato de revisión', () async {
    final registro = await RegistroProveedorRevision.consultar('titular');
    expect(registro?.documentos['cedula_frente'],
        'titular/prueba/cedula_frente.jpg');
  });

  testWidgets(
      'la inscripción v2 muestra los documentos de Talento y requiere contrato',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: AceptarProveedorWidget(
          idproveedor: 'titular',
          nombreProveedor: 'Laura Méndez',
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(consultas, contains('/rest/v1/rpc/consultar_registro_proveedor_v2'));
    expect(find.text('Frente de la cédula'), findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(' | '));
    expect(find.text('Hoja de vida'), findsOneWidget);
    expect(find.text('Laura Méndez'), findsOneWidget);
    expect(find.text('Soporte de seguridad social'), findsOneWidget);
    expect(find.text('Opcional'), findsOneWidget);
    expect(find.text('Contrato firmado'), findsOneWidget);
    expect(find.text('Obligatorio'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNWidgets(4));
    expect(find.text('0 de 4 verificadas'), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Antecedentes'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 4 verificadas'), findsOneWidget);
    final aceptar = find.widgetWithText(FilledButton, 'Aceptar inscripción');
    expect(tester.widget<FilledButton>(aceptar).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'el alta manual usa la revisión común y pide solo el contrato faltante',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: AceptarProveedorWidget(idproveedor: 'anterior')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Proveedor de Admin'), findsOneWidget);
    expect(find.text('Verificaciones'), findsOneWidget);
    expect(find.text('Documentos del registro'), findsOneWidget);
    expect(find.text('Cédula'), findsOneWidget);
    expect(find.text('Cuenta bancaria'), findsOneWidget);
    expect(find.text('Contrato firmado'), findsOneWidget);
    expect(find.text('Adjuntar'), findsOneWidget);
    expect(find.text('Ver'), findsNWidgets(3));
  });

  testWidgets(
      'aprobar un alta manual completa conserva los documentos guardados',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
          body: AceptarProveedorWidget(idproveedor: 'anterior-completo')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Contrato'), findsOneWidget);
    expect(find.text('Adjuntar'), findsNothing);
    for (final control in [
      'Antecedentes',
      'Referencias',
      'Certificaciones',
      'Datos personales y bancarios',
    ]) {
      await tester.tap(find.widgetWithText(CheckboxListTile, control));
      await tester.pump();
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Aceptar inscripción'));
    await tester.pumpAndSettle();
    expect(aprobacionAnterior, {'verificado': 'verificado'});
  });
}
