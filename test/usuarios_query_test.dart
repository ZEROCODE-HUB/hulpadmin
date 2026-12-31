import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hulp_admin/web/usuarios/usuarios_query.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Future<http.Response> Function(http.Request) responder;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://usuarios.test',
      anonKey: 'test-key',
      debug: false,
      httpClient: MockClient((request) => responder(request)),
    );
  });

  test('la página posterior a 1000 conserva el conteo exacto filtrado',
      () async {
    responder = (request) async {
      expect(request.url.path, '/rest/v1/vw_lista_usuarios_con_servicios');
      expect(request.headers['prefer'], 'count=exact');
      expect(request.url.queryParameters, containsPair('offset', '1000'));
      expect(request.url.queryParameters, containsPair('limit', '10'));
      expect(request.url.queryParameters, containsPair('rol', 'eq.usuario'));
      expect(
          request.url.queryParameters,
          containsPair(
              'order', 'fecha_registro.desc.nullslast,id.desc.nullslast'));
      expect(request.url.queryParameters,
          containsPair('nombre_completo', 'ilike.%Ana%'));
      expect(request.url.queryParameters,
          containsPair('fecha_registro', 'gte.2026-12-01T00:00:00.000Z'));
      expect(request.url.queryParameters,
          containsPair('usuario_externo', 'not.is.true'));
      expect(
          request.url.queryParameters,
          containsPair('tipo_documento',
              'in.("Cédula de ciudadanía","cedula ciudadania")'));
      return http.Response(
        jsonEncode([
          {'id': '1001'},
          {'id': '1002'}
        ]),
        206,
        request: request,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'content-range': '1000-1001/1002',
        },
      );
    };

    final pagina = await cargarPaginaUsuarios(
      indice: 100,
      tamano: 10,
      nombre: 'Ana',
      desde: DateTime.utc(2026, 12, 1),
      origen: OrigenUsuario.aplicativo,
      tipoDocumento: 'cedula de ciudadania',
      tiposDisponibles: {
        'Cédula de ciudadanía',
        'cedula ciudadania',
        'Pasaporte'
      },
    );

    expect(pagina.total, 1002);
    expect(pagina.indice, 100);
    expect(pagina.filas.map((usuario) => usuario.id), ['1001', '1002']);
  });

  test('sin documento incluye nulos y variantes históricas', () async {
    responder = (request) async {
      expect(
          request.url.queryParameters,
          containsPair('or',
              '(tipo_documento.is.null,tipo_documento.in.(" ","Sin documento"))'));
      return http.Response('[]', 200, request: request, headers: {
        'content-type': 'application/json',
        'content-range': '*/0',
      });
    };

    final pagina = await cargarPaginaUsuarios(
      indice: 0,
      tamano: 10,
      nombre: '',
      desde: null,
      origen: OrigenUsuario.todos,
      tipoDocumento: '',
      tiposDisponibles: {' ', 'Sin documento', 'Pasaporte'},
    );

    expect(pagina.total, 0);
    expect(pagina.filas, isEmpty);
  });
}
