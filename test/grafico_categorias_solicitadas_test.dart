import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hulp_admin/backend/solicitudes_http_client.dart';
import 'package:hulp_admin/custom_code/widgets/grafico_categorias_solicitadas.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets(
      'agrega todas las páginas de categorías sin contar filas repetidas',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final endpoint = Uri.parse('https://backend.example');
    final cursores = <String?>[];
    String id(int numero) => numero.toString().padLeft(4, '0');
    Map<String, String?> fila(int numero, String? categoria) => {
          'solicitud_id': id(numero),
          'categoria_nombre': categoria,
        };
    final filas = [
      for (var i = 1; i <= 215; i++)
        fila(i, i <= 205 ? 'Plomería' : 'Limpieza'),
      fila(215, 'Limpieza'),
      fila(216, null),
    ];
    await Supabase.initialize(
      url: endpoint.toString(),
      anonKey: 'test-key',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      httpClient: SolicitudesHttpClient(
        supabaseUrl: endpoint,
        client: MockClient((request) async {
          expect(request.url.path, '/functions/v1/solicitudes-finanzas');
          final body = jsonDecode(request.body) as Map;
          expect(body['tabla'], 'vw_solicitudes_servicios_completa');
          expect(body['metodo'], 'GET');
          final query = Uri.splitQueryString(body['query'] as String);
          expect(query['select'], 'solicitud_id,categoria_nombre');
          expect(query['order'], startsWith('solicitud_id.asc'));
          expect(query['limit'], '100');
          final cursor = query['solicitud_id'];
          cursores.add(cursor);
          final pagina = filas
              .where((fila) =>
                  cursor == null ||
                  fila['solicitud_id']!.compareTo(cursor.substring(3)) > 0)
              .take(100)
              .toList();
          return http.Response(jsonEncode(pagina), 200,
              request: request,
              headers: {'content-type': 'application/json'});
        }),
      ),
    );
    addTearDown(() => Supabase.instance.dispose());

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
            child: GraficoCategoriasSolicitadas(width: 520, height: 420)),
      ),
    ));
    for (var intento = 0; intento < 6 && cursores.length < 3; intento++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();

    expect(cursores, [null, 'gt.0100', 'gt.0200'],
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((texto) => texto.data)
            .join(' | '));
    expect(find.text('Plomería (95%)'), findsOneWidget);
    expect(find.text('Limpieza (5%)'), findsOneWidget);
    final grafico = tester.widget<PieChart>(find.byType(PieChart));
    expect(grafico.data.sections.map((seccion) => seccion.value), [205, 10]);
    expect(tester.takeException(), isNull);
  });
}
