import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_fonts/src/google_fonts_base.dart' as fonts;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hulp_admin/app_state.dart';
import 'package:hulp_admin/backend/marcadores_solicitud.dart';
import 'package:hulp_admin/backend/supabase/supabase.dart'
    show VwSolicitudesServiciosCompletaRow;
import 'package:hulp_admin/environment_values.dart';
import 'package:hulp_admin/components/selector_ubicacion_widget.dart';
import 'package:hulp_admin/flutter_flow/flutter_flow_data_table.dart';
import 'package:hulp_admin/flutter_flow/flutter_flow_widgets.dart';
import 'package:hulp_admin/flutter_flow/ubicacion_helpers.dart';
import 'package:hulp_admin/components/crear_solicitud_widget.dart';
import 'package:hulp_admin/components/searchable_dropdown_widget.dart';
import 'package:hulp_admin/components/fecha_hora_solicitud_widget.dart';
import 'package:hulp_admin/components/detalle_solicitud_widget.dart';
import 'package:hulp_admin/components/detalle_solicitud_datos_widget.dart';
import 'package:hulp_admin/components/edicion_solicitud_widget.dart';
import 'package:hulp_admin/components/editar_cliente_modal.dart';
import 'package:hulp_admin/components/finalizar_servicio2_widget.dart';
import 'package:hulp_admin/components/solicitud_finanzas_form.dart';
import 'package:hulp_admin/components/hulp_date_range_picker_widget.dart';
import 'package:hulp_admin/components/solicitud_status_badge_widget.dart';
import 'package:hulp_admin/components/dropdown_solicitud_estado_widget.dart';
import 'package:hulp_admin/components/solicitud_facturacion_widgets.dart';
import 'package:hulp_admin/web/solicitudes/solicitudes_data_table.dart';
import 'package:hulp_admin/web/solicitudes/solicitudes_filter_bar.dart';
import 'package:hulp_admin/web/solicitudes/solicitudes_widget.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const _solicitud = {
  'solicitud_id': 'solicitud-1',
  'ticket': 1234,
  'estado_solicitud': 'entrantes',
  'estado_pago': 'pendiente',
  'categoria_nombre': 'Plomería y mantenimiento especializado',
  'servicio_nombre': 'Servicio de mantenimiento',
  'cliente_nombre_completo': 'Cliente con nombres y apellidos largos',
  'solicitud_ciudad': 'Bogotá',
  'ubicacion': 'Calle 123, apartamento 456, torre 7',
  'notas_cliente': 'Nota del cliente',
  'precio_solicitud': 100000.0,
  'precio_total': 100000.0,
  'fecha': '2026-10-26',
  'hora': '10:00:00',
};

const _direccionHistorica =
    'Palmira\nCalle 12 # 34-56\nTorre 3, apartamento 402';

// Realtime stays disconnected; the HTTP fixture supplies the initial stream data.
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

class _FuentesPrueba implements AssetManifest {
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
  var fallarSolicitudes = false;
  Map<String, dynamic>? respuestaChat;
  var variosProfesionalesChat = false;
  Map<String, dynamic>? loteDelChat;
  Map<String, Object?>? datosFacturacion;
  Map<String, dynamic>? perfilFe;
  var leerPerfilActualEnSolicitud = false;
  List<Map<String, Object?>>? solicitudesParaBusqueda;
  var consultasDelBuscador = 0;
  final consultasAgenda = <Map>[];
  Map<String, dynamic>? operacionMarcador;
  Map<String, dynamic>? estadoMarcador;
  var usarMapa = false;
  var solicitudVersionada = false;
  var datosFinanzasDetalle = false;
  var fallarHistorial = false;
  var peticionesHistorial = 0;
  var usarHistorialCliente = false;
  var proveedorHistoricoDisponible = true;
  var servicioHistoricoDisponible = true;
  String? tipoAsignacionHistorica = 'directa';
  double precioServicioHistorico = 15000;
  var permitirCambioEstado = false;
  var fallarActivacion = false;
  var peticionesActivacion = 0;
  String? ultimaAccionAdmin;
  var probarCierreSinProveedor = false;
  Map<String, Object?>? resumenCierre;
  Map<String, dynamic>? operacionCierre;
  String? ciudadCierre;
  var consultasElegibilidadCierre = 0;
  String? estadoGuardado;
  double? precioBaseSolicitud = 100000;
  String? textoCopiado;
  var fallaPortapapeles = false;
  late ByteData fontBytes;
  setUpAll(() async {
    final config =
        jsonDecode(await File('.dart_tool/package_config.json').readAsString())
            as Map;
    final flutter = (config['packages'] as List)
        .firstWhere((package) => package['name'] == 'flutter') as Map;
    final root = Uri.parse('${flutter['rootUri']}/');
    fontBytes = ByteData.sublistView(
        await File.fromUri(root.resolve('../flutter_tools/static/Ahem.ttf'))
            .readAsBytes());
    GoogleFonts.config.allowRuntimeFetching = false;
    fonts.assetManifest = _FuentesPrueba();
    SharedPreferences.setMockInitialValues({});
    await FFAppState().initializePersistedState();
    await Supabase.initialize(
      url: 'https://solicitudes.test',
      anonKey: 'test-key',
      debug: false,
      httpClient: MockClient((request) async {
        if (respuestaChat != null) {
          final recurso = request.url.pathSegments.last;
          if (recurso == 'extraer-solicitud-texto') {
            expect(request.method.toUpperCase(), 'POST');
            expect(loteDelChat, isNull);
            return http.Response(jsonEncode(respuestaChat), 200,
                headers: {'content-type': 'application/json'});
          }
          if (recurso == 'solicitudes-finanzas' &&
              request.method.toUpperCase() == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            if (body['accion'] == 'preview') {
              final precio = body['entradas']['precio'];
              return http.Response(jsonEncode({'total_cliente': precio}), 200,
                  headers: {'content-type': 'application/json'});
            }
            if (body['accion'] == 'proveedores_sprint4') {
              expect(body['servicio_id'], 'tuberias');
              expect(body['ciudad_id'], 'ciudad-1');
              return http.Response(jsonEncode([
                {'id': 'proveedor-1'},
                if (variosProfesionalesChat) ...[
                  {'id': 'proveedor-2'},
                  {'id': 'proveedor-sin-historial'},
                ],
              ]), 200,
                  headers: {'content-type': 'application/json'});
            }
            if (body['accion'] == 'crear_lote_admin') {
              loteDelChat = body;
              return http.Response('{"message":"Prueba de borrador"}', 422,
                  headers: {'content-type': 'application/json'});
            }
          }
          final datosChat = switch (recurso) {
            'buscar_clientes_solicitud_admin_v2' => [
                {
                  'id': 'cliente-1',
                  'nombre_completo': 'Cliente',
                  'telefono': '3005550000',
                },
              ],
            'ciudades' => [
                {'id': 'ciudad-1', 'nombre': 'Bogotá D.C.', 'activo': true},
              ],
            'solicitud_cruces_admin_v1' => [
                {
                  'inicio': '2027-01-02T22:00:00Z',
                  'fin': '2027-01-02T23:00:00Z',
                  'duracion_desconocida': false,
                },
              ],
            'servicios' => [
                {'id': 'limpieza-4', 'nombre': 'Limpieza - Jornada de 4 horas',
                  'estado': 'activo', 'tiempo': '4 horas', 'precio': 40000},
                {'id': 'limpieza-8', 'nombre': 'Limpieza - Jornada de 8 horas',
                  'estado': 'activo', 'tiempo': '8 horas', 'precio': 80000},
                {'id': 'post-obra', 'nombre': 'Limpieza Post-Obra',
                  'estado': 'activo', 'tiempo': '4 horas', 'precio': 60000},
                {'id': 'tuberias', 'nombre': 'Limpieza tuberías - 4horas',
                  'estado': 'activo', 'tiempo': '2 Hrs', 'precio': 42000},
              ],
            'vw_solicitudes_servicios_completa' => [
                {..._solicitud, 'estado_solicitud': 'finalizadas',
                  'profesional_id': 'proveedor-1'},
                if (variosProfesionalesChat)
                  {..._solicitud, 'estado_solicitud': 'finalizadas',
                    'profesional_id': 'proveedor-2'},
              ],
            'vw_profesionales_completo' => [
                {'profesional_id': 'proveedor-1', 'nombres': 'Proveedor',
                  'apellidos': 'Test', 'nombre_completo': 'Proveedor Test'},
                if (variosProfesionalesChat) ...[
                  {'profesional_id': 'proveedor-2', 'nombres': 'Proveedor',
                    'apellidos': 'Test 2', 'nombre_completo': 'Proveedor Test 2'},
                  {'profesional_id': 'proveedor-sin-historial',
                    'nombres': 'Proveedor', 'apellidos': 'Test 3'},
                ],
              ],
            _ => null,
          };
          if (datosChat != null) {
            return http.Response(jsonEncode(datosChat), 200,
                request: request,
                headers: {'content-type': 'application/json'});
          }
        }
        if (request.url.path.endsWith('/functions/v1/solicitudes-finanzas')) {
          expect(request.method.toUpperCase(), 'POST');
          final accion = jsonDecode(request.body)['accion'];
          if (accion == 'agenda_aceptaciones_admin') {
            return http.Response('{}', 200, headers: {'content-type': 'application/json'});
          }
          if (accion == 'agenda_dia_admin') {
            final consulta = jsonDecode(request.body) as Map;
            consultasAgenda.add(consulta);
            final continuacion = consulta['cursor'] != null;
            return http.Response(jsonEncode({
              'ahora': DateTime.now().toUtc().toIso8601String(),
              'filas': [
                {
                  ..._solicitud,
                  'solicitud_id': continuacion ? 'agenda-2' : 'agenda-1',
                  'cliente_nombre_completo': continuacion ? 'Cliente finalizado' : 'Cliente pendiente',
                  'estado_solicitud': continuacion ? 'finalizadas' : 'entrantes',
                  'agendada_en': '2026-12-01T13:00:00Z',
                  'marcadores': {'version': 1, if (!continuacion) 'revision_activa': true},
                  'pasos': {
                    if (continuacion) 'termine': {'hora': '2026-12-01T15:00:00Z'},
                  },
                }
              ],
              'siguiente': continuacion ? null : {'hora': '08:00:00', 'ticket': 1234, 'id': 'agenda-1'},
              'ciudades': [{'id': 'ciudad-1', 'nombre': 'Cali'}],
              'proveedores': [],
            }), 200, headers: {'content-type': 'application/json'});
          }
          if (accion == 'marcador_operativo') {
            operacionMarcador = jsonDecode(request.body) as Map<String, dynamic>;
            estadoMarcador = {
              ...?estadoMarcador,
              'solicitud_id': 'solicitud-1',
              if (operacionMarcador!['marcador'] == 'revision')
                'revision_activa': operacionMarcador!['activo']
              else
                'cambio_activo': operacionMarcador!['activo'],
              'version': (operacionMarcador!['version'] as int) + 1,
            };
            return http.Response(jsonEncode(estadoMarcador), 200,
                headers: {'content-type': 'application/json'});
          }
          if (accion == 'leer_fe_solicitud' && datosFacturacion != null) {
            final datos = leerPerfilActualEnSolicitud
                ? {...?perfilFe, 'facturada': false, 'perfil_actual': true}
                : datosFacturacion;
            return http.Response(jsonEncode(datos), 200,
                headers: {'content-type': 'application/json'});
          }
          if (perfilFe != null &&
              (accion == 'leer_perfil_fe' || accion == 'guardar_perfil_fe')) {
            final operacion = jsonDecode(request.body) as Map;
            expect(operacion['id'], 'cliente-1');
            if (accion == 'guardar_perfil_fe') {
              expect(operacion['revision'], perfilFe!['revision']);
              perfilFe = {
                ...operacion['datos'] as Map<String, dynamic>,
                'revision': (perfilFe!['revision'] as int) + 1,
              };
            }
            return http.Response(jsonEncode(perfilFe), 200,
                headers: {'content-type': 'application/json'});
          }
          if (accion == 'activar_admin' || accion == 'iniciar_admin') {
            expect(jsonDecode(request.body)['id'], 'solicitud-1');
            ultimaAccionAdmin = accion as String;
            peticionesActivacion++;
            return http.Response(
              fallarActivacion ? '{"message":"No se pudo activar"}' : 'true',
              fallarActivacion ? 409 : 200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (accion == 'resumen_finalizacion_admin' && resumenCierre != null) {
            return http.Response(jsonEncode(resumenCierre), 200,
                headers: {'content-type': 'application/json'});
          }
          if (accion == 'finalizar_admin' && resumenCierre != null) {
            operacionCierre = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response('false', 200,
                headers: {'content-type': 'application/json'});
          }
          if (accion == 'proveedores_sprint4' && probarCierreSinProveedor) {
            consultasElegibilidadCierre++;
            expect(jsonDecode(request.body), {
              'accion': 'proveedores_sprint4',
              'ciudad_id': 'ciudad-cierre',
              'servicio_id': 'servicio-cierre',
            });
            return http.Response('[{"id":"proveedor-elegible"}]', 200,
                headers: {'content-type': 'application/json'});
          }
          if (accion == 'proveedores_sprint4' && usarHistorialCliente) {
            return http.Response('[{"id":"proveedor-1","nombre":"Laura Méndez"}]',
                200, headers: {'content-type': 'application/json'});
          }
          if (accion == 'historial_admin') {
            expect(jsonDecode(request.body)['id'], 'solicitud-1');
            peticionesHistorial++;
            if (fallarHistorial) {
              return http.Response('{"message":"Historial no disponible"}', 503,
                  headers: {'content-type': 'application/json'});
            }
            return http.Response(
              jsonEncode({
                'creacion': {
                  'fecha': '2026-11-08T20:05:00Z',
                  'tipo': 'externo'
                },
                'eventos': [
                  {
                    'id': 'whatsapp:solicitud-1',
                    'accion': 'confirmar_whatsapp',
                    'fecha': '2026-11-08T20:10:00Z',
                    'autor': {'rol': 'administrador'},
                  },
                  {
                    'id': 'evento-admin',
                    'accion': 'finalizar_admin',
                    'fecha': '2026-11-09T06:00:00Z',
                    'autor': {'rol': 'administrador', 'nombre': 'Admin Test'},
                  },
                  {
                    'id': 'marcador-con-motivo',
                    'accion': 'marcador_revision_activado',
                    'fecha': '2026-11-09T06:04:00Z',
                    'autor': {'rol': 'administrador', 'nombre': 'Admin Test'},
                    'detalles': {'motivo': 'Seguimiento del turno'},
                  },
                  {
                    'id': 'marcador-sin-motivo',
                    'accion': 'marcador_cambio_activado',
                    'fecha': '2026-11-09T06:03:00Z',
                    'autor': {'rol': 'administrador', 'nombre': 'Admin Test'},
                    'detalles': {'motivo': null},
                  },
                  {
                    'id': 'evento-1',
                    'accion': 'aceptar',
                    'fecha': '2026-11-09T04:42:00Z',
                    'autor': {'rol': 'proveedor', 'nombre': 'Laura Méndez'},
                  },
                ],
                'revisiones': [
                  for (final (revision, precio) in [(1, 68900), (2, 120000)])
                    {
                      'revision': revision,
                      'fecha': '2026-11-09T05:24:00Z',
                      'entradas': {
                        'datos': {'precio_base': precio},
                        'items': [],
                      },
                      'resultados': {},
                      'motivo': 'Cotización tras visita técnica',
                    },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (accion == 'leer') {
            return http.Response(
                jsonEncode({
                  'solicitud': {
                    'finanzas_revision': 2,
                    'precio_base': datosFinanzasDetalle ? 10000 : 119900,
                    'precio': datosFinanzasDetalle ? 10000 : 109900,
                    'motivo_precio_pagado': '',
                    'adelanto_proveedor': datosFinanzasDetalle ? 2000 : 0,
                    'adelanto_motivo':
                        datosFinanzasDetalle ? 'Para su pasaje' : '',
                    'notas_cliente': 'Nota del cliente',
                    if (datosFinanzasDetalle) ...{
                      'materiales_total': 6000,
                      'pago_proveedor': 7200,
                      'saldo_transferir': 5200,
                      'comision_hulp_iva': 3332,
                      'comision_neta_hulp': 2800,
                      'iva_valor': 532,
                      'comision_efectiva': 28,
                      'ajuste_iva_valor': 532,
                      'wompi_valor': 826.6,
                      'total_cliente': 17358.6,
                      'aplica_wompi': true,
                      'aplica_ajuste_iva': true,
                      'requiere_fe': false,
                    },
                  },
                  'items': datosFinanzasDetalle
                      ? [
                          {
                            'descripcion': 'Cintas para grifos',
                            'tipo_item': 'material',
                            'cantidad': 2,
                            'precio_unitario': 1500,
                            'recibo_item_id': 'recibo-1',
                          },
                          {
                            'descripcion': 'Grifos para reemplazo',
                            'tipo_item': 'material',
                            'cantidad': 3,
                            'precio_unitario': 1000,
                          },
                        ]
                      : [],
                }),
                200,
                headers: {'content-type': 'application/json'});
          }
          expect(accion, 'preview');
          return http.Response(
              jsonEncode({
                'materiales_total': 0,
                'pago_proveedor': 86328,
                'saldo_transferir': 86328,
                'total_cliente': 119900,
              }),
              200,
              headers: {'content-type': 'application/json'});
        }
        if (request.url.path
            .endsWith('/rpc/buscar_clientes_solicitud_admin_v2')) {
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {'p_texto': ''});
          return http.Response(
            usarHistorialCliente
                ? '[{"id":"cliente-1","nombre_completo":"Cliente"}]'
                : '[]',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        if (permitirCambioEstado &&
            request.method == 'PATCH' &&
            request.url.path.endsWith('/solicitudes_servicio')) {
          expect(request.url.queryParameters['id'], 'eq.solicitud-1');
          estadoGuardado = jsonDecode(request.body)['estado'] as String;
          return http.Response('', 204, request: request);
        }
        expect(request.method,
            'GET'); // Rendering must never change payments or requests.
        if (fallarSolicitudes &&
            (request.url.path.endsWith('/solicitudes_servicio') ||
                request.url.path
                    .endsWith('/vw_solicitudes_servicios_completa'))) {
          return http.Response('{"message":"Servicio no disponible"}', 503,
              headers: {'content-type': 'application/json'});
        }
        final solicitud = {
          ..._solicitud,
          if (resumenCierre != null) ...{
            'id': 'solicitud-1',
            'forma_pago': resumenCierre!['forma_pago'],
            'profesional_id': 'proveedor-1',
          },
          if (estadoGuardado != null) 'estado_solicitud': estadoGuardado,
          'precio_base': precioBaseSolicitud,
          if (solicitudVersionada) 'finanzas_version': 1,
        };
        if (probarCierreSinProveedor) {
          final datos = switch (request.url.pathSegments.last) {
            'solicitudes_servicio' => [
                {
                  'id': 'solicitud-1',
                  'servicio_id': 'servicio-cierre',
                  'ciudad_id': ciudadCierre,
                },
              ],
            'vw_profesionales_completo' => [
                {
                  'profesional_id': 'proveedor-elegible',
                  'nombre_completo': 'Proveedor elegible',
                },
                {
                  'profesional_id': 'proveedor-otra-ciudad',
                  'nombre_completo': 'Proveedor de otra ciudad',
                },
              ],
            _ => [],
          };
          if (request.url.pathSegments.last == 'vw_profesionales_completo') {
            expect(request.url.queryParameters['servicio_id'],
                'eq.servicio-cierre');
            expect(request.url.queryParameters['estado'], 'eq.activo');
            expect(request.url.queryParameters['verificado'], 'eq.verificado');
          }
          return http.Response(jsonEncode(datos), 200,
              request: request, headers: {'content-type': 'application/json'});
        }
        if (usarHistorialCliente) {
          final List<Map<String, Object?>>? datos =
              switch (request.url.pathSegments.last) {
            'usuarios' => [
                {'id': 'cliente-1', 'nombres': 'Cliente', 'rol': 'usuario'},
              ],
            'servicios' => [
                if (servicioHistoricoDisponible)
                  {
                    'id': 'servicio-1',
                    'nombre': 'Limpieza de prueba',
                    'precio': precioServicioHistorico,
                  },
              ],
            'ciudades' => [
                {'id': 'ciudad-1', 'nombre': 'Palmira', 'activo': true},
                {'id': 'ciudad-2', 'nombre': 'Cali', 'activo': true},
              ],
            'vw_profesionales_completo' => [
                if (proveedorHistoricoDisponible)
                  {
                    'profesional_id': 'proveedor-1',
                    'nombre_completo': 'Laura Méndez',
                  },
              ],
            'vw_solicitudes_servicios_completa' => [
                {
                  ...solicitud,
                  'servicio_id': 'servicio-1',
                  'servicio_nombre': 'Limpieza de prueba',
                  'tipo_asignacion': tipoAsignacionHistorica,
                  'solicitud_ciudad': 'Palmira',
                  'hora': '14:35:00',
                  'ubicacion': servicioHistoricoDisponible
                      ? 'Calle 12 # 34-56'
                      : _direccionHistorica,
                  'latitud': 3.54,
                  'longitud': -76.30,
                  'profesional_id': 'proveedor-1',
                  'proveedor_nombre_completo': 'Laura Méndez',
                },
              ],
            _ => null,
          };
          if (datos != null) {
            return http.Response(jsonEncode(datos), 200,
                request: request,
                headers: {'content-type': 'application/json'});
          }
        }
        if (solicitudesParaBusqueda != null &&
            request.url.pathSegments.last == 'vw_solicitudes_servicios_completa') {
          consultasDelBuscador++;
          return http.Response(jsonEncode(solicitudesParaBusqueda), 200,
              request: request, headers: {'content-type': 'application/json'});
        }
        final Object data = switch (request.url.pathSegments.last) {
          'solicitud_marcadores' => [if (estadoMarcador != null) estadoMarcador],
          'solicitudes_servicio' when resumenCierre != null => [solicitud],
          'vw_solicitudes_servicios_completa' =>
            request.url.queryParameters['limit'] == '1' ? solicitud : [solicitud],
          'servicios' => [
              {'id': 'servicio-2', 'nombre': 'Servicio nuevo', 'precio': 42000},
            ],
          _ => [],
        };
        return http.Response(jsonEncode(data), 200,
            request: request, headers: {'content-type': 'application/json'});
      }),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  setUp(() {
    respuestaChat = null;
    variosProfesionalesChat = false;
    loteDelChat = null;
    operacionMarcador = null;
    estadoMarcador = null;
    Supabase.instance.client.realtime.conn = _CanalSinRed();
    textoCopiado = null;
    fallaPortapapeles = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          if (fallaPortapapeles) throw PlatformException(code: 'clipboard-test');
          textoCopiado = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    permitirCambioEstado = false;
    fallarActivacion = false;
    peticionesActivacion = 0;
    ultimaAccionAdmin = null;
    probarCierreSinProveedor = false;
    resumenCierre = null;
    operacionCierre = null;
    consultasElegibilidadCierre = 0;
    estadoGuardado = null;
    solicitudVersionada = false;
    datosFinanzasDetalle = false;
    precioBaseSolicitud = 100000;
    fallarSolicitudes = false;
    datosFacturacion = null;
    perfilFe = null;
    leerPerfilActualEnSolicitud = false;
    solicitudesParaBusqueda = null;
    consultasDelBuscador = 0;
    consultasAgenda.clear();
    fallarHistorial = false;
    peticionesHistorial = 0;
    usarHistorialCliente = false;
    proveedorHistoricoDisponible = true;
    servicioHistoricoDisponible = true;
    tipoAsignacionHistorica = 'directa';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) {
      final name = utf8.decode(message!.buffer.asUint8List());
      if (name == 'assets/environment_values/environment_test.json') {
        final configuration = jsonEncode({
          'supabaseUrl': 'https://solicitudes.test',
          'supabaseAnonKey': 'test-key',
          'googleMapsApiKey': usarMapa ? 'clave-ficticia' : '',
        });
        return Future.value(ByteData.sublistView(
            Uint8List.fromList(utf8.encode(configuration))));
      }
      if (name.startsWith('test_fonts/')) return Future.value(fontBytes);
      return messenger.delegate.send('flutter/assets', message);
    });
  });

  Future<void> completarPeticiones(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> verificarCopia(
      WidgetTester tester, Finder campo, String esperado) async {
    textoCopiado = null;
    await tester.ensureVisible(campo);
    final mensajero = ScaffoldMessenger.of(tester.element(campo));
    await tester.tap(campo);
    await tester.pumpAndSettle();
    expect(textoCopiado, esperado);
    expect(find.text('Copiado al portapapeles'), findsOneWidget);
    mensajero.hideCurrentSnackBar();
    await tester.pumpAndSettle();
  }

  Future<void> cargar(
      WidgetTester tester, Widget child, double width, double height,
      {double scale = 1, double keyboard = 0}) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    FFAppState().MenuAbierto = true;
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: child,
      ),
    ));
    await completarPeticiones(tester);
  }

  Future<void> abrirTabFinanzasDetalle(
    WidgetTester tester,
    double width,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await cargar(
      tester,
      const Scaffold(
        body: DetalleSolicitudWidget(solicitudId: 'solicitud-1'),
      ),
      width,
      950,
    );

    final tabFinanzas = find.widgetWithText(TextButton, 'Desglose financiero');
    await tester.ensureVisible(tabFinanzas);
    await tester.tap(tabFinanzas);
    await tester.pumpAndSettle();
  }

  testWidgets('el alta resume fechas y repetición con una sola hora común',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: const MaterialApp(
        home: Scaffold(body: CrearSolicitudWidget()),
      ),
    ));
    await completarPeticiones(tester);

    final calendario = find.byType(FechaHoraSolicitudWidget);
    Finder fecha(String dia) =>
        find.descendant(of: calendario, matching: find.text(dia));
    final siguiente = find.byTooltip('Mes siguiente');
    await tester.ensureVisible(siguiente);
    await tester.tap(siguiente);
    await tester.pumpAndSettle();
    await tester.tap(fecha('1'));
    await tester.pumpAndSettle();
    await tester.tap(fecha('2'));
    await tester.pumpAndSettle();

    final tabla = find.ancestor(
      of: find.text('Fecha'),
      matching: find.byType(Table),
    );
    expect(tester.widget<Table>(tabla).children, hasLength(3));
    final hora =
        find.descendant(of: calendario, matching: find.byType(TextField));
    await tester.ensureVisible(hora);
    await tester.enterText(hora, '8:00am');
    await tester.pumpAndSettle();
    expect(find.descendant(of: tabla, matching: find.text('8:00am')),
        findsNWidgets(2));

    final repetir = find.text('Repetir cada semana');
    await tester.ensureVisible(repetir);
    await tester.tap(repetir);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
    final seleccion = tester.widget<FechaHoraSolicitudWidget>(calendario);
    final base = seleccion.selectedDates.reduce((a, b) => a.isBefore(b) ? a : b);
    final ultimoDia = DateTime(base.year, base.month + 1, 0).day;
    expect(seleccion.generatedDates, {
      for (final dia in [8, 9, 15, 16, 22, 23, 29, 30])
        if (dia <= ultimoDia) DateTime(base.year, base.month, dia),
    });
    final filas = tester.widget<Table>(tabla).children.length;
    expect(filas, 3 + seleccion.generatedDates.length);
    expect(find.descendant(of: tabla, matching: find.text('8:00am')),
        findsNWidgets(filas - 1));

    final quitar = find.text('Quitar repetición');
    await tester.ensureVisible(quitar);
    await tester.tap(quitar);
    await tester.pumpAndSettle();
    expect(tester.widget<Table>(tabla).children, hasLength(3));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Crear con texto conserva correcciones y envía jornadas mixtas solo al guardar',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final hoy = DateTime.now();
    String dia(int offset) =>
        DateTime(hoy.year, hoy.month, hoy.day + offset).toIso8601String().split('T').first;
    Map<String, Object> dato(String valor) => {'valor': valor, 'linea': 1, 'revisar': false};
    respuestaChat = {
      'campos': {
        'telefono': dato('+57 300 555 0000'),
        'ciudad': {...dato('Bogotá'), 'revisar': true},
        'direccion': dato('Calle 12 # 34-56'),
        'servicio': dato('Limpieza'),
        'descripcion': dato('Limpieza general'),
      },
      'fechas': [
        for (final (offset, horas) in [(7, '4'), (8, '4'), (9, '7')])
          {'fecha': dia(offset), 'hora': '08:00',
            'servicio': offset == 7 ? 'Limpieza 4 horas' : 'Limpieza',
            'duracion': horas, 'linea': 1, 'revisar': false,
            'coincidencias_servicio': {
              'ids': ['post-obra', 'limpieza-4', 'limpieza-8'],
              'revisar': true,
            }},
      ],
      'conflicto': false,
    };
    await cargar(tester, const Scaffold(body: CrearSolicitudWidget()), 1200, 950);
    Finder campo(String texto) => find.byWidgetPredicate((w) =>
        w is TextField && w.decoration?.hintText == texto);
    final descripcion = campo('Describe la solicitud...');
    await tester.ensureVisible(descripcion);
    await tester.enterText(descripcion, 'Indicaciones verificadas por el equipo');
    final chat = campo('Pega aquí el chat de WhatsApp');
    await tester.ensureVisible(chat);
    await tester.enterText(chat, 'Necesito tres días de limpieza, dos de 4 horas y uno de 8 horas.');
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('3 servicios detectados en el chat'), findsNothing);
    final llenar = find.widgetWithText(FilledButton, 'Llenar');
    await tester.ensureVisible(llenar);
    await tester.tap(llenar);
    for (var i = 0; i < 8 && find.text('3 servicios detectados en el chat').evaluate().isEmpty; i++) {
      await completarPeticiones(tester);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('3 servicios detectados en el chat'), findsOneWidget,
        reason: tester.widgetList<Text>(find.byType(Text)).map((w) => w.data)
            .whereType<String>().where((s) => RegExp('chat|Claude|Leer|Falta|Limpieza', caseSensitive: false).hasMatch(s)).join(' | '));
    expect(find.text('Publicación'), findsOneWidget);
    expect(find.textContaining('Faltan más de 3 días: se publica sola el '),
        findsNWidgets(3));
    final resumen = find.text('3 servicios (ver arriba)');
    final servicioPendiente = find.text('Falta · Selecciona el servicio y la jornada.');
    expect(resumen, findsOneWidget);
    expect(servicioPendiente, findsOneWidget);
    final crear = find.text('Crear 3 solicitudes');
    await tester.ensureVisible(crear);
    await tester.tap(crear);
    await tester.pumpAndSettle();
    final aviso = find.widgetWithText(Dialog, 'Revisa la solicitud');
    expect(aviso, findsOneWidget);
    expect(
        find.descendant(
          of: aviso,
          matching: find.text(
              'Confirma o corrige los datos marcados antes de crear la solicitud.'),
        ),
        findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(loteDelChat, isNull);
    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();
    expect(aviso, findsNothing);
    expect(resumen, findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Completa el servicio para copiar'),
        matching: find.byWidgetPredicate(
          (w) => w is FilledButton && w.onPressed == null,
        ),
      ),
      findsOneWidget,
    );

    final ultimaFecha = (respuestaChat!['fechas'] as List).last as Map;
    ultimaFecha['duracion'] = '8';
    (respuestaChat!['campos'] as Map)['ciudad'] = dato('Bogotá');
    final volverALlenar = find.text('Volver a llenar');
    await tester.ensureVisible(volverALlenar);
    await tester.tap(volverALlenar);
    for (var i = 0; i < 8 && servicioPendiente.evaluate().isNotEmpty; i++) {
      await completarPeticiones(tester);
    }
    expect(resumen, findsOneWidget);
    expect(servicioPendiente, findsNothing);
    expect(find.text('Limpieza - Jornada de 4 horas'), findsNWidgets(2));
    expect(find.text('Limpieza - Jornada de 8 horas'), findsOneWidget);
    final mensajeLote = tester
        .widget<Text>(find.textContaining('Te confirmamos tus servicios con Hulp'))
        .data!;
    expect('🕒 Hora: 8:00 AM'.allMatches(mensajeLote), hasLength(1));
    expect('• '.allMatches(mensajeLote), hasLength(3));
    expect(find.textContaining('Respaldo por WhatsApp'), findsNothing);
    expect(find.text('Indicaciones verificadas por el equipo'), findsOneWidget);
    expect(loteDelChat, isNull);
    await tester.tap(find.text('Desglose financiero'));
    await completarPeticiones(tester);
    final pestanas = find.descendant(
        of: find.byType(TabBar), matching: find.byType(Tab));
    expect(pestanas, findsNWidgets(3));
    final desglose = find.byWidgetPredicate(
        (w) => w is SolicitudFinanzasForm && w.disposicionCrear && !w.soloLectura);
    final precioPagado = find.byKey(const ValueKey('finanzas-entrada-Precio pagado'));
    final motivo = find.byKey(const ValueKey('finanzas-entrada-Motivo del cambio'));
    expect(tester.widget<SolicitudFinanzasForm>(desglose).precioLista, 40000);
    expect(find.text('Total cliente'), findsOneWidget);

    await tester.tap(pestanas.at(2));
    await completarPeticiones(tester);
    expect(tester.widget<SolicitudFinanzasForm>(desglose).precioLista, 80000);
    expect(find.text(r'$80.000'), findsOneWidget);
    await tester.ensureVisible(precioPagado);
    await tester.enterText(precioPagado, '79000');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.ensureVisible(pestanas.at(1));
    await tester.tap(pestanas.at(1));
    await completarPeticiones(tester);
    expect(tester.widget<SolicitudFinanzasForm>(desglose).precioLista, 40000);

    await tester.tap(find.text('Crear 3 solicitudes'));
    await completarPeticiones(tester);
    expect(loteDelChat, isNull);
    expect(tester.widget<SolicitudFinanzasForm>(desglose).precioLista, 80000);
    expect(find.text('Indica el motivo del cambio de precio.'), findsOneWidget);
    await tester.ensureVisible(motivo);
    await tester.enterText(motivo, 'Tarifa acordada');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.tap(find.text('Crear 3 solicitudes'));
    for (var i = 0; i < 8 && loteDelChat == null; i++) {
      await completarPeticiones(tester);
    }
    expect(loteDelChat, isNotNull);
    final filas = loteDelChat!['ocurrencias'] as List;
    expect(filas.map((f) => f['servicio_id']), ['limpieza-4', 'limpieza-4', 'limpieza-8']);
    expect(filas.map((f) => f['entradas']['precio']), [40000, 40000, 79000]);
    expect(filas.last['entradas']['motivo_precio_pagado'], 'Tarifa acordada');
    expect(loteDelChat!['comunes']['descripcion'], 'Indicaciones verificadas por el equipo');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (servicio, mencionado, ambiguo) in [
    ('Limpieza de tuberías', 'Proveedor Test', false),
    ('Destapar los desagües', 'Proveedor Test', true),
    ('Limpieza de tuberías', 'Proveedor Test 2', false),
  ]) {
    testWidgets('Crear con texto propone $servicio y resuelve $mencionado (ambiguo: $ambiguo)',
        (tester) async {
      variosProfesionalesChat = ambiguo || mencionado == 'Proveedor Test 2';
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final dia = DateTime.now().add(const Duration(days: 7))
          .toIso8601String().split('T').first;
      Map<String, Object> dato(String valor) =>
          {'valor': valor, 'linea': 1, 'revisar': false};
      respuestaChat = {
        'campos': {
          'telefono': dato('+57 300 555 0000'),
          'ciudad': dato('Bogotá'),
          'direccion': dato('Calle 12 # 34-56'),
          'servicio': dato(servicio),
          'profesional': dato(mencionado),
        },
        'fechas': [
          {
            'fecha': dia,
            'hora': '17:30',
            'servicio': servicio,
            'coincidencias_servicio': {
              'ids': ['tuberias', 'id-fuera-del-catalogo'],
              'revisar': true,
            },
          }
        ],
        'misma_proveedora': true,
      };
      await cargar(
          tester, const Scaffold(body: CrearSolicitudWidget()), 1200, 950);
      final chat = find.byWidgetPredicate((w) =>
          w is TextField && w.decoration?.hintText == 'Pega aquí el chat de WhatsApp');
      await tester.ensureVisible(chat);
      await tester.enterText(chat, 'Necesito $servicio. Si puede ir $mencionado.');
      await tester.pump(const Duration(milliseconds: 450));
      final llenar = find.widgetWithText(FilledButton, 'Llenar');
      await tester.ensureVisible(llenar);
      await tester.tap(llenar);
      final opcion = find.widgetWithText(OutlinedButton, 'Limpieza tuberías - 4horas');
      for (var i = 0; i < 8 && opcion.evaluate().isEmpty; i++) {
        await completarPeticiones(tester);
      }
      expect(opcion, findsOneWidget);
      expect(find.textContaining('el nombre y la duración del catálogo difieren'),
          findsOneWidget);
      expect(find.text('Asignación abierta'), findsOneWidget);
      expect(find.text('La misma para los 1 días'), findsNothing);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.ensureVisible(opcion);
      await tester.tap(opcion);
      final pedirEleccion =
          find.text('Falta · Selecciona una coincidencia para asignar.');
      final directa = find.text('Asignación directa');
      final resultado = ambiguo ? pedirEleccion : directa;
      for (var i = 0; i < 8 && resultado.evaluate().isEmpty; i++) {
        await completarPeticiones(tester);
      }
      if (ambiguo) {
        expect(pedirEleccion, findsOneWidget);
        expect(
            find.byWidgetPredicate((w) =>
                w is SearchableDropdown &&
                w.hint == mencionado &&
                w.onChanged == null),
            findsOneWidget);
        expect(find.text('Asignación abierta'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, 'Proveedor Test'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, 'Proveedor Test 3'), findsNothing);
        final proveedor = find.widgetWithText(OutlinedButton, 'Proveedor Test 2');
        await tester.ensureVisible(proveedor);
        await tester.tap(proveedor);
      }
      await completarPeticiones(tester);
      expect(directa, findsOneWidget);
      expect(pedirEleccion, findsNothing);
      expect(find.text(ambiguo ? 'Proveedor Test 2' : mencionado), findsOneWidget);
      expect(opcion, findsNothing);
      if (!ambiguo && mencionado == 'Proveedor Test') {
        final aviso = find.textContaining('El profesional tiene un cruce de horario');
        for (var i = 0; i < 6 && aviso.evaluate().isEmpty; i++) {
          await completarPeticiones(tester);
        }
        expect(aviso, findsOneWidget);
        expect(find.textContaining('Puedes guardar la asignación.'), findsOneWidget);
        final respaldo = find.textContaining('Respaldo por WhatsApp');
        expect(find.textContaining('¿Lo aceptas?'), findsNothing);
        await tester.ensureVisible(respaldo);
        await tester.tap(respaldo);
        await tester.pump();
        final botones = find.text('Copiar mensaje');
        expect(botones, findsNWidgets(2));
        await tester.ensureVisible(botones.last);
        await tester.tap(botones.last);
        await tester.pump();
        expect(textoCopiado,
            tester.widget<Text>(find.textContaining('¿Lo aceptas?')).data);
        expect(textoCopiado, contains('🕒 Hora: 5:30 PM'));
        expect(textoCopiado, contains('📍 Dirección: Calle 12 # 34-56'));
        expect(find.text('Copiado al portapapeles'), findsOneWidget);
        expect(loteDelChat, isNull);
        final mensajeProveedor = textoCopiado;
        ScaffoldMessenger.of(tester.element(botones.first))
            .removeCurrentSnackBar();
        await tester.pumpAndSettle();
        fallaPortapapeles = true;
        await tester.ensureVisible(botones.first);
        await tester.tap(botones.first);
        await tester.pumpAndSettle();
        expect(textoCopiado, mensajeProveedor);
        expect(find.text('No se pudo copiar al portapapeles.'), findsOneWidget);
      }
      if (ambiguo) {
        await tester.tap(find.text('Limpiar todos los campos'));
        await completarPeticiones(tester);
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(chat).controller!.text, isEmpty);
        expect(find.text('Asignación abierta'), findsOneWidget);
        expect(find.text('Proveedor Test 2'), findsNothing);
        expect(find.text('Limpieza tuberías - 4horas'), findsNothing);
        expect(
            tester.widget<FechaHoraSolicitudWidget>(
                find.byType(FechaHoraSolicitudWidget)).selectedDates,
            isEmpty);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('el detalle muestra la descripción de la solicitud', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final solicitud = VwSolicitudesServiciosCompletaRow({
      ..._solicitud,
      'solicitud_descripcion': 'Reparar la tubería de la cocina',
      'servicio_descripcion': 'Descripción del catálogo',
    });
    await cargar(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: DetalleSolicitudDatosWidget(
            solicitud: solicitud,
            mostrarChat: false,
            onAlternarChat: () {},
          ),
        ),
      ),
      1200,
      900,
    );
    expect(find.text('Descripción'), findsOneWidget);
    expect(find.text('Reparar la tubería de la cocina'), findsOneWidget);
    expect(find.text('Descripción del catálogo'), findsNothing);
  });

  for (final versionada in [false, true]) {
    testWidgets(
        'editar conserva datos al cambiar pestañas; versión 1: $versionada',
        (tester) async {
      solicitudVersionada = versionada;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await cargar(
          tester,
          const Scaffold(
              body: EdicionSolicitudWidget(solicitudId: 'solicitud-1')),
          1200,
          950);
      final datos = find.widgetWithText(TextButton, 'Datos');
      final finanzas = find.widgetWithText(TextButton, 'Desglose financiero');
      final historial = find.widgetWithText(TextButton, 'Historial');
      final descripcion = find.byWidgetPredicate((w) =>
          w is TextField &&
          w.decoration?.hintText == 'Describe la solicitud...');
      await tester.ensureVisible(descripcion);
      await tester.enterText(descripcion, 'Descripción conservada');
      await tester.tap(finanzas);
      await tester.pumpAndSettle();
      expect(find.byType(FechaHoraSolicitudWidget), findsNothing);
      if (versionada) {
        final precio =
            find.byKey(const ValueKey('finanzas-entrada-Precio pagado'));
        expect(tester.widget<TextFormField>(precio).controller!.text, '109900',
            reason: tester
                .widgetList<Text>(find.byType(Text))
                .map((w) => w.data)
                .join(' | '));
        await tester.enterText(precio, '105000');
      } else {
        expect(find.text('Precios Adicionales'), findsOneWidget);
      }
      await tester.tap(historial);
      await completarPeticiones(tester);
      await tester.pumpAndSettle();
      expect(find.text('Actividad de la solicitud'), findsOneWidget);
      expect(find.text('Solicitud aceptada'), findsOneWidget);
      expect(find.text('Servicio finalizado'), findsOneWidget);
      expect(find.text('Web Admin · Admin Test'), findsNWidgets(3));
      expect(find.text('Precio lista actualizado'), findsOneWidget);
      expect(peticionesHistorial, 1);
      await tester.tap(datos);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(descripcion).controller!.text,
          'Descripción conservada');
      expect(find.text('Información actual de contacto'), findsOneWidget);
      await tester.ensureVisible(find.text('Información actual de contacto'));
      await tester.tap(find.text('Información actual de contacto'));
      await tester.pumpAndSettle();
      final contacto = find.ancestor(
        of: find.text('Información actual de contacto'),
        matching: find.byType(ExpansionTile),
      );
      await verificarCopia(
        tester,
        find.descendant(
          of: contacto,
          matching: find.text(_solicitud['cliente_nombre_completo'] as String),
        ),
        _solicitud['cliente_nombre_completo'] as String,
      );
      expect(
          find.byWidgetPredicate(
              (w) => w is SelectableText && w.data == 'Nota del cliente'),
          findsOneWidget);
      await tester.tap(finanzas);
      await tester.pumpAndSettle();
      if (versionada) {
        expect(
            tester
                .widget<TextFormField>(find
                    .byKey(const ValueKey('finanzas-entrada-Precio pagado')))
                .controller!
                .text,
            '105000');
      }
      final guardar = find.widgetWithText(FFButtonWidget, 'Guardar cambios');
      expect(
          find.ancestor(
              of: guardar, matching: find.byType(SingleChildScrollView)),
          findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  testWidgets(
      'detalles carga Historial al abrir, reintenta y filtra en memoria',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    fallarHistorial = true;
    await cargar(
      tester,
      const Scaffold(body: DetalleSolicitudWidget(solicitudId: 'solicitud-1')),
      1200,
      540,
    );
    expect(peticionesHistorial, 0);
    await tester.tap(find.text('Historial'));
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    expect(find.text('No se pudo cargar el historial.'), findsOneWidget);

    fallarHistorial = false;
    await tester.tap(find.text('Reintentar'));
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    expect(find.text('9 de noviembre de 2026'), findsOneWidget);
    expect(find.text('Revisión activada'), findsOneWidget);
    expect(find.text('Motivo: Seguimiento del turno'), findsOneWidget);
    expect(find.text('Cambio activado'), findsOneWidget);
    expect(find.text('Motivo: null'), findsNothing);
    expect(find.text('Cerrar').hitTestable(), findsOneWidget);
    final desplazamientoHistorial = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('11:42 p. m.'),
      100,
      scrollable: desplazamientoHistorial,
    );
    expect(find.text('8 de noviembre de 2026'), findsOneWidget);
    expect(find.text('App de proveedora · Laura Méndez'), findsOneWidget);
    expect(find.text('Cerrar').hitTestable(), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('3:10 p. m.'),
      100,
      scrollable: desplazamientoHistorial,
    );
    expect(find.text('Confirmada por WhatsApp'), findsOneWidget);

    await tester.tap(find.text('Cambios'));
    await tester.pumpAndSettle();
    expect(find.text('Solicitud aceptada'), findsNothing);
    expect(find.text('Confirmada por WhatsApp'), findsNothing);
    expect(find.text('Precio lista actualizado'), findsOneWidget);
    expect(find.text('\$68.900 → \$120.000'), findsOneWidget);

    await tester.tap(find.text('Operación'));
    await tester.pumpAndSettle();
    expect(find.text('Precio lista actualizado'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Solicitud creada'),
      100,
      scrollable: desplazamientoHistorial,
    );
    expect(find.text('Solicitud creada'), findsOneWidget);
    expect(find.text('Confirmada por WhatsApp'), findsOneWidget);
    expect(peticionesHistorial, 2);
  });

  testWidgets('En camino llama al backend y conserva el menú si falla',
      (tester) async {
    fallarActivacion = true;
    var guardados = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DropdownSolicitudEstadoWidget(
          estadoActual: 'aceptadas',
          index: 0,
          solicitudId: 'solicitud-1',
          actionnavegacion: () async {
            guardados++;
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final enCamino = find.text('En camino');
    expect(enCamino, findsOneWidget);
    await tester.tap(enCamino);
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    expect(peticionesActivacion, 1);
    expect(guardados, 0);
    expect(
      find.text('No se pudo marcar la solicitud como En camino.'),
      findsOneWidget,
    );

    fallarActivacion = false;
    await tester.tap(enCamino);
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    expect(peticionesActivacion, 2);
    expect(ultimaAccionAdmin, 'activar_admin');
    expect(guardados, 1);
  });

  for (final estado in ['entrantes', 'aceptadas', 'en camino']) {
    testWidgets('En curso llama al backend desde $estado', (tester) async {
      var guardados = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: DropdownSolicitudEstadoWidget(
            estadoActual: estado,
            index: 0,
            solicitudId: 'solicitud-1',
            actionnavegacion: () async {
              guardados++;
            },
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('En curso'));
      await completarPeticiones(tester);
      await tester.pumpAndSettle();
      expect(ultimaAccionAdmin, 'iniciar_admin');
      expect(peticionesActivacion, 1);
      expect(guardados, 1);
    });
  }

  testWidgets('selector separa estado plegable del scroll al reconstruirse',
      (tester) async {
    usarMapa = true;
    rootBundle.evict('assets/environment_values/environment_test.json');
    await tester.runAsync(() => FFDevEnvironmentValues().initialize());
    addTearDown(() async {
      usarMapa = false;
      rootBundle.evict('assets/environment_values/environment_test.json');
      await tester.runAsync(() => FFDevEnvironmentValues().initialize());
    });
    final bucket = PageStorageBucket();
    Future<void> montarSelector(int revision) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: PageStorage(
        bucket: bucket,
        child: SingleChildScrollView(
          key: const PageStorageKey('crear-solicitud-datos'),
          child: Builder(builder: (context) {
            // Valor que guarda el scroll, nunca un estado abierto/cerrado.
            bucket.writeState(context, 0.0);
            return SelectorUbicacionWidget(
              key: ValueKey('direccion_$revision'),
              onCambio: (_) {},
            );
          }),
        ),
      ))));
      await tester.pumpAndSettle();
    }

    await montarSelector(0);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('O pegar un enlace de Maps o unas coordenadas'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pegar'), findsOneWidget);
    await montarSelector(1);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('O pegar un enlace de Maps o unas coordenadas'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('crear mantiene Profesional visible y alineado al cambiar el tipo',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    usarHistorialCliente = true;
    precioServicioHistorico = 0;
    addTearDown(() {
      usarHistorialCliente = false;
      precioServicioHistorico = 15000;
    });
    await cargar(
        tester, const Scaffold(body: CrearSolicitudWidget()), 1200, 950);

    final tipo = find.byType(DropdownButton<String>);
    expect(tester.widget<DropdownButton<String>>(tipo).value, 'abierta');
    final servicio = find.text('Servicio *');
    final ciudad = find.text('Ciudad *');
    final posicionServicio = tester.getTopLeft(servicio);
    final posicionCiudad = tester.getTopLeft(ciudad);
    Finder profesional(String hint) => find.byWidgetPredicate(
        (widget) => widget is SearchableDropdown && widget.hint == hint);

    Future<void> elegir(String texto) async {
      await tester.tap(tipo);
      await tester.pumpAndSettle();
      expect(find.text('Guardar sin asignar'), findsNothing);
      await tester.tap(find.text(texto).last);
      await tester.pumpAndSettle();
    }

    final proveedorVacio = profesional('Seleccionar profesional...');
    expect(tester.widget<SearchableDropdown>(proveedorVacio).onChanged, isNull);
    await elegir('Asignación directa');
    expect(find.text('Profesional *'), findsOneWidget);
    expect(
      tester.widget<SearchableDropdown>(
        profesional('Selecciona servicio y ciudad'),
      ).onChanged,
      isNull,
    );
    expect(tester.getTopLeft(servicio), posicionServicio);
    expect(tester.getTopLeft(ciudad), posicionCiudad);

    await tester.tap(find.text('Seleccione el servicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limpieza de prueba'));
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seleccione la ciudad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Palmira'));
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    expect(tester.widget<SearchableDropdown>(proveedorVacio).onChanged, isNotNull);
    await tester.tap(proveedorVacio);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laura Méndez'));
    await tester.pumpAndSettle();
    expect(find.text('Laura Méndez'), findsOneWidget);

    await elegir('Asignación abierta');
    expect(find.text('Profesional'), findsOneWidget);
    expect(tester.widget<SearchableDropdown>(proveedorVacio).onChanged, isNull);
    expect(find.text('Laura Méndez'), findsNothing);
    expect(tester.getTopLeft(servicio), posicionServicio);
    expect(tester.getTopLeft(ciudad), posicionCiudad);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('crear conserva datos y finanzas al cambiar de pestaña',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await cargar(
        tester, const Scaffold(body: CrearSolicitudWidget()), 1200, 950);
    final datos = find.widgetWithText(TextButton, 'Datos');
    final finanzas = find.widgetWithText(TextButton, 'Desglose financiero');
    final historial = find.widgetWithText(TextButton, 'Historial');
    expect(tester.widget<TextButton>(historial).onPressed, isNull);
    final descripcion = find.byWidgetPredicate((w) =>
        w is TextField && w.decoration?.hintText == 'Describe la solicitud...');
    await tester.ensureVisible(descripcion);
    await tester.enterText(descripcion, 'Conservar esta descripción');
    await tester.tap(finanzas);
    await tester.pumpAndSettle();
    expect(find.byType(FechaHoraSolicitudWidget), findsNothing);
    final precio = find.byKey(const ValueKey('finanzas-entrada-Precio pagado'));
    await tester.enterText(precio, '109900');
    await tester.tap(datos);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(descripcion).controller!.text,
        'Conservar esta descripción');
    expect(find.byType(FechaHoraSolicitudWidget), findsOneWidget);
    await tester.tap(finanzas);
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(precio).controller!.text, '109900');
    final guardar = find.widgetWithText(FFButtonWidget, 'Crear solicitud');
    expect(
        find.ancestor(
            of: guardar, matching: find.byType(SingleChildScrollView)),
        findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  for (final conservarHoraManual in [false, true]) {
    testWidgets(
        'Usar solicitud aplica el historial desde un modal protegido (hora manual: $conservarHoraManual)',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      usarHistorialCliente = true;
      proveedorHistoricoDisponible = !conservarHoraManual;
      tipoAsignacionHistorica = conservarHoraManual ? null : 'abierta';
      await cargar(
          tester, const Scaffold(body: CrearSolicitudWidget()), 1200, 950);
      if (conservarHoraManual) {
        final campoHora = find.descendant(
          of: find.byType(FechaHoraSolicitudWidget),
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(campoHora);
        await tester.enterText(campoHora, '9:20am');
      }
      final buscador = find.byKey(const ValueKey('abrir_buscador_clientes'));
      await tester.ensureVisible(buscador);
      await tester.tap(buscador);
      await completarPeticiones(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cliente_cliente-1')));
      await completarPeticiones(tester);
      await tester.pumpAndSettle();

      expect(find.text('Historial de solicitudes'), findsOneWidget);
      for (final texto in [
        'Hora',
        'Dirección',
        'Proveedor',
        '14:35',
        'Calle 12 # 34-56',
        'Laura Méndez',
      ]) {
        expect(
            find.descendant(
                of: find.byType(Dialog), matching: find.text(texto)),
            findsOneWidget);
      }
      expect(
        find.descendant(
          of: find.byType(PointerInterceptor),
          matching: find.byType(ModalBarrier),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Limpieza de prueba'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Usar solicitud'));
      await completarPeticiones(tester);
      await tester.pumpAndSettle();

      expect(find.text('Historial de solicitudes'), findsNothing);
      expect(find.byType(PointerInterceptor), findsNothing);
      expect(find.text('Limpieza de prueba'), findsOneWidget);
      expect(find.text('Palmira'), findsOneWidget);
      expect(tester.widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>)).value, 'directa');
      expect(
          find.text(conservarHoraManual
              ? 'No hay profesionales disponibles'
              : 'Laura Méndez'),
          findsOneWidget);
      expect(find.text('Calle 12 # 34-56'), findsOneWidget);
      expect(
          find.text(conservarHoraManual ? '9:20am' : '2:35pm'), findsOneWidget);
      final fechaHora = tester.widget<FechaHoraSolicitudWidget>(
          find.byType(FechaHoraSolicitudWidget));
      expect(fechaHora.initialDate, isNull);
      expect(
          tester
              .widget<SelectorUbicacionWidget>(
                  find.byType(SelectorUbicacionWidget))
              .coordenadasIniciales,
          const Coordenadas(3.54, -76.30));

      if (!conservarHoraManual) {
        final ciudad = find.text('Palmira');
        await tester.ensureVisible(ciudad);
        await tester.tap(ciudad);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cali'));
        await tester.pumpAndSettle();
        expect(find.text('Calle 12 # 34-56'), findsNothing);
        expect(
            tester
                .widget<SelectorUbicacionWidget>(
                    find.byType(SelectorUbicacionWidget))
                .coordenadasIniciales,
            isNull);
      }
    });
  }

  for (final conCiudad in [true, false]) {
    testWidgets('finalizar filtra profesionales por ciudad y servicio ($conCiudad)',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      probarCierreSinProveedor = true;
      resumenCierre = {'forma_pago': null, 'pagado': false, 'monto': 100000};
      ciudadCierre = conCiudad ? 'ciudad-cierre' : null;
      await cargar(
        tester,
        const Scaffold(
          body: FinalizarServicio2Widget(servicioId: 'solicitud-1'),
        ),
        conCiudad ? 1200 : 420,
        950,
      );
      final finalizar = find.text('Finalizar sin cobrar');
      await tester.ensureVisible(finalizar);
      await tester.tap(finalizar);
      await completarPeticiones(tester);
      await tester.pump(const Duration(milliseconds: 350));
      await completarPeticiones(tester);

      expect(find.text('Asignar profesional'), findsOneWidget);
      expect(consultasElegibilidadCierre, conCiudad ? 1 : 0);
      expect(find.text('Proveedor elegible'),
          conCiudad ? findsOneWidget : findsNothing);
      expect(find.text('Proveedor de otra ciudad'), findsNothing);
      expect(find.text('Finalizar sin profesional'), findsOneWidget);

      if (conCiudad) {
        await tester.tap(find.text('Proveedor elegible'));
        await tester.pump();
      }
      final cancelar = find.widgetWithText(OutlinedButton, 'Cancelar');
      final sinProfesional =
          find.widgetWithText(OutlinedButton, 'Finalizar sin profesional');
      final asignar = find.widgetWithText(FilledButton, 'Asignar y finalizar');
      final centro = tester.getCenter(cancelar);
      final centroSinProfesional = tester.getCenter(sinProfesional);
      final centroAsignar = tester.getCenter(asignar);
      expect(centroSinProfesional.dy, closeTo(centro.dy, 1));
      expect(centroAsignar.dy, closeTo(centro.dy, 1));
      expect(centroSinProfesional.dx, greaterThan(centro.dx));
      expect(centroAsignar.dx, greaterThan(centroSinProfesional.dx));

      await tester.tap(cancelar);
      await tester.pumpAndSettle();
    });
  }

  for (final tieneMetodo in [true, false]) {
    testWidgets('finalizar Pago directo con método disponible ($tieneMetodo)',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      resumenCierre = {
        'forma_pago': 'directo',
        'pagado': false,
        'monto': tieneMetodo ? 105000 : 100000,
        'revision': 3,
        'metodo_pago': tieneMetodo ? 'disponible' : 'sin_registrar',
        if (tieneMetodo) 'cambio_a_app': true,
      };
      await cargar(
        tester,
        const Scaffold(body: FinalizarServicio2Widget(servicioId: 'solicitud-1')),
        1200,
        900,
      );

      final cobrar = find.widgetWithText(FilledButton, 'Finalizar y cobrar');
      expect(
        find.textContaining('Al pulsar «Finalizar y cobrar»'),
        tieneMetodo ? findsOneWidget : findsNothing,
      );
      expect(find.text('Total a cobrar'),
          tieneMetodo ? findsOneWidget : findsNothing);
      expect(find.text('Sin método de pago registrado'),
          tieneMetodo ? findsNothing : findsOneWidget);
      expect(tester.widget<FilledButton>(cobrar).onPressed,
          tieneMetodo ? isNotNull : isNull);
      expect(operacionCierre, isNull);

      if (tieneMetodo) {
        await tester.tap(cobrar);
        await completarPeticiones(tester);
        expect(operacionCierre, {
          'accion': 'finalizar_admin',
          'id': 'solicitud-1',
          'profesional_id': 'proveedor-1',
          'cambiar_pago_app': true,
          'revision': 3,
          'monto_centavos': 10500000,
        });
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  testWidgets('editar usa el precio del catálogo al cambiar el servicio',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    solicitudVersionada = true;
    await cargar(
      tester,
      const Scaffold(
        body: EdicionSolicitudWidget(solicitudId: 'solicitud-1'),
      ),
      1200,
      950,
    );
    await tester.tap(find.text('Seleccionar servicio...'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Servicio nuevo'));
    await completarPeticiones(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Desglose financiero'));
    await tester.pumpAndSettle();

    final finanzas = tester.state<SolicitudFinanzasFormState>(
      find.byType(SolicitudFinanzasForm),
    );
    expect(finanzas.revision, 2);
    expect(finanzas.entradas['precio_base'], 42000);
    expect(finanzas.entradas['precio'], 42000);
    expect(finanzas.entradas['motivo_precio_pagado'], isEmpty);
  });

  testWidgets('muestra toda la dirección del historial sin enfocar el campo',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    usarHistorialCliente = true;
    servicioHistoricoDisponible = false;
    tipoAsignacionHistorica = 'abierta';
    await cargar(
        tester, const Scaffold(body: CrearSolicitudWidget()), 1200, 950);
    await tester.tap(find.byKey(const ValueKey('abrir_buscador_clientes')));
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cliente_cliente-1')));
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limpieza de prueba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usar solicitud'));
    await completarPeticiones(tester);
    await tester.pumpAndSettle();

    final tipo = tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>));
    expect(tipo.value, 'abierta');
    final direccion = find.byWidgetPredicate((widget) =>
        widget is EditableText &&
        widget.controller.text == _direccionHistorica);
    expect(direccion, findsOneWidget);
    final editable = tester.widget<EditableText>(direccion);
    expect(editable.focusNode.hasFocus, isFalse);
    expect(editable.minLines, 2);
    expect(editable.maxLines, isNull);
    final render = tester.state<EditableTextState>(direccion).renderEditable;
    final inicio = render.getLocalRectForCaret(const TextPosition(offset: 0));
    final finalDireccion = render
        .getLocalRectForCaret(TextPosition(offset: _direccionHistorica.length));
    expect(finalDireccion.top, greaterThan(inicio.top));
    expect(finalDireccion.bottom, lessThanOrEqualTo(render.size.height));
  });

  testWidgets('desde una solicitud nueva guarda y vuelve al mismo desglose',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    usarHistorialCliente = true;
    perfilFe = {'requiere_fe': false, 'revision': 0};
    final finanzasKey = GlobalKey<SolicitudFinanzasFormState>();
    await cargar(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: SolicitudFinanzasForm(
            key: finanzasKey,
            clienteId: 'cliente-1',
            precioLista: 10000,
            disposicionCrear: true,
          ),
        ),
      ),
      1200,
      950,
    );
    final borrador = finanzasKey.currentState!;
    final editar = find.text('Editar datos de facturación');
    await tester.ensureVisible(editar);
    await tester.tap(editar);
    await completarPeticiones(tester);
    expect(find.text('Requiere FE por defecto'), findsOneWidget);

    final campos = find.descendant(
      of: find.byType(EditarClienteModal),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(campos.first, 'Cliente fiscal');
    await tester.pump();
    await tester.tap(find.text('Guardar cambios'));
    await completarPeticiones(tester);
    expect(perfilFe!['nombre_razon_social'], 'Cliente fiscal');
    await tester.tap(find.text('Cancelar'));
    await completarPeticiones(tester);
    expect(find.byType(EditarClienteModal), findsNothing);
    expect(finanzasKey.currentState, same(borrador));
  });

  testWidgets('pendiente actualiza el perfil y facturada muestra solo la copia',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    usarHistorialCliente = true;
    perfilFe = {
      'requiere_fe': true,
      'revision': 1,
      'nombre_razon_social': 'Nombre inicial',
    };
    datosFacturacion = {};
    leerPerfilActualEnSolicitud = true;
    await cargar(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => mostrarDatosFe(context,
                solicitudId: 'solicitud-1', clienteId: 'cliente-1'),
            child: const Text('Ver datos'),
          ),
        ),
      ),
      1200,
      900,
    );
    await tester.tap(find.text('Ver datos'));
    await completarPeticiones(tester);
    expect(find.text('Nombre inicial'), findsOneWidget);
    await tester.tap(find.text('Editar facturación del cliente'));
    await completarPeticiones(tester);
    final campos = find.descendant(
      of: find.byType(EditarClienteModal),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(campos.first, 'Nombre actualizado');
    await tester.pump();
    await tester.tap(find.text('Guardar cambios'));
    await completarPeticiones(tester);
    await tester.tap(find.text('Cancelar'));
    await completarPeticiones(tester);
    expect(find.text('Nombre actualizado'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    leerPerfilActualEnSolicitud = false;
    datosFacturacion = {
      'facturada': true,
      'copia_facturada': true,
      'nombre_razon_social': 'Nombre facturado',
    };
    await tester.tap(find.text('Ver datos'));
    await completarPeticiones(tester);
    expect(find.text('Nombre facturado'), findsOneWidget);
    expect(find.text('Nombre actualizado'), findsNothing);
    expect(find.text('Editar facturación del cliente'), findsNothing);
  });

  for (final (width, height) in [(1200.0, 900.0), (320.0, 480.0)]) {
    testWidgets('ficha de facturación a $width px con cierre y datos copiables',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final compacto = width < 400;
      const correo = 'facturacion@ejemplo.com';
      datosFacturacion = {
        'perfil_actual': true,
        'facturada': false,
        'tipo_persona': 'natural',
        'nombre_razon_social': 'Lucía Salcedo',
        'tipo_documento': compacto ? 'CC' : 'NIT',
        'numero_documento': '20202020',
        'digito_verificacion': '5',
        'correo_fe': correo,
        'ciudad_facturacion': 'Bogotá D.C.',
        'direccion_facturacion': 'Calle los Olivos',
      };
      await cargar(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  mostrarDatosFe(context, solicitudId: 'solicitud-1'),
              child: const Text('Ver datos'),
            ),
          ),
        ),
        width,
        height,
      );
      await tester.tap(find.text('Ver datos'));
      await completarPeticiones(tester);
      await tester.pumpAndSettle();

      final titulo = find.text('Datos de facturación');
      final cerrar = find.text('Cerrar');
      final iconoCerrar = find.byTooltip('Cerrar');
      final tabla = tester.widget<Table>(find.byType(Table));
      expect(tabla.children, hasLength(compacto ? 7 : 8));
      expect(find.text('DV'), compacto ? findsNothing : findsOneWidget);
      expect(find.text('Pendiente de facturar. Se muestran los datos actuales del perfil del cliente.'),
          findsOneWidget);
      expect(titulo.hitTestable(), findsOneWidget);
      expect(iconoCerrar.hitTestable(), findsOneWidget);
      expect(cerrar.hitTestable(), findsOneWidget);

      if (compacto) {
        final posicionTitulo = tester.getTopLeft(titulo);
        final posicionCerrar = tester.getTopLeft(cerrar);
        final direccion = find.text('Calle los Olivos');
        expect(direccion.hitTestable(), findsNothing);
        await tester.ensureVisible(direccion);
        await tester.pumpAndSettle();
        expect(direccion.hitTestable(), findsOneWidget);
        expect(tester.getTopLeft(titulo), posicionTitulo);
        expect(tester.getTopLeft(cerrar), posicionCerrar);
        await tester.tap(iconoCerrar);
      } else {
        expect(tester.getCenter(find.text('Tipo de persona')).dy,
            closeTo(tester.getCenter(find.text('Natural')).dy, 1));
        await verificarCopia(tester, find.text(correo), correo);
        await tester.tap(cerrar);
      }
      await tester.pumpAndSettle();
      expect(titulo, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('un fallo de carga muestra Reintentar y luego recupera la tabla',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    fallarSolicitudes = true;
    await cargar(tester, const SolicitudesWidget(), 1366, 900);
    expect(find.text('No se pudieron cargar las solicitudes.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(tester.takeException(), isNull);
    fallarSolicitudes = false;
    await tester.tap(find.text('Reintentar'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Reintentar'), findsNothing);
    expect(find.byType(SolicitudesDataTable), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  for (final (width, height, scale, keyboard) in [
    (320.0, 640.0, 1.0, 0.0),
    (390.0, 844.0, 1.0, 0.0),
    (700.0, 390.0, 1.0, 0.0),
    (768.0, 600.0, 1.0, 0.0),
    (1024.0, 768.0, 1.0, 0.0),
    (1366.0, 900.0, 1.0, 0.0),
    (390.0, 844.0, 1.5, 300.0),
  ]) {
    testWidgets('Solicitudes $width x $height, texto $scale, teclado $keyboard',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await cargar(tester, const SolicitudesWidget(), width, height,
          scale: scale, keyboard: keyboard);
      await tester.scrollUntilVisible(find.text('Más filtros'), 150,
          scrollable: find.descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          ).first);
      expect(find.text('Más filtros'), findsOneWidget);
      expect(find.byType(SolicitudesFilterBar), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
      await tester.pumpAndSettle();
      expect(find.byType(SolicitudesDataTable), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  testWidgets(
      'menú de estado se abre junto al botón de la fila y cierra al desplazar',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await cargar(tester, const SolicitudesWidget(), 1600, 900);
    final boton = find.byType(SolicitudStatusBadgeWidget).first;
    final rect = tester.getRect(boton);
    await tester.tap(boton);
    await tester.pumpAndSettle();
    final menu = find.byType(DropdownSolicitudEstadoWidget);
    expect(menu, findsOneWidget);
    final posicion = tester.getRect(menu);
    expect(posicion.left, closeTo(rect.left, 1));
    expect(posicion.top, closeTo(rect.bottom, 1));
    final horizontales = find.descendant(
        of: find.byType(SolicitudesDataTable),
        matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.right));
    final scroll = tester.state<ScrollableState>(horizontales.first).position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    scroll.jumpTo(60);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('marcadores de la fila guardan sin motivo y filtran las dos marcas',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    estadoMarcador = {
      'solicitud_id': 'solicitud-1',
      'revision_activa': false,
      'cambio_activo': true,
      'version': 1,
    };
    await cargar(tester, const SolicitudesWidget(), 1600, 1100);
    await tester.tap(find.text('● Cambio').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activar Revisión'));
    await tester.pumpAndSettle();
    final guardar = find.widgetWithText(FilledButton, 'Guardar');
    expect(find.text('Motivo (opcional)'), findsOneWidget);
    await tester.tap(guardar);
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    expect(operacionMarcador, containsPair('motivo', null));
    expect(operacionMarcador, containsPair('version', 1));
    expect(find.text('● Revisión'), findsOneWidget);
    expect(find.text('● Cambio'), findsOneWidget);

    await tester.tap(find.text('Más filtros'));
    await tester.pumpAndSettle();
    final barra = tester.widget<SolicitudesFilterBar>(find.byType(SolicitudesFilterBar));
    for (final filtro in ['revision', 'cambio', 'sin_marcador']) {
      barra.onMarcadorChanged!(filtro);
      await tester.pumpAndSettle();
      final tabla = tester.widget<SolicitudesDataTable>(find.byType(SolicitudesDataTable));
      expect(tabla.data, hasLength(filtro == 'sin_marcador' ? 0 : 1));
    }
    barra.onMarcadorChanged!('revision');
    await tester.pumpAndSettle();
    expect(find.text('● Revisión'), findsOneWidget);
    // El backend cambió la marca desde otra sesión.
    estadoMarcador = {
      ...estadoMarcador!,
      'revision_activa': false,
      'version': 3,
    };
    final canal = Supabase.instance.client.getChannels().singleWhere(
        // ignore: invalid_use_of_internal_member
        (c) => c.topic.contains('solicitudes-admin-'));
    // ignore: invalid_use_of_internal_member
    canal.trigger('postgres_changes', <String, dynamic>{
      'ids': [1],
      'data': {
        'schema': 'public',
        'table': 'solicitud_marcadores',
        'type': 'UPDATE',
        'columns': <Map<String, dynamic>>[],
        'record': estadoMarcador!,
        'old_record': <String, dynamic>{},
      },
    });
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    expect(tester.widget<SolicitudesFilterBar>(find.byType(SolicitudesFilterBar)).marcador, 'revision');
    expect(tester.widget<SolicitudesDataTable>(find.byType(SolicitudesDataTable)).data, isEmpty);
    await tester.tap(find.text('Limpiar todos'));
    await tester.pumpAndSettle();
    expect(tester.widget<SolicitudesFilterBar>(find.byType(SolicitudesFilterBar)).marcador, isNull);
    expect(find.text('● Cambio'), findsOneWidget);
    expect(find.text('● Revisión'), findsNothing);
    await tester.tap(find.text('● Cambio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retirar Cambio'));
    await tester.pumpAndSettle();
    expect(find.text('Motivo (opcional)'), findsOneWidget);
    await tester.tap(guardar);
    await completarPeticiones(tester);
    await tester.pumpAndSettle();
    expect(operacionMarcador, containsPair('activo', false));
    expect(operacionMarcador, containsPair('marcador', 'cambio'));
    expect(operacionMarcador, containsPair('motivo', null));
    expect(find.text('+ Marcar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    Supabase.instance.client.realtime.reconnectTimer.reset();
  });

  testWidgets('ordena por ticket descendente al abrir y conserva la búsqueda',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    solicitudesParaBusqueda = [
      {
        ..._solicitud,
        'fecha': '2026-10-27',
        'cliente_nombre_completo': 'Lucía  Méndez',
        'proveedor_nombre_completo': 'Andrés Gómez',
      },
      for (var ticket = 1240; ticket < 1251; ticket++)
        {
          ..._solicitud,
          'solicitud_id': 'solicitud-$ticket',
          'ticket': ticket,
        },
    ];

    await cargar(tester, const SolicitudesWidget(), 1600, 900);
    await tester.pumpAndSettle();

    final campo = find.byWidgetPredicate((widget) =>
        widget is TextField &&
        widget.decoration?.hintText == 'Ticket, cliente o proveedor');
    SolicitudesDataTable tabla() =>
        tester.widget<SolicitudesDataTable>(find.byType(SolicitudesDataTable));
    expect(find.text('No se pudieron cargar las solicitudes.'), findsNothing);
    expect(campo, findsOneWidget);
    expect(find.text('Ticket descendente'), findsOneWidget);
    expect(tabla().data.map((row) => row.ticket), [
      for (var ticket = 1250; ticket >= 1240; ticket--) ticket,
      1234,
    ]);
    expect(find.text('Descargar Excel (12)'), findsOneWidget);
    final consultasIniciales = consultasDelBuscador;
    final paginator = tabla().controller.paginatorController;
    paginator.goToLastPage();
    await tester.pumpAndSettle();
    expect(paginator.currentRowIndex, greaterThan(0));

    for (final consulta in ['LUCIA mendez', 'gomez', '1234', '#1234']) {
      await tester.enterText(campo, consulta);
      await tester.pumpAndSettle();
      expect(tabla().data.map((row) => row.ticket), [1234]);
      expect(find.text('Descargar Excel (1)'), findsOneWidget);
      expect(paginator.currentRowIndex, 0);
    }

    await tester.enterText(campo, 'Sin coincidencias');
    await tester.pumpAndSettle();
    expect(tabla().data, isEmpty);
    expect(
        tester.widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Descargar Excel (0)')).onPressed,
        isNull);

    await tester.enterText(campo, '');
    await tester.pumpAndSettle();
    expect(tabla().data, hasLength(12));
    expect(consultasDelBuscador, consultasIniciales);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Agenda alterna pestañas y contadores con todas las páginas del día',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await cargar(tester, const SolicitudesWidget(), 1600, 900);
    expect(find.byType(SolicitudesDataTable), findsOneWidget);
    expect(consultasAgenda, isEmpty);

    Future<void> esperarConsulta(int llamadas) async {
      for (var intento = 0; intento < 12; intento++) {
        await completarPeticiones(tester);
        if (consultasAgenda.length >= llamadas &&
            find.text('Cliente finalizado').evaluate().isNotEmpty) {
          return;
        }
      }
      expect(consultasAgenda, hasLength(llamadas));
      expect(find.text('Cliente finalizado'), findsOneWidget);
    }

    await tester.tap(find.text('Agenda del día'));
    await esperarConsulta(2);
    expect(consultasAgenda, hasLength(2));
    expect(find.text('Cliente pendiente'), findsOneWidget);
    expect(find.text('Cliente finalizado'), findsOneWidget);
    expect(find.text('Descargar Excel (2)'), findsOneWidget);

    await tester.tap(find.text('Terminados'));
    await tester.pumpAndSettle();
    expect(find.text('Cliente pendiente'), findsNothing);
    expect(find.text('Cliente finalizado'), findsOneWidget);
    expect(find.text('Descargar Excel (1)'), findsOneWidget);
    await tester.tap(find.text('Terminados'));
    await tester.pumpAndSettle();
    expect(find.text('Cliente pendiente'), findsOneWidget);
    expect(consultasAgenda, hasLength(2));

    await tester.tap(find.text('Ciudad: Todas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cali'));
    await esperarConsulta(4);
    await tester.pumpAndSettle();
    expect(consultasAgenda.last['ciudad_id'], 'ciudad-1');
    final primerDia = consultasAgenda.last['fecha'];
    await tester.tap(find.bySemanticsLabel('Día siguiente'));
    await esperarConsulta(6);
    await tester.pumpAndSettle();
    expect(DateTime.parse(consultasAgenda.last['fecha'] as String)
        .difference(DateTime.parse(primerDia as String)), const Duration(days: 1));
    expect(consultasAgenda.last['ciudad_id'], 'ciudad-1');

    await tester.tap(find.text('Todas las solicitudes'));
    await tester.pumpAndSettle();
    expect(find.byType(SolicitudesDataTable), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('la tabla muestra el origen y la forma de pago de la vista',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final casos = [
      ('externo', 'app', 'Admin\nPago por la app'),
      ('app', 'directo', 'App del cliente\nPago directo'),
      ('app', null, 'App del cliente\nForma de pago sin registrar'),
      ('app', 'app', 'App del cliente\nPago por la app'),
    ];
    solicitudesParaBusqueda = [
      for (final (i, (origen, forma, _)) in casos.indexed)
        {
          ..._solicitud,
          'solicitud_id': 'origen-$i',
          'ticket': 1300 + i,
          'solicitud_origen': origen,
          'solicitud_forma_pago': forma,
        },
    ];

    await cargar(tester, const SolicitudesWidget(), 1900, 1150);
    final encabezado = find.text('Origen y forma de pago');
    expect(encabezado, findsOneWidget);
    expect(tester.getCenter(encabezado).dx,
        greaterThan(tester.getCenter(find.text('Usu. Solicitante')).dx));
    expect(tester.getCenter(encabezado).dx,
        lessThan(tester.getCenter(find.text('Ciudad')).dx));
    for (final (_, _, texto) in casos) {
      expect(find.text(texto), findsOneWidget);
    }
    const pagoDirecto = 'App del cliente\nPago directo';
    await verificarCopia(tester, find.text(pagoDirecto), pagoDirecto);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('la tabla copia los campos sin ejecutar acciones de la fila',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final controller =
        FlutterFlowDataTableController<VwSolicitudesServiciosCompletaRow>();
    final confirmaciones =
        ValueNotifier<Map<String, EstadoConfirmacionWhatsApp>>({});
    addTearDown(controller.dispose);
    addTearDown(confirmaciones.dispose);
    var accionesPago = 0;
    var accionesWhatsApp = 0;
    var accionesEstado = 0;
    var accionesMarcador = 0;
    const direccion = 'Bogotá\nCalle 123, Colombia\nApartamento 456';
    await cargar(
      tester,
      Scaffold(
        body: SolicitudesDataTable(
          data: [
            VwSolicitudesServiciosCompletaRow({
              ..._solicitud,
              'ubicacion': direccion,
              'proveedor_nombre_completo': 'Laura Méndez',
              'whatsapp_confirmado': false,
            }),
          ],
          controller: controller,
          marcadores: const {
            'solicitud-1': MarcadoresSolicitud(revision: true, cambio: true),
          },
          onCambiarMarcador: (_, __) => accionesMarcador++,
          onStatusTap: (_, __, ___) => accionesEstado++,
          onDelete: (_) {},
          onViewDetails: (_) {},
          onEdit: (_) {},
          onMarkPaymentReceived: (_) => accionesPago++,
          onUndoPaymentReceivedQr: (_) {},
          updatingPaymentIds: const {},
          onEnviarPerfil: (_) {},
          enviandoPerfiles: const {},
          confirmacionesWhatsApp: confirmaciones,
          onConfirmarWhatsApp: (_) => accionesWhatsApp++,
        ),
      ),
      2300,
      500,
    );

    final fecha = find.textContaining('26/10/2026');
    await verificarCopia(tester, fecha, tester.widget<Text>(fecha).data!);
    for (final texto in [
      _solicitud['cliente_nombre_completo'] as String,
      'Bogotá',
      _solicitud['servicio_nombre'] as String,
      r'$ 100000.0',
      'Sin pago',
    ]) {
      expect(find.text(texto), findsOneWidget);
      await verificarCopia(tester, find.text(texto), texto);
    }
    await verificarCopia(
        tester, find.text('Calle 123\nApartamento 456'), direccion);

    await tester.tap(find.text('● Revisión'));
    await tester.pumpAndSettle();
    expect(find.text('Copiar marcador'), findsNothing);
    expect(find.text('Retirar Revisión'), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(accionesMarcador, 0);
    expect(accionesPago, 0);
    expect(accionesWhatsApp, 0);

    textoCopiado = null;
    for (final campo in [
      find.text('#1234'),
      find.text('Laura Méndez'),
      find.byType(SolicitudStatusBadgeWidget),
    ]) {
      await tester.tap(campo);
      await tester.pumpAndSettle();
      expect(textoCopiado, isNull);
    }
    expect(accionesEstado, 1);

    for (final mensaje in [
      'Marcar pago como recibido',
      'Confirmar por WhatsApp',
    ]) {
      await tester.tap(find.byWidgetPredicate((widget) =>
          widget is Semantics && widget.properties.tooltip == mensaje));
    }
    expect(accionesPago, 1);
    expect(accionesWhatsApp, 1);
    expect(textoCopiado, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('la tabla responde al scroll sobre el tooltip de una celda',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final controller =
        FlutterFlowDataTableController<VwSolicitudesServiciosCompletaRow>();
    final confirmaciones =
        ValueNotifier<Map<String, EstadoConfirmacionWhatsApp>>({});
    addTearDown(controller.dispose);
    addTearDown(confirmaciones.dispose);
    await cargar(
      tester,
      Scaffold(
        body: SolicitudesDataTable(
          data: [
            VwSolicitudesServiciosCompletaRow({..._solicitud}),
            for (var index = 2; index <= 10; index++)
              VwSolicitudesServiciosCompletaRow({
                ..._solicitud,
                'solicitud_id': 'solicitud-$index',
                'ubicacion': 'Dirección $index',
              }),
          ],
          controller: controller,
          onCambiarMarcador: (_, __) {},
          onStatusTap: (context, item, index) {},
          onDelete: (_) {},
          onViewDetails: (_) {},
          onEdit: (_) {},
          onMarkPaymentReceived: (_) {},
          onUndoPaymentReceivedQr: (_) {},
          updatingPaymentIds: const {},
          onEnviarPerfil: (_) {},
          enviandoPerfiles: const {},
          confirmacionesWhatsApp: confirmaciones,
          onConfirmarWhatsApp: (_) {},
        ),
      ),
      1600,
      420,
    );

    final horizontal = find.descendant(
      of: find.byType(SolicitudesDataTable),
      matching: find.byWidgetPredicate(
        (widget) => widget is Scrollable &&
            widget.axisDirection == AxisDirection.right,
      ),
    ).first;
    final vertical = find.descendant(
      of: find.byType(SolicitudesDataTable),
      matching: find.byWidgetPredicate((widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down),
    ).first;
    final horizontalPosition = tester.state<ScrollableState>(horizontal).position;
    final verticalPosition = tester.state<ScrollableState>(vertical).position;
    expect(horizontalPosition.maxScrollExtent, greaterThan(0));
    expect(verticalPosition.maxScrollExtent, greaterThan(0));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    final direccion = find.text(_solicitud['ubicacion']! as String);

    Future<void> desplazarSobreTooltip(
      Finder ancla,
      Finder textoTooltip,
      Offset delta, {
      required int coincidencias,
    }) async {
      await mouse.moveTo(tester.getCenter(ancla.first));
      await tester.pump(const Duration(milliseconds: 400));
      expect(textoTooltip, findsNWidgets(coincidencias));

      final tooltipCenter = tester.getCenter(textoTooltip.last);
      await mouse.moveTo(tooltipCenter);
      await tester.pump();
      expect(textoTooltip, findsNWidgets(coincidencias));
      await tester.sendEventToBinding(PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: tooltipCenter,
        scrollDelta: delta,
      ));
      await tester.pump();
    }

    for (final (ancla, textoTooltip, coincidencias) in [
      (direccion, direccion, 2),
      (find.text('+ Marcar'), find.text('Cambiar marcadores · Sin marcador'), 1),
    ]) {
      verticalPosition.jumpTo(0);
      await tester.pump();
      await desplazarSobreTooltip(ancla, textoTooltip, const Offset(120, 0),
          coincidencias: coincidencias);
      expect(horizontalPosition.pixels, greaterThan(0));
      await desplazarSobreTooltip(ancla, textoTooltip, const Offset(-120, 0),
          coincidencias: coincidencias);
      expect(horizontalPosition.pixels, 0);
      await desplazarSobreTooltip(ancla, textoTooltip, const Offset(0, 120),
          coincidencias: coincidencias);
      expect(verticalPosition.pixels, greaterThan(0));
    }
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('el cambio de estado actualiza la tabla en la misma pantalla',
      (tester) async {
    permitirCambioEstado = true;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await cargar(tester, const SolicitudesWidget(), 1600, 900);

    final pantalla = tester.state(find.byType(SolicitudesWidget));
    final tabla = find.byType(SolicitudesDataTable);
    final tablaOriginal = tester.element(tabla);
    await tester.tap(find.byType(SolicitudStatusBadgeWidget).first);
    await tester.pumpAndSettle();

    final menu = find.byType(DropdownSolicitudEstadoWidget);
    await tester.tap(find.descendant(of: menu, matching: find.text('Cancelado')));
    await completarPeticiones(tester);
    await tester.pumpAndSettle();

    expect(estadoGuardado, 'canceladas');
    expect(menu, findsNothing);
    expect(tester.state(find.byType(SolicitudesWidget)), same(pantalla));
    expect(tester.element(tabla), same(tablaOriginal));
    expect(find.descendant(of: tabla, matching: find.text('Cancelado')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (width, selected) in [
    (700.0, false),
    (900.0, false),
    (1100.0, false),
    (1280.0, false),
    (1600.0, false),
    (800.0, true),
    (1100.0, true),
  ]) {
    testWidgets('filtros alineados a $width px, seleccionados: $selected',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      var expanded = false;
      await cargar(
          tester,
          StatefulBuilder(builder: (context, rebuild) => Scaffold(
              body: Padding(
            padding: const EdgeInsets.all(12),
            child: SolicitudesFilterBar(
              estadoOptions: const ['entrantes'],
              servicioOptions: const ['Servicio de mantenimiento'],
              ciudadOptions: const ['Bogotá D.C.'],
              dropDownValue1: selected ? 'entrantes' : null,
              dropDownValue2:
                  selected ? 'Servicio de mantenimiento' : null,
              dropDownValue3: selected ? 'Bogotá D.C.' : null,
              dateStart: selected ? DateTime(2026, 10, 1) : null,
              dateEnd: selected ? DateTime(2026, 10, 31) : null,
              marcador: selected ? 'revision' : null,
              resultCount: 31,
              mostrarMas: expanded,
              onMostrarMas: () => rebuild(() => expanded = !expanded),
              onEstadoChanged: (_) {},
              onServicioChanged: (_) {},
              onCiudadChanged: (_) {},
              onAsignacionChanged: width >= 1052 ? (_) {} : null,
              onMarcadorChanged: (_) {},
              onDateRangeSelected: (_, __) {},
              onDateReset: () {},
              onLimpiarTodos: () {},
            ),
          ))),
          width,
          900);
      final controls = find.byType(DropdownButton<String>);
      expect(controls, findsNWidgets(3));
      await tester.tap(find.text('Más filtros'));
      await tester.pumpAndSettle();
      expect(controls, findsNWidgets(width >= 1052 ? 9 : 8));
      final pago = tester.getRect(controls.at(3));
      if (width >= 1052) {
        for (var i = 4; i < 9; i++) {
          final filtro = tester.getRect(controls.at(i));
          expect(filtro.center.dy, closeTo(pago.center.dy, 1));
          expect(filtro.left,
              greaterThan(tester.getRect(controls.at(i - 1)).right));
        }
      } else {
        final marcador = tester.getRect(controls.last);
        expect(marcador.top, greaterThan(pago.bottom));
        expect(marcador.left, closeTo(pago.left, 1));
      }
      expect(pago.top, greaterThan(tester.getRect(controls.at(2)).bottom));
      await tester.tap(find.text('Más filtros'));
      await tester.pumpAndSettle();
      expect(controls, findsNWidgets(3));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  testWidgets('Limpiar todos restablece los filtros de la lista de solicitudes',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await cargar(
      tester,
      const SolicitudesWidget(
        estadoInicial: 'entrantes',
        fechaInicioInicial: '2026-10-01',
        fechaFinInicial: '2026-10-31',
      ),
      1600,
      950,
    );
    var barra = tester.widget<SolicitudesFilterBar>(
        find.byType(SolicitudesFilterBar));
    barra.onServicioChanged('Servicio de mantenimiento');
    barra.onCiudadChanged('Bogotá');
    barra.onPagoChanged!('pagado');
    barra.onFacturacionChanged!('facturada');
    barra.onFeChanged!('si');
    barra.onOrigenChanged!('app');
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNWidgets(8));
    final limpiar = find.text('Limpiar todos');
    await tester.ensureVisible(limpiar);
    await tester.tap(limpiar);
    await completarPeticiones(tester);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 500));
    await tester.pumpAndSettle();
    barra = tester.widget<SolicitudesFilterBar>(
        find.byType(SolicitudesFilterBar));
    expect([
      barra.dropDownValue1,
      barra.dropDownValue2,
      barra.dropDownValue3,
      barra.dateStart,
      barra.dateEnd,
      barra.pago,
      barra.facturacion,
      barra.fe,
      barra.origen,
    ], everyElement(isNull));
    expect(find.byType(InputChip), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final width in [320.0, 1100.0]) {
    testWidgets('etiquetas permiten quitar y limpiar filtros a $width px',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final seleccion = <String, String?>{
        'Estado': 'entrantes',
        'Servicio': 'Servicio de mantenimiento con un nombre muy largo ' * 4,
        'Ciudad': 'Bogotá D.C.',
        'Pago': 'pagado',
        'Facturación': 'facturada',
        'FE': 'si',
        'Origen': 'externo',
      };
      DateTime? inicio = DateTime(2026, 11, 1);
      DateTime? fin = DateTime(2026, 11, 26);
      var mostrarMas = false;
      await cargar(
        tester,
        StatefulBuilder(builder: (context, rebuild) {
          void quitar(String campo, String? valor) =>
              rebuild(() => seleccion[campo] = valor);
          return Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: SolicitudesFilterBar(
                estadoOptions: const ['entrantes'],
                servicioOptions: [
                  'Servicio de mantenimiento con un nombre muy largo ' * 4,
                ],
                ciudadOptions: const ['Bogotá D.C.'],
                dropDownValue1: seleccion['Estado'],
                dropDownValue2: seleccion['Servicio'],
                dropDownValue3: seleccion['Ciudad'],
                dateStart: inicio,
                dateEnd: fin,
                resultCount: 1,
                mostrarMas: mostrarMas,
                onMostrarMas: () => rebuild(() => mostrarMas = !mostrarMas),
                pago: seleccion['Pago'],
                facturacion: seleccion['Facturación'],
                fe: seleccion['FE'],
                origen: seleccion['Origen'],
                onEstadoChanged: (valor) => quitar('Estado', valor),
                onServicioChanged: (valor) => quitar('Servicio', valor),
                onCiudadChanged: (valor) => quitar('Ciudad', valor),
                onPagoChanged: (valor) => quitar('Pago', valor),
                onFacturacionChanged: (valor) => quitar('Facturación', valor),
                onFeChanged: (valor) => quitar('FE', valor),
                onOrigenChanged: (valor) => quitar('Origen', valor),
                onDateRangeSelected: (desde, hasta) => rebuild(() {
                  inicio = desde;
                  fin = hasta;
                }),
                onDateReset: () => rebuild(() {
                  inicio = null;
                  fin = null;
                }),
                onLimpiarTodos: () => rebuild(() {
                  seleccion.updateAll((_, __) => null);
                  inicio = null;
                  fin = null;
                }),
              ),
            ),
          );
        }),
        width,
        950,
      );
      expect(find.byType(InputChip), findsNWidgets(8));
      expect(find.text('Pago: Recibido'), findsOneWidget);
      expect(find.text('Facturación: Facturada'), findsOneWidget);
      expect(find.text('Fecha: 01/11/2026 – 26/11/2026'), findsOneWidget);
      final quitarPago = find.byTooltip('Quitar filtro Pago');
      await tester.ensureVisible(quitarPago);
      await tester.tap(quitarPago);
      await tester.pumpAndSettle();
      expect(seleccion['Pago'], isNull);
      expect(seleccion['Facturación'], 'facturada');
      expect(find.byType(InputChip), findsNWidgets(7));
      expect(find.text('Pago: Recibido'), findsNothing);

      final toggle = find.text('Más filtros');
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Facturación: Facturada'), findsOneWidget);
      final limpiar = find.text('Limpiar todos');
      await tester.ensureVisible(limpiar);
      await tester.tap(limpiar);
      await tester.pumpAndSettle();
      expect(seleccion.values, everyElement(isNull));
      expect(inicio, isNull);
      expect(fin, isNull);
      expect(find.byType(InputChip), findsNothing);
      expect(find.text('Filtros activos:'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final width in [320.0, 760.0, 1200.0]) {
    testWidgets(
        'detalle financiero agrupa importes y despliega materiales a $width px',
        (tester) async {
      solicitudVersionada = true;
      datosFinanzasDetalle = true;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await cargar(
        tester,
        const Scaffold(
          body: DetalleSolicitudWidget(solicitudId: 'solicitud-1'),
        ),
        width,
        950,
      );

      final tabFinanzas =
          find.widgetWithText(TextButton, 'Desglose financiero');
      await tester.ensureVisible(tabFinanzas);
      await tester.tap(tabFinanzas);
      await tester.pumpAndSettle();

      expect(find.text('Resumen financiero'), findsNothing);
      expect(
        find.text('Pagado + materiales + Wompi + ajuste'),
        findsOneWidget,
      );
      expect(find.text('Precio lista × 72 %'), findsOneWidget);
      expect(find.text('Pago − adelanto'), findsOneWidget);
      expect(find.text(r'$17.358,60'), findsOneWidget);
      await verificarCopia(
        tester,
        find.text(r'$17.358,60'),
        r'$17.358,60',
      );
      expect(find.text(r'$7.200,00'), findsOneWidget);
      expect(find.text('Saldo a transferir'), findsAtLeastNWidgets(2));
      expect(find.text('28 %'), findsOneWidget);
      expect(find.text(r'$826,60'), findsOneWidget);
      expect(find.text('Valores del servicio'), findsOneWidget);
      expect(find.text('Pago al proveedor'), findsOneWidget);
      expect(find.text('Comisión e impuestos'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.text('Cintas para grifos'), findsNothing);

      final materialsDisclosure =
          find.byTooltip('Ver materiales y adicionales');
      await tester.ensureVisible(materialsDisclosure);
      await tester.tap(materialsDisclosure);
      await tester.pumpAndSettle();
      expect(find.text('Cintas para grifos'), findsOneWidget);
      await verificarCopia(
        tester,
        find.text('Cintas para grifos'),
        'Cintas para grifos',
      );
      expect(find.text('Grifos para reemplazo'), findsOneWidget);
      expect(find.textContaining(r'Material · 2 × $1.500'), findsOneWidget);
      expect(find.textContaining(r'Material · 3 × $1.000'), findsOneWidget);
      expect(find.text('Desde chat'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      final hideMaterials = find.byTooltip('Ocultar materiales y adicionales');
      await tester.ensureVisible(hideMaterials);
      await tester.tap(hideMaterials);
      await tester.pumpAndSettle();
      expect(find.text('Cintas para grifos'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final width in [320.0, 760.0, 1200.0]) {
    testWidgets('detalle sin desglose muestra el precio base a $width px',
        (tester) async {
      solicitudVersionada = false;
      precioBaseSolicitud = 42500;
      await abrirTabFinanzasDetalle(tester, width);

      expect(find.text('Sin desglose financiero'), findsOneWidget);
      expect(
        find.text('Esta solicitud conserva el Precio lista del servicio.'),
        findsOneWidget,
      );
      expect(find.text('Precio base · Precio lista'), findsOneWidget);
      expect(find.text(r'$42.500'), findsOneWidget);
      expect(find.text('Precio base no disponible'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('detalle sin precio base no muestra cero a $width px',
        (tester) async {
      solicitudVersionada = false;
      precioBaseSolicitud = null;
      await abrirTabFinanzasDetalle(tester, width);

      expect(find.text('Precio base · Precio lista'), findsOneWidget);
      expect(find.text('Precio base no disponible'), findsOneWidget);
      expect(find.text(r'$0'), findsNothing);
      expect(find.text(r'$ 0'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final (name, form) in <(String, Widget)>[
    ('crear', const CrearSolicitudWidget()),
    ('editar', const EdicionSolicitudWidget(solicitudId: 'solicitud-1')),
    ('detalles', const DetalleSolicitudWidget(solicitudId: 'solicitud-1')),
  ]) {
    testWidgets('modal $name a 320 px', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await cargar(tester, Scaffold(body: form), 320, 640);
      if (name == 'detalles') {
        final datos = find.byType(DetalleSolicitudDatosWidget);
        expect(datos, findsOneWidget);
        expect(
          find.descendant(of: datos, matching: find.byType(TextFormField)),
          findsNothing,
        );
        expect(find.text('Editar solicitud'), findsOneWidget);
        await verificarCopia(
          tester,
          find.text(_solicitud['ubicacion'] as String),
          _solicitud['ubicacion'] as String,
        );
      } else {
        expect(find.byType(TextFormField), findsWidgets);
      }
      if (name == 'crear') {
        final calendario = find.byType(FechaHoraSolicitudWidget);
        final hoy = DateUtils.dateOnly(DateTime.now());
        expect(
          DateUtils.dateOnly(
              tester.widget<FechaHoraSolicitudWidget>(calendario).firstDate!),
          hoy,
        );
        final anterior = find.descendant(
            of: calendario,
            matching: find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Mes anterior'));
        expect(tester.widget<IconButton>(anterior).onPressed, isNull);
        if (hoy.day > 1) {
          final ayer = find.descendant(
              of: calendario, matching: find.text('${hoy.day - 1}'));
          final botonAyer =
              find.ancestor(of: ayer, matching: find.byType(InkWell));
          expect(tester.widget<InkWell>(botonAyer).onTap, isNull);
        }
        final diaHoy =
            find.descendant(of: calendario, matching: find.text('${hoy.day}'));
        final botonHoy =
            find.ancestor(of: diaHoy, matching: find.byType(InkWell));
        expect(tester.widget<InkWell>(botonHoy).onTap, isNotNull);
      }
      if (name == 'editar') {
        final icon = find.byIcon(Icons.keyboard_arrow_down).first;
        final scroll = Scrollable.of(tester.element(icon)).position;
        await tester.tap(icon);
        await tester.pumpAndSettle();
        final menu = find.byType(DropdownSolicitudEstadoWidget);
        expect(menu, findsOneWidget);
        final rect = tester.getRect(menu);
        expect(rect.right, lessThanOrEqualTo(320));
        expect(rect.bottom, lessThanOrEqualTo(640));
        expect(scroll.maxScrollExtent, greaterThan(0));
        scroll.jumpTo(100);
        await tester.pumpAndSettle();
        expect(menu, findsNothing);
      } else if (name == 'detalles') {
        expect(find.byType(DropdownSolicitudEstadoWidget), findsNothing);
        expect(find.text('Pendiente'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  for (final width in [320.0, 1200.0]) {
    testWidgets(
        'crear solicitud mantiene el cierre fuera del scroll a $width px',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await cargar(tester, Scaffold(body: Builder(builder: (context) {
        return TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const Dialog(
              insetPadding: EdgeInsets.zero,
              backgroundColor: Colors.transparent,
              child: CrearSolicitudWidget(),
            ),
          ),
          child: const Text('Abrir crear solicitud'),
        );
      })), width, 480, scale: width < 600 ? 1 : 1.3);
      await tester.tap(find.text('Abrir crear solicitud'));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      final cierre = find.byTooltip('Cerrar');
      expect(cierre, findsOneWidget);
      expect(tester.getSize(cierre).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(cierre).height, greaterThanOrEqualTo(48));
      expect(
          find.ancestor(
              of: cierre, matching: find.byType(SingleChildScrollView)),
          findsNothing);
      final posicion = tester.getRect(cierre);
      final cuerpo = find
          .descendant(
              of: find.byType(CrearSolicitudWidget),
              matching: find.byType(SingleChildScrollView))
          .first;
      expect(tester.getRect(cuerpo).top, greaterThanOrEqualTo(posicion.bottom));
      await tester.drag(cuerpo, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.getRect(cierre), posicion);
      // También cierra pulsando el margen del botón, fuera del icono de 24 px.
      await tester.tapAt(Offset(posicion.right - 2, posicion.center.dy));
      await tester.pumpAndSettle();
      expect(find.byType(CrearSolicitudWidget), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  testWidgets(
      'calendario móvil permite seleccionar, aplicar y limpiar un rango',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    DateTime? inicio;
    DateTime? fin;
    var limpio = false;
    await cargar(
        tester,
        Scaffold(
            body: Center(
                child: HulpDateRangePickerWidget(
          expandido: true,
          dateStart: DateTime(2026, 10, 1),
          dateEnd: DateTime(2026, 10, 2),
          onDateRangeSelected: (a, b) {
            inicio = a;
            fin = b;
          },
          onReset: () => limpio = true,
        ))),
        320,
        480,
        scale: 1.5);
    await tester.tap(find.byIcon(Icons.calendar_today_rounded));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('1'));
    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('2'));
    await tester.pump();
    await tester.ensureVisible(find.text('Aplicar'));
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(inicio, DateTime(2026, 10, 1));
    expect(fin, DateTime(2026, 10, 2, 23, 59, 59));
    await tester.tap(find.byTooltip('Limpiar fechas'));
    expect(limpio, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
