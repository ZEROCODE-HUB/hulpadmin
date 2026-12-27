import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_fonts/src/google_fonts_base.dart' as fonts;
import 'package:hulp_admin/backend/solicitudes_lotes.dart';
import 'package:hulp_admin/components/fecha_hora_solicitud_widget.dart';

void main() {
  group('Repetición semanal', () {
    test('repite hasta fin de mes y deduplica los días seleccionados', () {
      final base = {
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 16),
        DateTime(2026, 12, 17),
        DateTime(2026, 12, 22),
      };
      expect(fechasParaLote(base, repetirCadaSemana: true), [
        for (final dia in [15, 16, 17, 22, 23, 24, 29, 30, 31])
          DateTime(2026, 12, dia),
      ]);
      expect(fechasParaLote(base), base.toList());
    });

    test('cada fecha se repite solo en su mes, incluso en febrero bisiesto',
        () {
      final base = {DateTime(2028, 1, 29), DateTime(2028, 2, 22)};
      expect(fechasParaLote(base, repetirCadaSemana: true), [
        DateTime(2028, 1, 29),
        DateTime(2028, 2, 22),
        DateTime(2028, 2, 29),
      ]);
    });

    test('respeta el límite del lote tras expandir la selección', () {
      final base = {
        for (var dia = 1; dia <= 4; dia++) DateTime(2030, 1, dia),
        DateTime(2030, 2, 28),
      };
      expect(fechasParaLote(base, repetirCadaSemana: true),
          hasLength(maxFechasLote));
      expect(
          fechasParaLote({...base, DateTime(2030, 1, 5)},
              repetirCadaSemana: true),
          isNull);
    });
  });

  group('parseHoraSolicitud', () {
    test('accepts lowercase 12-hour values and converts them to 24-hour time',
        () {
      expect(parseHoraSolicitud('9:30am'), DateTime(1970, 1, 1, 9, 30));
      expect(parseHoraSolicitud('9:30pm'), DateTime(1970, 1, 1, 21, 30));
      expect(parseHoraSolicitud('12:00am'), DateTime(1970, 1, 1, 0));
      expect(parseHoraSolicitud('12:00pm'), DateTime(1970, 1, 1, 12));
    });

    test('rejects uppercase, whitespace, 24-hour and invalid clock values', () {
      for (final value in [
        '9:30 AM',
        '9:30 am',
        '21:30',
        '0:30am',
        '13:30pm',
        '9:75am',
        '9:3am',
        '',
      ]) {
        expect(parseHoraSolicitud(value), isNull, reason: value);
      }
    });
  });

  test('formats stored times back into the editable lowercase form', () {
    expect(formatHoraSolicitud(DateTime(1970, 1, 1, 9, 30)), '9:30am');
    expect(formatHoraSolicitud(DateTime(1970, 1, 1, 21, 30)), '9:30pm');
  });

  group('Selección de fechas', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late ByteData fuente;

    setUpAll(() async {
      final config = jsonDecode(
          await File('.dart_tool/package_config.json').readAsString()) as Map;
      final flutter = (config['packages'] as List)
          .firstWhere((p) => p['name'] == 'flutter');
      final ruta = Uri.parse('${flutter['rootUri']}/')
          .resolve('../flutter_tools/static/Ahem.ttf');
      fuente = ByteData.sublistView(await File.fromUri(ruta).readAsBytes());
      fonts.assetManifest = _FuentesPrueba();
      GoogleFonts.config.allowRuntimeFetching = false;
    });

    setUp(() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final nombre = utf8.decode(message!.buffer.asUint8List());
        if (nombre.startsWith('test_fonts/')) return Future.value(fuente);
        return messenger.delegate.send('flutter/assets', message);
      });
    });

    testWidgets(
        'conserva fechas entre meses, limita y permite desmarcar o limpiar',
        (tester) async {
      var fechas = <DateTime>{};
      final clave = GlobalKey<FechaHoraSolicitudWidgetState>();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, actualizar) => FechaHoraSolicitudWidget(
                    key: clave,
                    firstDate: DateTime(2030),
                    selectedDates: fechas,
                    maxDates: 2,
                    onDatesChanged: (seleccion) =>
                        actualizar(() => fechas = seleccion),
                    onDateChanged: (_) =>
                        fail('El alta múltiple solo emite el conjunto.'),
                    onTimeChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mes siguiente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5'));
      await tester.pumpAndSettle();
      expect(fechas, {DateTime(2030, 1, 15), DateTime(2030, 2, 5)});
      expect(find.text('2 de 2 fechas'), findsOneWidget);
      await tester.tap(find.text('6'));
      expect(fechas.length, 2);
      await tester.tap(find.text('5'));
      await tester.pumpAndSettle();
      expect(fechas, {DateTime(2030, 1, 15)});
      expect(clave.currentState!.validate(requireTime: false), isTrue);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Limpiar'));
      await tester.pumpAndSettle();
      expect(fechas, isEmpty);
      expect(clave.currentState!.validate(requireTime: false), isFalse);
    });
  });
}

class _FuentesPrueba implements AssetManifest {
  @override
  List<String> listAssets() => [
        for (final familia in ['Inter', 'InterTight'])
          for (final peso in ['Regular', 'Medium', 'SemiBold', 'Bold'])
            'test_fonts/$familia-$peso.ttf',
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
