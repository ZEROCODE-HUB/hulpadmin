import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_fonts/src/google_fonts_base.dart' as fonts;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hulp_admin/app_state.dart';
import 'package:hulp_admin/backend/supabase/supabase.dart';
import 'package:hulp_admin/components/modal_con_encabezado_fijo.dart';
import 'package:hulp_admin/components/aviso_proveedor_anterior_dialog.dart';
import 'package:hulp_admin/components/aceptar_proveedor_widget.dart';
import 'package:hulp_admin/components/agregar_soporte_widget.dart';
import 'package:hulp_admin/components/crear_categoria_widget.dart';
import 'package:hulp_admin/components/crear_proveedor_widget.dart';
import 'package:hulp_admin/components/crear_servicio_widget.dart';
import 'package:hulp_admin/components/crear_subcategoria_widget.dart';
import 'package:hulp_admin/components/crear_usuario_widget.dart';
import 'package:hulp_admin/components/detalle_soporte_widget.dart';
import 'package:hulp_admin/components/detalle_solicitud_widget.dart';
import 'package:hulp_admin/components/edicion_solicitud_widget.dart';
import 'package:hulp_admin/components/editar_categoria_widget.dart';
import 'package:hulp_admin/components/editar_proveedor_widget.dart';
import 'package:hulp_admin/components/editar_servicio_widget.dart';
import 'package:hulp_admin/components/editar_subcategoria_widget.dart';
import 'package:hulp_admin/components/historial_servicios_widget.dart';
import 'package:hulp_admin/components/informacion_proveedor_widget.dart';
import 'package:hulp_admin/components/item_widget.dart';
import 'package:hulp_admin/components/notificacion2_widget.dart';
import 'package:hulp_admin/components/notificacioneliminar_widget.dart';
import 'package:hulp_admin/components/rechazar_proveedor_widget.dart';
import 'package:hulp_admin/components/ver_servicio_widget.dart';
import 'package:hulp_admin/components/finalizar_servicio2_widget.dart';
import 'package:hulp_admin/components/recibo_widget.dart';
import 'package:hulp_admin/web/categorias/categorias_widget.dart';
import 'package:hulp_admin/web/detalle_proveedor/detalle_proveedor_widget.dart';
import 'package:hulp_admin/web/servicios/servicios_widget.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _CanalSinRed implements WebSocketChannel {
  @override
  final WebSocketSink sink = _SumideroSinRed();
  @override
  Future<void> get ready async {}
  @override
  String? get closeReason => null;
  @override
  int? get closeCode => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SumideroSinRed implements WebSocketSink {
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
  @override
  void add(dynamic data) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Fuentes extends AssetManifest {
  @override
  List<String> listAssets() => [
        for (final family in ['Inter', 'InterTight'])
          for (final weight in [
            'Thin',
            'ExtraLight',
            'Light',
            'Regular',
            'Medium',
            'SemiBold',
            'Bold',
            'ExtraBold',
            'Black'
          ])
            for (final italic in ['', 'Italic'])
              'test_fonts/$family-$weight$italic.ttf',
      ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ByteData fontBytes;
  String? nombreEditado;
  String? categoriaEditada;
  var permitirEdicionServicio = false;
  var permitirEdicionCategoria = false;
  Map<String, Object?> resumenFinalizacion = {};
  var cierres = 0;
  final firmasDocumentos = <String>[];
  setUpAll(() async {
    final config =
        jsonDecode(await File('.dart_tool/package_config.json').readAsString())
            as Map;
    final flutter = (config['packages'] as List)
        .firstWhere((p) => p['name'] == 'flutter') as Map;
    fontBytes = ByteData.sublistView(await File.fromUri(
            Uri.parse('${flutter['rootUri']}/')
                .resolve('../flutter_tools/static/Ahem.ttf'))
        .readAsBytes());
    GoogleFonts.config.allowRuntimeFetching = false;
    fonts.assetManifest = _Fuentes();
    SharedPreferences.setMockInitialValues({});
    await FFAppState().initializePersistedState();
    await Supabase.initialize(
      url: 'https://modales.test',
      anonKey: 'test-key',
      debug: false,
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/rpc/consultar_registro_proveedor_v2')) {
          if (jsonDecode(request.body)['p_proveedor'] == 'usuario-anterior') {
            return http.Response('null', 200,
                request: request, headers: {'content-type': 'application/json'});
          }
          return http.Response(
            jsonEncode({
              'envio': 'envio-qa',
              'fecha_nacimiento': '1994-07-28',
              'fecha_expedicion': '2018-03-15',
              'emergencia_nombre': 'Contacto QA',
              'emergencia_parentesco': 'Hermana / hermano',
              'emergencia_telefono': '3001230000',
              'cuenta_id': 'cuenta-qa',
              'cuenta_propia': false,
              'relacion_titular': 'Hermano(a)',
              'eps': 'EPS QA',
              'arl': 'ARL QA',
              'pension': 'Pensión QA',
              'documentos': {
                'cedula_frente': 'qa/cedula_frente.png',
                'cedula_reverso': 'qa/cedula_reverso.png',
                'certificado_bancario': 'qa/certificado_bancario.png',
                'cedula_titular': 'qa/cedula_titular.png',
                'contrato_firmado': 'qa/contrato_firmado.png',
              },
              'autorizaciones': {
                'terminos_condiciones': {
                  'version': '1',
                  'aceptada_en': '2026-12-20T14:38:08.852983Z',
                },
              },
            }),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.startsWith('/storage/v1/object/sign/')) {
          firmasDocumentos.add(request.url.path);
          return http.Response(
            jsonEncode({'signedURL': '/object/sign/qa/documento?token=qa'}),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.endsWith('/functions/v1/solicitudes-finanzas')) {
          final accion = (jsonDecode(request.body) as Map)['accion'];
          if (accion == 'resumen_finalizacion_admin') {
            return http.Response(jsonEncode(resumenFinalizacion), 200,
                headers: {'content-type': 'application/json'});
          }
          if (accion == 'finalizar_admin') {
            cierres++;
            return http.Response('true', 200,
                headers: {'content-type': 'application/json'});
          }
        }
        if (permitirEdicionCategoria &&
            request.method == 'PATCH' &&
            request.url.pathSegments.last == 'categorias') {
          expect(request.url.queryParameters['id'], 'eq.cat-1');
          categoriaEditada = jsonDecode(request.body)['nombre'] as String;
          return http.Response('', 204, request: request);
        }
        if (permitirEdicionServicio &&
            request.method == 'PATCH' &&
            request.url.pathSegments.last == 'servicios') {
          expect(request.url.queryParameters['id'], 'eq.servicio-1');
          nombreEditado = jsonDecode(request.body)['nombre'] as String;
          return http.Response('', 204, request: request);
        }
        expect(request.method, 'GET'); // Abrir/cerrar nunca escribe datos.
        final filtros = request.url.queryParameters;
        if (request.url.path.endsWith('/usuarios') &&
            filtros['id'] == 'eq.usuario-anterior') {
          return http.Response(
            jsonEncode([
              {
                'id': 'usuario-anterior',
                'id_usuario': 2,
                'rol': 'proveedor',
                'nombre_completo': 'Proveedor de Admin',
                'verificado': 'verificado',
                'cedula': 'https://modales.test/archivos/cedula.pdf',
                'cuenta_bancaria': 'cuentas/soporte.pdf',
                'contrato': 'contratos/contrato.pdf',
              }
            ]),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        if (filtros['proveedor_id'] == 'eq.usuario-anterior' ||
            filtros['usuario_id'] == 'eq.usuario-anterior') {
          return http.Response('[]', 200,
              request: request, headers: {'content-type': 'application/json'});
        }
        final tabla = request.url.pathSegments.last;
        final rows = <String, List<Map<String, dynamic>>>{
          'solicitudes_servicio': [
            {
              'id': 'solicitud-1',
              'profesional_id': 'proveedor-1',
              'forma_pago': resumenFinalizacion['forma_pago'],
              'estado_pago': 'pendiente',
            },
          ],
          'vw_resumen_categorias': [
            {
              'id': 'cat-1',
              'nombre': categoriaEditada ?? 'Plomería',
              'estado': 'activo',
              'imagen_url': 'https://imagenes.test/modal.png',
              'creado_en': '2026-10-27T10:00:00Z',
              'total_subcategorias': 1,
              'total_solicitudes': 0,
            },
          ],
          'usuarios': [
            {
              'id': 'usuario-1',
              'id_usuario': 1,
              'nombres': 'Hulp QA',
              'apellidos': 'Registro',
              'foto_perfil_url': 'https://imagenes.test/proveedor.png',
              'redes_sociales': [
                'https://instagram.com/hulp.qa',
                'https://facebook.com/hulp.qa',
              ],
            }
          ],
          'certificaciones': [
            {
              'id': 'certificacion-qa',
              'usuario_id': 'usuario-1',
              'titulo': 'Certificación QA de prueba',
              'entidad_certificadora': 'Entidad QA',
              'documento_url': 'certificaciones/qa/certificacion.png',
            },
          ],
          'hojas_vida_proveedor': [
            {'ruta': 'qa/hoja_de_vida.pdf'},
          ],
          'cuentas_bancarias': [
            {
              'id': 'cuenta-qa',
              'usuario_id': 'usuario-1',
              'entidad_bancaria': 'Banco QA',
              'tipo_cuenta': 'Ahorros',
              'numero_cuenta': '0000000001',
              'nombre_titular': 'Titular QA',
            },
          ],
          'profesional_servicios': [
            {'usuario_id': 'usuario-1', 'servicio_id': 'servicio-qa'},
            {'usuario_id': 'usuario-1', 'servicio_id': 'servicio-qa-2'},
            {'usuario_id': 'usuario-1', 'servicio_id': 'servicio-qa-3'},
          ],
          if (tabla == 'categorias' &&
              (request.url.queryParameters['select'] ?? '')
                  .contains('subcategorias:subcategorias'))
            tabla: [
              {
                'id': 'categoria-qa',
                'nombre': 'Categoría QA',
                'subcategorias': [
                  {
                    'id': 'subcategoria-qa',
                    'nombre': 'Subcategoría QA',
                    'servicios': [
                      {
                        'id': 'servicio-qa',
                        'nombre': 'Servicio ofrecido QA',
                        'subcategoria_id': 'subcategoria-qa',
                      },
                      {
                        'id': 'servicio-qa-2',
                        'nombre': 'Servicio QA 2',
                        'subcategoria_id': 'subcategoria-qa',
                      },
                    ],
                  },
                  {
                    'id': 'subcategoria-qa-2',
                    'nombre': 'Subcategoría QA 2',
                    'servicios': [
                      {
                        'id': 'servicio-qa-3',
                        'nombre': 'Servicio QA 3',
                        'subcategoria_id': 'subcategoria-qa-2',
                      },
                    ],
                  },
                ],
              },
            ],
          if (tabla == 'servicios' || tabla == 'vw_resumen_servicios')
            tabla: [
              {
                'id': 'servicio-1',
                'subcategoria_id': 'sub-1',
                'nombre': nombreEditado ?? 'Servicio',
                'descripcion': 'Descripción',
                'informacion_relevante': 'Información del servicio',
                'precio': 10000.0,
                'estado': 'activo',
                'destacado': false,
                'fotos': List.filled(3, 'https://imagenes.test/modal.png'),
              }
            ],
          'soporte': [
            {
              'id': 'soporte-1',
              'nro': 1,
              'asunto': 'Consulta',
              'fecha_hora': null,
              'estado': null
            }
          ],
          'vw_solicitudes_servicios_completa': [
            {
              'solicitud_id': 'solicitud-1',
              'ticket': 1,
              'estado_solicitud': 'entrantes',
              'estado_pago': 'pendiente',
              'cliente_nombre_completo': 'Cliente',
              'servicio_nombre': 'Servicio',
              'categoria_nombre': 'Categoría',
              'precio_total': 10000.0,
              'fecha': '2026-10-27',
              'hora': '10:00:00'
            }
          ],
        };
        final datos = rows[tabla] ?? [];
        final single = request.url.queryParameters['limit'] == '1';
        return http.Response(
            jsonEncode(single && datos.isNotEmpty ? datos.first : datos), 200,
            request: request, headers: {'content-type': 'application/json'});
      }),
    );
    Supabase.instance.client.realtime.conn = _CanalSinRed();
  });
  tearDownAll(() => Supabase.instance.dispose());
  setUp(() {
    firmasDocumentos.clear();
    resumenFinalizacion = {
      'forma_pago': 'app',
      'pagado': false,
      'monto': 10500,
      'revision': 1,
      'metodo_pago': 'sin_registrar',
    };
    cierres = 0;
    permitirEdicionServicio = false;
    nombreEditado = null;
    permitirEdicionCategoria = false;
    categoriaEditada = null;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) {
      final name = utf8.decode(message!.buffer.asUint8List());
      if (name.startsWith('test_fonts/')) return Future.value(fontBytes);
      return messenger.delegate.send('flutter/assets', message);
    });
  });

  Future<void> esperar(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> prepararImagen(WidgetTester tester) async {
    final image = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.white, BlendMode.src);
      return recorder.endRecording().toImage(1, 1);
    });
    PaintingBinding.instance.imageCache.putIfAbsent(
        const NetworkImage('https://imagenes.test/modal.png'),
        () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: image!.clone()))));
    image!.dispose();
  }

  testWidgets('ficha de proveedor muestra el registro y abre archivos privados',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: const MaterialApp(
        home: DetalleProveedorWidget(proveedorId: 'usuario-1'),
      ),
    ));
    await esperar(tester);

    for (final texto in [
      '28/07/1994',
      '15/03/2018',
      'Contacto QA',
      'Hermana / hermano',
      '3001230000',
      'Titular QA',
      'Hermano(a)',
      'Banco QA',
      'EPS QA',
      'ARL QA',
      'Pensión QA',
      '20/12/2026 09:38 · Versión 1',
    ]) {
      expect(find.text(texto), findsOneWidget, reason: texto);
    }
    expect(find.text('0/3 cargados'), findsNothing);
    final documentos = <String, String>{
      'Hoja de vida': 'hojas-de-vida/qa/hoja_de_vida.pdf',
      'Frente de la cédula': 'registro-proveedores/qa/cedula_frente.png',
      'Reverso de la cédula': 'registro-proveedores/qa/cedula_reverso.png',
      'Certificado bancario':
          'registro-proveedores/qa/certificado_bancario.png',
      'Cédula del titular': 'registro-proveedores/qa/cedula_titular.png',
      'Contrato firmado': 'registro-proveedores/qa/contrato_firmado.png',
    };

    await tester.tap(find.text('Documentos'));
    await esperar(tester);
    expect(
        find.text('Certificación QA de prueba · Entidad QA'), findsOneWidget);
    for (final archivo in documentos.entries) {
      final fila = find
          .ancestor(of: find.text(archivo.key), matching: find.byType(Row))
          .first;
      final abrir = find.descendant(of: fila, matching: find.text('Abrir'));
      await tester.ensureVisible(abrir);
      await tester.tap(abrir);
      await esperar(tester);
      expect(firmasDocumentos.last, '/storage/v1/object/sign/${archivo.value}');
      expect(find.text('Abrir archivo'), findsOneWidget);
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Gestionar documentos y certificaciones'));
    await esperar(tester);
    final gestionTalento = find.byType(Dialog).last;
    for (final titulo in documentos.keys) {
      expect(find.descendant(of: gestionTalento, matching: find.text(titulo)),
          findsOneWidget, reason: titulo);
    }
    final certificado = find
        .ancestor(
          of: find.descendant(
              of: gestionTalento, matching: find.text('Certificado bancario')),
          matching: find.byType(Row),
        )
        .first;
    final abrirCertificado =
        find.descendant(of: certificado, matching: find.text('Abrir'));
    await tester.ensureVisible(abrirCertificado);
    await tester.tap(abrirCertificado);
    await esperar(tester);
    expect(firmasDocumentos.last,
        '/storage/v1/object/sign/registro-proveedores/qa/certificado_bancario.png');
    expect(find.text('Abrir archivo'), findsOneWidget);
    await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.text('Cerrar')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: gestionTalento, matching: find.text('Cerrar')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Servicios y referencias'));
    await tester.tap(find.text('Servicios y referencias'));
    await esperar(tester);
    expect(find.text('Referencias'), findsOneWidget);
    await tester.ensureVisible(find.text('Historial'));
    await tester.tap(find.text('Historial'));
    await esperar(tester);
    expect(find.text('Historial de servicios'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gestión de documentos conserva los adjuntos del alta de Admin',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: const MaterialApp(
        home: DetalleProveedorWidget(proveedorId: 'usuario-anterior'),
      ),
    ));
    await esperar(tester);
    await tester.tap(find.text('Documentos'));
    await esperar(tester);
    await tester.tap(find.text('Gestionar documentos y certificaciones'));
    await esperar(tester);
    final gestion = find.byType(Dialog).last;
    for (final titulo in ['Cédula', 'Cuenta bancaria', 'Contrato']) {
      expect(find.descendant(of: gestion, matching: find.text(titulo)),
          findsOneWidget);
    }
    expect(find.descendant(of: gestion, matching: find.text('Reemplazar')),
        findsNWidgets(3));
    expect(find.descendant(of: gestion, matching: find.text('Abrir')),
        findsNWidgets(3));
    expect(find.descendant(of: gestion, matching: find.text('Frente de la cédula')),
        findsNothing);
  });

  final categoria = VwResumenCategoriasRow({
    'id': 'cat-1',
    'nombre': 'Categoría',
    'imagen_url': 'https://imagenes.test/modal.png'
  });
  final subcategoria = VwResumenSubcategoriasRow({
    'id': 'sub-1',
    'nombre': 'Subcategoría',
    'imagen_url': 'https://imagenes.test/modal.png'
  });
  final casos = <String, Widget>{
    'aceptar proveedor':
        const AceptarProveedorWidget(idproveedor: 'proveedor-1'),
    'agregar soporte': const AgregarSoporteWidget(),
    'crear categoría': const CrearCategoriaWidget(),
    'crear proveedor': const CrearProveedorWidget(),
    'crear servicio':
        CrearServicioWidget(categoria: categoria, subcategoria: subcategoria),
    'crear subcategoría': CrearSubcategoriaWidget(categoriaid: categoria),
    'crear usuario': const CrearUsuarioWidget(),
    'detalle soporte': const DetalleSoporteWidget(idSoporte: 'soporte-1'),
    'detalle solicitud':
        const DetalleSolicitudWidget(solicitudId: 'solicitud-1'),
    'editar solicitud':
        const EdicionSolicitudWidget(solicitudId: 'solicitud-1'),
    'editar categoría': EditarCategoriaWidget(categoriarow: categoria),
    'editar proveedor': EditarProveedorWidget(
        idproveedor: VwProfesionalesCompletoRow({
      'profesional_id': 'proveedor-1',
      'nombres': 'Nombre',
      'apellidos': 'Apellido'
    })),
    'editar servicio': EditarServicioWidget(
        servicioId: 'servicio-1',
        categria: categoria,
        subcategria: subcategoria),
    'editar subcategoría': EditarSubcategoriaWidget(
        subcategoriaid: subcategoria, categoriaId: categoria),
    'ver subcategoría': EditarSubcategoriaWidget(
        subcategoriaid: subcategoria, categoriaId: categoria, ver: true),
    'historial de servicios':
        const HistorialServiciosWidget(userId: 'usuario-1'),
    'información proveedor':
        const InformacionProveedorWidget(proveedorId: 'usuario-1'),
    'agregar ítem': const ItemWidget(action: null),
    'notificación': const Notificacion2Widget(
        titulo: 'Resultado de la operación',
        texto: 'Mensaje',
        boton: 'Continuar',
        succes: false),
    'eliminar': const NotificacioneliminarWidget(
        titulo: 'Confirmar eliminación', texto: 'Mensaje', succes: false),
    'rechazar proveedor':
        const RechazarProveedorWidget(proveedorId: 'proveedor-1'),
    'ver servicio': const VerServicioWidget(servicioId: 'servicio-1'),
  };
  final cierresSimples = <String, Widget>{
    'finalizar servicio':
        const FinalizarServicio2Widget(servicioId: 'solicitud-1'),
    'recibo del chat': ReciboWidget(
        recibo: RecibosRow({
      'id': 'recibo-1',
      'estado': 'aceptado',
      'titulo': 'Recibo',
      'total': 10000.0
    })),
  };
  testWidgets('editar actualiza el listado de servicios sin navegar',
      (tester) async {
    permitirEdicionServicio = true;
    tester.view.physicalSize = const Size(1600, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await prepararImagen(tester);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: MaterialApp(
        home: ServiciosWidget(subcategoria: subcategoria, categoria: categoria),
      ),
    ));
    await esperar(tester);
    final listado = find.byType(ServiciosWidget);
    final pantalla = tester.state(listado);
    expect(find.text('Servicio'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.edit).first);
    await esperar(tester);
    final editor = find.byType(EditarServicioWidget);
    final nombre =
        find.descendant(of: editor, matching: find.byType(TextFormField)).first;
    await tester.enterText(nombre, 'Servicio actualizado');
    await tester.tap(find.text('Editar servicio').last);
    await esperar(tester);

    expect(nombreEditado, 'Servicio actualizado');
    expect(editor, findsNothing);
    expect(tester.state(listado), same(pantalla));
    expect(find.text('Servicio actualizado'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('editar categoría actualiza la tabla desde la misma ruta',
      (tester) async {
    permitirEdicionCategoria = true;
    tester.view.physicalSize = const Size(1600, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await prepararImagen(tester);

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: const MaterialApp(home: CategoriasWidget()),
    ));
    await esperar(tester);
    final listado = find.byType(CategoriasWidget);
    final pantalla = tester.state(listado);
    expect(find.text('Plomería'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit).first);
    await esperar(tester);
    final editor = find.byType(EditarCategoriaWidget);
    final nombre =
        find.descendant(of: editor, matching: find.byType(TextFormField)).first;
    await tester.enterText(nombre, 'Plomería actualizada');
    await tester.tap(find.text('Guardar edición'));
    await esperar(tester);

    expect(categoriaEditada, 'Plomería actualizada');
    expect(editor, findsNothing);
    expect(tester.state(listado), same(pantalla));
    expect(find.text('Plomería actualizada'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  for (final caso in {...casos, ...cierresSimples}.entries) {
    testWidgets('${caso.key}: cierre fijo y accesible al desplazar',
        (tester) async {
      final esInformacionProveedor = caso.key == 'información proveedor';
      tester.view.physicalSize = esInformacionProveedor
          ? const Size(1600, 900)
          : const Size(1000, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final image = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawColor(Colors.white, BlendMode.src);
        return recorder.endRecording().toImage(1, 1);
      });
      for (final url in [
        'https://imagenes.test/modal.png',
        if (esInformacionProveedor) 'https://imagenes.test/proveedor.png',
        'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
        'https://storage.googleapis.com/flutterflow-io-6f20.appspot.com/projects/hulp-web-92cm9v/assets/g9fip9i3wzih/plomeria.png'
      ]) {
        PaintingBinding.instance.imageCache.putIfAbsent(
            NetworkImage(url),
            () => OneFrameImageStreamCompleter(
                Future.value(ImageInfo(image: image!.clone()))));
      }
      image!.dispose();
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: FFAppState(),
        child: MaterialApp(
            home: Scaffold(
                body: Builder(
                    builder: (context) => TextButton(
                          onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => Dialog(
                                  insetPadding: EdgeInsets.zero,
                                  backgroundColor: Colors.transparent,
                                  child: caso.value)),
                          child: const Text('Abrir'),
                        )))),
      ));
      await tester.tap(find.text('Abrir'));
      await esperar(tester);
      final cierre = find.byTooltip('Cerrar').first;
      final detalleConTabs = caso.key == 'detalle solicitud';
      if (esInformacionProveedor) {
        expect(tester.takeException(), isNull);
        final foto = find.byWidgetPredicate(
          (widget) =>
              widget is RawImage &&
              widget.image != null &&
              widget.fit == BoxFit.cover,
        );
        expect(foto, findsOneWidget);
        final perfil = tester
            .getRect(find.byKey(const ValueKey('fondo-perfil-proveedor')));
        final detalle = tester
            .getRect(find.byKey(const ValueKey('detalle-superior-proveedor')));
        expect(perfil.top, closeTo(detalle.top, 0.01));
        expect(perfil.bottom, closeTo(detalle.bottom, 0.01));
        expect(perfil.right, lessThan(detalle.left));
        expect(find.text('Servicios ofrecidos'), findsOneWidget);
        expect(find.text('Servicio ofrecido QA'), findsOneWidget);
        final servicio1 = tester.getCenter(find.text('Servicio ofrecido QA'));
        final servicio2 = tester.getCenter(find.text('Servicio QA 2'));
        final servicio3 = tester.getCenter(find.text('Servicio QA 3'));
        expect(servicio2.dy, closeTo(servicio1.dy, 0.01));
        expect(servicio2.dx, greaterThan(servicio1.dx));
        expect(servicio3.dy, closeTo(servicio1.dy, 0.01));
        expect(servicio3.dx, greaterThan(servicio2.dx));
        expect(find.text('https://instagram.com/hulp.qa'), findsOneWidget);
        expect(find.text('https://facebook.com/hulp.qa'), findsOneWidget);
        expect(find.text('Certificación QA de prueba · Entidad QA'),
            findsOneWidget);
        expect(find.textContaining('Términos y condiciones'), findsOneWidget);
        expect(find.textContaining('20/12/2026 09:38'), findsOneWidget);
        expect(find.byType(ModalConEncabezadoFijo), findsOneWidget);
        tester.view.physicalSize = const Size(800, 600);
        await tester.pump();
        expect(
            find.byKey(const ValueKey('fondo-perfil-proveedor')), findsNothing);
        expect(find.text('Datos bancarios'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        return;
      }
      if (!cierresSimples.containsKey(caso.key) && !detalleConTabs) {
        expect(find.byType(ModalConEncabezadoFijo), findsOneWidget);
      }
      expect(
          find.ancestor(
              of: cierre, matching: find.byType(SingleChildScrollView)),
          findsNothing);
      final rect = tester.getRect(cierre);
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));
      if (!cierresSimples.containsKey(caso.key) && !detalleConTabs) {
        final scroll = find
            .descendant(
                of: find.byType(ModalConEncabezadoFijo),
                matching: find.byType(SingleChildScrollView))
            .first;
        expect(tester.getRect(scroll).top, greaterThanOrEqualTo(rect.bottom));
        await tester.drag(scroll, const Offset(0, -400));
        await tester.pump();
        expect(tester.getRect(cierre), rect);
      }
      await tester.tapAt(Offset(rect.right - 2, rect.center.dy));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ModalConEncabezadoFijo), findsNothing);
      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  }

  for (final (formaPago, metodo, pagado, mensaje) in [
    ('app', 'sin_registrar', false, 'Sin método de pago registrado'),
    ('app', 'sin_predeterminado', false, 'Sin método de pago predeterminado'),
    ('app', 'disponible', false, 'Pendiente de cobro'),
    ('app', null, true, 'Pago registrado'),
    ('directo', null, false, 'Pago directo'),
  ]) {
    testWidgets('finalización muestra $mensaje y centra las acciones',
        (tester) async {
      resumenFinalizacion.addAll({
        'forma_pago': formaPago,
        'metodo_pago': metodo,
        'pagado': pagado,
      });
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: FinalizarServicio2Widget(servicioId: 'solicitud-1'),
        ),
      ));
      await esperar(tester);
      final sinCobrar =
          find.widgetWithText(OutlinedButton, 'Finalizar sin cobrar');
      final cobrar = find.widgetWithText(FilledButton, 'Finalizar y cobrar');
      expect(find.text(mensaje), findsOneWidget);
      expect(find.text(r'$10.500 COP'), findsOneWidget);
      expect(
          tester.widget<FilledButton>(cobrar).enabled, metodo == 'disponible');
      expect(tester.getCenter(sinCobrar).dy, tester.getCenter(cobrar).dy);
      final anchoAcciones =
          tester.getRect(sinCobrar).expandToInclude(tester.getRect(cobrar));
      expect(anchoAcciones.center.dx,
          closeTo(tester.getCenter(find.text('Finalizar servicio')).dx, 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('cerrar sin cobrar requiere confirmación para un pago por la app',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
      builder: (context) => TextButton(
        onPressed: () => showDialog<bool>(
          context: context,
          builder: (_) => const Dialog(
            child: FinalizarServicio2Widget(servicioId: 'solicitud-1'),
          ),
        ),
        child: const Text('Abrir'),
      ),
    ))));
    await tester.tap(find.text('Abrir'));
    await esperar(tester);
    final sinCobrar =
        find.widgetWithText(OutlinedButton, 'Finalizar sin cobrar');
    await tester.tap(sinCobrar);
    await esperar(tester);
    expect(
        find.text(
            'El servicio quedará finalizado y el pago seguirá pendiente.'),
        findsOneWidget);
    await tester.tap(find.text('Volver'));
    await esperar(tester);
    expect(cierres, 0);
    await tester.tap(sinCobrar);
    await esperar(tester);
    await tester.tap(find.text('Confirmar'));
    await esperar(tester);
    expect(cierres, 1);
    expect(find.byType(FinalizarServicio2Widget), findsNothing);
  });

  for (final ancho in [320.0, 1000.0]) {
    testWidgets('aviso al proveedor anterior mantiene las acciones a $ancho px',
        (tester) async {
      tester.view.physicalSize = Size(ancho, 460);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AvisoProveedorAnteriorDialog(
                  nombre: 'Proveedor de prueba',
                  telefono: ancho == 320 ? null : '3001234567',
                ),
              ),
              child: const Text('Abrir aviso'),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Abrir aviso'));
      await esperar(tester);
      expect(find.text('Avisar al proveedor anterior'), findsOneWidget);
      expect(find.widgetWithText(SelectableText, 'Proveedor de prueba'),
          findsOneWidget);
      expect(
          find.widgetWithText(SelectableText,
              ancho == 320 ? 'Sin teléfono registrado' : '3001234567'),
          findsOneWidget);
      final cerrar = find.byTooltip('Cerrar');
      final entendido = find.widgetWithText(FilledButton, 'Entendido');
      final rectCerrar = tester.getRect(cerrar);
      final rectEntendido = tester.getRect(entendido);
      final cuerpo = find.descendant(
        of: find.byType(ModalConEncabezadoFijo),
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(cuerpo, const Offset(0, -260));
      await tester.pumpAndSettle();
      expect(tester.getRect(cerrar), rectCerrar);
      expect(tester.getRect(entendido), rectEntendido);
      await tester.tap(ancho == 320 ? cerrar : entendido);
      await tester.pumpAndSettle();
      expect(find.byType(AvisoProveedorAnteriorDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'título largo con texto ampliado mantiene el cierre en pantalla estrecha',
      (tester) async {
    tester.view.physicalSize = const Size(320, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
      child: ModalConEncabezadoFijo(
        encabezado: const EncabezadoModal(
            titulo: Text('Aceptar inscripción de proveedores',
                textAlign: TextAlign.center)),
        cuerpo: Column(
            children: List.generate(
                30, (i) => SizedBox(height: 48, child: Text('Campo $i')))),
      ),
    ))));
    await tester.pump();
    final cierre = find.byTooltip('Cerrar');
    final rect = tester.getRect(cierre);
    expect(rect.right, lessThanOrEqualTo(320));
    expect(rect.top, greaterThanOrEqualTo(0));
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(tester.getRect(cierre), rect);
    expect(tester.takeException(), isNull);
  });
}
