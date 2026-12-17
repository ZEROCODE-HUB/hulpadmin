import 'dart:async';
import 'dart:convert';

import 'package:data_table_2/data_table_2.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hulp_admin/components/solicitud_horas_dialog.dart';
import 'package:hulp_admin/web/solicitudes/agenda_dia_widget.dart';
import 'package:hulp_admin/web/solicitudes/solicitudes_data_table.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const id = 'solicitud-1';
  final pasos = <String, Map<String, String>>{
    'aceptar': {'hora': '2026-10-01T12:00:00Z'},
    'en_camino': {'hora': '2026-10-01T13:20:00Z', 'version': 'version-1'},
    'empece': {'hora': '2026-10-01T14:00:00Z'},
  };
  Map<String, dynamic>? correccion;
  var lecturasAgenda = 0;
  var claveVigente = 'vigente';

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://agenda.test',
      anonKey: 'test-key',
      debug: false,
      httpClient: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final Object data;
        switch (body['accion']) {
          case 'agenda_dia_admin':
            lecturasAgenda++;
            data = {
              'ahora': '2026-10-01T16:00:00Z',
              'ciudades': [],
              'proveedores': [],
              'filas': [
                if (body['fecha'] != '2026-10-02')
                  {
                    'solicitud_id': id,
                    'estado_solicitud': 'finalizadas',
                    'agendada_en': '2026-10-01T14:10:00Z',
                    'marcadores': {'version': 0},
                    'pasos': pasos,
                  },
              ],
            };
          case 'agenda_ciclos_admin':
            expect(body['id'], id);
            data = {
              'ciclos': [
                {
                  'ciclo': 'anterior',
                  'vigente': false,
                  'pasos': {
                    'en_camino': {'hora': '2026-10-01T12:30:00Z'},
                  },
                },
                {'ciclo': claveVigente, 'vigente': true, 'pasos': pasos},
              ],
            };
          case 'agenda_corregir_hora_admin':
            correccion = body;
            pasos[body['paso'] as String] = {'hora': body['hora'] as String};
            data = {};
          default:
            throw StateError('Acción inesperada: ${body['accion']}');
        }
        return http.Response(jsonEncode(data), 200,
            headers: {'content-type': 'application/json'});
      }),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  testWidgets('edita el paso de la celda y recarga la agenda al guardar',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cambios = StreamController<String?>.broadcast();
    final confirmaciones =
        ValueNotifier(<String, EstadoConfirmacionWhatsApp>{});
    addTearDown(cambios.close);
    addTearDown(confirmaciones.dispose);

    // El widget usa Google Fonts. Servir una fuente local evita pedirla por red.
    final mensajero = tester.binding.defaultBinaryMessenger;
    const codec = StringCodec();
    const fuentes = {'Inter-Regular.otf', 'InterTight-SemiBold.otf'};
    mensajero.setMockMessageHandler('flutter/assets', (mensaje) async {
      final ruta = codec.decodeMessage(mensaje);
      if (ruta == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage({
          for (final fuente in fuentes)
            fuente: [
              {'asset': fuente},
            ],
        });
      }
      return mensajero.delegate.send(
        'flutter/assets',
        fuentes.contains(ruta)
            ? codec.encodeMessage('fonts/MaterialIcons-Regular.otf')
            : mensaje,
      );
    });

    Future<void> esperar(Finder finder) async {
      // Supabase decodifica las respuestas en un isolate fuera del reloj fake.
      for (var intento = 0; intento < 50 && !finder.tryEvaluate(); intento++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsOneWidget);
    }

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AgendaDiaWidget(
          activa: true,
          cambios: cambios.stream,
          onHoraGuardada: cambios.add,
          encabezado: (descarga) => descarga,
          abrirDetalles: (_) {},
          abrirCliente: (_) {},
          enviarPerfil: (_) {},
          enviandoPerfiles: const {},
          confirmaciones: confirmaciones,
          confirmarWhatsApp: (_) {},
          cambiarMarcador: (_, __, ___) {},
          marcadoresGuardando: const {},
          erroresMarcador: const {},
        ),
      ),
    ));
    await esperar(find.text('8:20 AM'));
    final tabla = tester.widget<DataTable2>(find.byType(DataTable2));
    final decoracion =
        (tabla.rows.last as DataRow2).decoration as BoxDecoration;
    expect((decoracion.border! as Border).bottom, BorderSide.none);

    await tester.tap(find.text('Sin perfil enviado'));
    await tester.pumpAndSettle();
    expect(find.text('No hay servicios con estos filtros'), findsOneWidget);
    expect(find.text('Prueba con otros filtros para ver más servicios.'),
        findsOneWidget);
    expect(find.byIcon(Icons.calendar_month_outlined), findsOneWidget);
    expect(find.byType(DataTable2), findsNothing);
    await tester.tap(find.text('Sin perfil enviado'));
    await tester.pumpAndSettle();
    expect(find.text('No hay servicios con estos filtros'), findsNothing);
    expect(find.byType(DataTable2), findsOneWidget);

    await tester.tap(find.widgetWithIcon(OutlinedButton, Icons.chevron_right));
    await tester.pump();
    await esperar(find.text('No hay servicios agendados para este día'));
    expect(find.text('Selecciona otra fecha para consultar la agenda.'),
        findsOneWidget);
    expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
    expect(find.byType(DataTable2), findsNothing);
    await tester.tap(find.widgetWithIcon(OutlinedButton, Icons.chevron_left));
    await tester.pump();
    await esperar(find.text('8:20 AM'));
    final lecturasIniciales = lecturasAgenda;

    final dialogo = find.byType(SolicitudHorasDialog);
    final campoHora = find.byWidgetPredicate((widget) =>
        widget is TextField && widget.decoration?.hintText == '9:30am');
    final motivo = find.widgetWithText(TextFormField, 'Escribe el motivo');
    for (final (celda, paso, hora) in [
      ('7:00 AM', 'Aceptado', '7:00am'),
      ('9:00 AM', 'Empecé', '9:00am'),
      ('Sin hora registrada', 'Terminé', ''),
      ('8:20 AM', 'En camino', '8:20am'),
    ]) {
      await tester.tap(find.text(celda));
      await tester.pump();
      await esperar(find.descendant(of: dialogo, matching: find.text(paso)));
      await tester.pumpAndSettle();
      expect(find.text('Ciclo de asignación'), findsNothing);
      expect(tester.widget<TextField>(campoHora).controller!.text, hora);
      expect(tester.getTopLeft(find.text('Fecha *')).dx,
          lessThan(tester.getTopLeft(campoHora).dx));
      if (paso != 'En camino') {
        await tester.tap(find.text('Cerrar'));
        await tester.pumpAndSettle();
      }
    }
    expect(correccion, isNull);

    tester.view.physicalSize = const Size(390, 800);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Fecha *')).dy,
        lessThan(tester.getTopLeft(campoHora).dy));
    expect(find.text('Guardar hora').hitTestable(), findsOneWidget);
    tester.view.physicalSize = const Size(1600, 900);
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(of: dialogo, matching: find.text('1')));
    await tester.enterText(campoHora, '8:25am');
    await tester.tap(find.text('Guardar hora'));
    await esperar(find.text('8:25 AM'));
    await tester.pumpAndSettle();

    expect(correccion, containsPair('id', id));
    expect(correccion, containsPair('ciclo', 'vigente'));
    expect(correccion, containsPair('paso', 'en_camino'));
    expect(correccion, containsPair('hora', '2026-10-01T13:25:00.000Z'));
    expect(correccion, containsPair('version', 'version-1'));
    expect(correccion, containsPair('motivo', ''));
    expect(dialogo, findsNothing);
    expect(lecturasAgenda, lecturasIniciales + 1);
    expect(find.text('8:25 AM'), findsOneWidget);

    await tester.tap(find.text('8:25 AM'));
    await tester.pump();
    await esperar(campoHora);
    await tester.pumpAndSettle();
    claveVigente = 'nueva-asignacion';
    await tester.enterText(campoHora, '8:26am');
    await tester.enterText(
        motivo, 'Intento posterior a un cambio de asignación');
    await tester.tap(find.text('Guardar hora'));
    await esperar(find.textContaining('La asignación cambió.'));
    expect(find.text('Guardar hora'), findsNothing);
    expect(correccion, containsPair('hora', '2026-10-01T13:25:00.000Z'));
  });
}
