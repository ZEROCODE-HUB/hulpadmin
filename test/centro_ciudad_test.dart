import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hulp_admin/flutter_flow/centro_ciudad_controller.dart';
import 'package:hulp_admin/flutter_flow/places_service.dart';
import 'package:hulp_admin/flutter_flow/ubicacion_helpers.dart';

Map<String, dynamic> resultadoCiudad({
  String ciudad = 'Medellín',
  String departamento = 'Antioquia',
  String pais = 'CO',
  double latitud = 6.24,
  double longitud = -75.58,
}) =>
    {
      'types': ['locality', 'political'],
      'address_components': [
        {
          'long_name': ciudad,
          'types': ['locality']
        },
        {
          'long_name': departamento,
          'types': ['administrative_area_level_1']
        },
        {
          'short_name': pais,
          'types': ['country']
        },
      ],
      'geometry': {
        'location': {'lat': latitud, 'lng': longitud}
      },
    };

http.Response respuesta(List<dynamic> resultados) => http.Response(
      jsonEncode({'status': 'OK', 'results': resultados}),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  test('reintenta Arauca en su departamento y prefiere el centro urbano',
      () async {
    final consultas = <String?>[];
    Map<String, dynamic> lugar(
        String tipo, double latitud, String departamento) {
      final resultado = resultadoCiudad(
        ciudad: 'Arauca',
        departamento: departamento,
        latitud: latitud,
        longitud: -70.754,
      );
      resultado['types'] = [tipo, 'political'];
      final componentes = resultado['address_components'] as List;
      if (tipo == 'administrative_area_level_1') {
        componentes.removeAt(0);
      } else {
        componentes[0]['types'] = [tipo];
      }
      return resultado;
    }

    await http.runWithClient(() async {
      expect(await PlacesService('test').resolverCentroCiudad('Arauca'),
          const Coordenadas(7.087, -70.754));
      expect(consultas, ['Arauca, Colombia', 'Arauca, Arauca, Colombia']);
    },
        () => MockClient((request) async {
              consultas.add(request.url.queryParameters['address']);
              expect(request.url.queryParameters['components'], 'country:CO');
              return respuesta(consultas.length == 1
                  ? [lugar('administrative_area_level_1', 6.547, 'Arauca')]
                  : [
                      lugar('administrative_area_level_2', 6.780, 'Arauca'),
                      lugar('locality', 7.087, 'Arauca'),
                      lugar('locality', 8.000, 'Otro'),
                    ]);
            }));
  });

  test('busca Pereira por ciudad y país y comparte peticiones concurrentes',
      () async {
    var consultas = 0;
    final pendiente = Completer<http.Response>();
    await http.runWithClient(() async {
      final servicio = PlacesService('test');
      final primero = servicio.resolverCentroCiudad('Pereira');
      final segundo = servicio.resolverCentroCiudad('Pereira');
      const centroPereira = Coordenadas(4.81, -75.7);
      pendiente.complete(respuesta([
        resultadoCiudad(ciudad: 'Cali'),
        resultadoCiudad(ciudad: 'Pereira', pais: 'US'),
        resultadoCiudad(
          ciudad: 'Pereira',
          departamento: 'Risaralda',
          latitud: centroPereira.latitud,
          longitud: centroPereira.longitud,
        ),
      ]));
      expect(await primero, centroPereira);
      expect(await segundo, centroPereira);
      expect(await servicio.resolverCentroCiudad('pereira'), centroPereira);
      expect(consultas, 1);
    },
        () => MockClient((request) {
              consultas++;
              expect(
                  request.url.queryParameters['address'], 'Pereira, Colombia');
              expect(request.url.queryParameters['components'], 'country:CO');
              return pendiente.future;
            }));
  });

  test('no guarda fallos en caché y rechaza resultados parciales o ambiguos',
      () async {
    var consultas = 0;
    await http.runWithClient(() async {
      final servicio = PlacesService('test');
      expect(await servicio.resolverCentroCiudad('Medellín'), isNull);
      expect(await servicio.resolverCentroCiudad('Medellín'), isNull);
      expect(await servicio.resolverCentroCiudad('Medellín'),
          const Coordenadas(6.24, -75.58));
      expect(consultas, 3);
    },
        () => MockClient((_) async {
              consultas++;
              if (consultas == 1) {
                return respuesta([
                  {...resultadoCiudad(), 'partial_match': true}
                ]);
              }
              if (consultas == 2) {
                return respuesta([
                  resultadoCiudad(),
                  resultadoCiudad(departamento: 'Otro', latitud: 7),
                ]);
              }
              return respuesta([resultadoCiudad()]);
            }));
  });

  test('reconoce Bogotá D.C. y no acepta direcciones como centro de ciudad',
      () async {
    await http.runWithClient(() async {
      expect(await PlacesService('test').resolverCentroCiudad('Bogotá D.C.'),
          const Coordenadas(4.71, -74.07));
    },
        () => MockClient((_) async => respuesta([
              {
                ...resultadoCiudad(ciudad: 'Bogotá'),
                'types': ['street_address']
              },
              resultadoCiudad(
                  ciudad: 'Bogotá',
                  departamento: 'Bogotá D.C.',
                  latitud: 4.71,
                  longitud: -74.07),
            ])));
  });

  test('error de Google o coordenadas inválidas no producen centro ficticio',
      () async {
    var consultas = 0;
    await http.runWithClient(() async {
      final servicio = PlacesService('test');
      expect(await servicio.resolverCentroCiudad('Medellín'), isNull);
      expect(await servicio.resolverCentroCiudad('Medellín'), isNull);
      expect(await servicio.resolverCentroCiudad(''), isNull);
    },
        () => MockClient((_) async => ++consultas == 1
            ? http.Response('error', 403)
            : respuesta([resultadoCiudad(latitud: 100)])));
  });

  test('un resultado antiguo no sustituye el centro de la ciudad nueva',
      () async {
    final medellin = Completer<Coordenadas?>();
    final cali = Completer<Coordenadas?>();
    var consultas = 0;
    final controlador = CentroCiudadController((id, nombre) {
      consultas++;
      return id == 'med' ? medellin.future : cali.future;
    });
    addTearDown(controlador.dispose);
    final anterior = controlador.actualizar('med', null);
    final actual = controlador.actualizar('cali', null);
    cali.complete(const Coordenadas(3.45, -76.53));
    await actual;
    medellin.complete(null);
    await anterior;
    expect(controlador.centro, const Coordenadas(3.45, -76.53));
    expect(controlador.fallo, isFalse);
    await controlador.actualizar('cali', null);
    expect(consultas, 2);
  });

  test('quitar ciudad o cerrar el formulario descarta resoluciones pendientes',
      () async {
    final pendiente = Completer<Coordenadas?>();
    final controlador =
        CentroCiudadController((id, nombre) => pendiente.future);
    final tarea = controlador.actualizar('med', null);
    await controlador.actualizar(null, null);
    expect(controlador.centro, isNull);
    expect(controlador.fallo, isFalse);
    controlador.dispose();
    pendiente.complete(const Coordenadas(6.24, -75.58));
    await tarea;
    expect(controlador.centro, isNull);
  });
}
