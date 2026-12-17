import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hulp_admin/backend/supabase/database/database.dart';
import 'package:hulp_admin/backend/agenda_solicitudes.dart';
import 'package:hulp_admin/backend/exportar_solicitudes.dart';

void main() {
  test('histórico conserva su fórmula y v1 usa pago guardado', () {
    final legacy = SolicitudesServicioRow({'precio': 180000});
    expect(legacy.importeProveedor(() => 180000 * .72), 129600);
    final nuevo = SolicitudesServicioRow({
      'finanzas_version': 1,
      'pago_proveedor': 86400,
      'precio': 120000,
      'materiales_total': 60000
    });
    expect(nuevo.importeProveedor(() => throw StateError('No recalcular v1')),
        86400);
    expect(
        () => SolicitudesServicioRow({'finanzas_version': 2})
            .importeProveedor(() => 0),
        throwsStateError);
    expect(
        () => SolicitudesServicioRow({'finanzas_version': 1})
            .importeProveedor(() => 0),
        throwsStateError);
  });

  test('Excel publica las 26 columnas y conserva valores y tipos guardados',
      () {
    final bytes = solicitudesExcelXlsx([
      VwSolicitudesServiciosCompletaRow({
        'solicitud_id': 'solicitud-1',
        'fecha': '2026-12-03',
        'hora': '08:30:00',
        'estado_solicitud': 'finalizadas',
        'estado_pago': 'pagado',
        'categoria_nombre': 'Limpieza',
        'servicio_nombre': 'Limpieza de hogar 6 horas',
        'finanzas_version': 1,
        'precio_solicitud': 120000,
        'precio_base': 120000,
        'materiales_total': 60000,
        'total_cliente': 189000,
        'pago_proveedor': 86400,
        'adelanto_proveedor': 2000,
        'adelanto_motivo': 'Para su pasaje',
        'cliente_nombre_completo': 'Ana & Luis <Casa>',
        'informacion_adicional': '=1+1',
        'notas_cliente': 'Portería norte\nAvisar',
        'proveedor_documento': '001234',
        'proveedor_telefono': '+5700123456',
      }),
      VwSolicitudesServiciosCompletaRow({
        'solicitud_id': 'historica',
        'precio_total': 50000,
        'precio_adicionales': 0,
        'categoria_nombre': 'Plomería',
        'servicio_nombre': 'Revisión de tubería',
      }),
    ]);
    final xml = _hoja(bytes);
    final estilos = _parteXlsx(bytes, 'xl/styles.xml');
    expect(
        xml,
        contains(
            '<sheetFormatPr defaultColWidth="23" defaultRowHeight="15"/>'));
    expect(estilos, contains('<alignment wrapText="1"/>'));
    expect(estilos, contains('<font><b/><sz val="11"/><name val="Calibri"/>'));
    expect(
        estilos,
        contains('<xf numFmtId="0" fontId="1" fillId="0" borderId="0" '
            'xfId="0" applyFont="1"/>'));
    expect(_encabezados(xml), [
      'FECHA',
      'PAGO CLIENTE',
      'CIUDAD',
      'CLIENTE',
      'DIRECCION',
      'DESCRIPCION',
      'SERVICIO',
      'HORA',
      'COMENTARIOS',
      'NOTAS CLIENTE',
      'PROVEEDOR',
      'CEDULA',
      'TELEFONO',
      'PRECIO PAGADO',
      'PRECIO LISTA',
      'Wompi',
      'AJUSTE IVA',
      'MATERIALES',
      'TOTAL',
      'ESTADO',
      'PAGO PROVEEDOR',
      'ADELANTO PROVEEDOR',
      'SALDO A TRANSFERIR',
      'COMISION HULP+ IVA',
      'COMISION NETA HULP',
      'IVA',
    ]);
    expect(xml, contains('r="A2" s="1"'));
    expect(xml, contains('r="H2" s="2"'));
    expect(xml, contains('r="S2"><v>189000'));
    expect(xml, contains('r="U2"><v>86400'));
    expect(xml, contains('Ana &amp; Luis &lt;Casa&gt;'));
    expect(xml, contains('>Limpieza de hogar 6 horas</t>'));
    expect(xml, contains('>Revisión de tubería</t>'));
    expect(xml, isNot(contains('>Plomería</t>')));
    expect(xml, contains('>Recibido</t>'));
    expect(xml, contains('>Finalizado</t>'));
    expect(xml, contains('>Sin pago</t>'));
    expect(
        xml, contains('r="I2" t="inlineStr"><is><t xml:space="preserve">=1+1'));
    expect(
        xml,
        contains('r="J2" s="4" t="inlineStr"><is><t xml:space="preserve">'
            'Portería norte\nAvisar</t>'));
    expect(xml,
        contains('r="L2" t="inlineStr"><is><t xml:space="preserve">001234'));
    expect(xml, contains('>+5700123456</t>'));
    expect(xml, isNot(contains('<f>')));
    expect(xml, isNot(contains('Para su pasaje')));
    expect(xml, contains('r="R3"><v>0'));
    expect(xml, contains('r="S3"><v>50000'));
    expect(xml, isNot(contains('r="U3"')));
    expect(RegExp(r'<row ').allMatches(xml), hasLength(3));
  });

  test('Agenda añade los hitos en hora de Colombia y el perfil vigente', () {
    final fila = FilaAgenda.fromJson({
      'solicitud_id': 'solicitud-1',
      'profesional_id': 'proveedor-vigente',
      'marcadores': {'version': 0},
      'pasos': {
        'aceptar': {'hora': '2026-12-03T01:30:00Z'},
        'empece': {'hora': '2026-12-03T13:20:22Z'},
      },
    });
    final solicitud = VwSolicitudesServiciosCompletaRow({
      'solicitud_id': 'solicitud-1',
      'fecha': '2026-12-03',
      'hora': '08:20:00',
      'categoria_nombre': 'Plomería',
      'servicio_nombre': 'Cambio de tubos',
    });
    final xml = _hoja(solicitudesExcelXlsx([solicitud], agenda: [fila]));
    expect(_encabezados(xml), hasLength(31));
    expect(_encabezados(xml).skip(26),
        ['ACEPTADO', 'EN CAMINO', 'EMPECÉ', 'TERMINÉ', 'PERFIL ENVIADO']);
    expect(xml, contains('>Cambio de tubos</t>'));
    final aceptacion = RegExp(r'<c r="AA2" s="3"><v>([^<]+)').firstMatch(xml)!;
    final diaAnterior =
        DateTime.utc(2026, 12, 2).difference(DateTime.utc(1899, 12, 30)).inDays;
    expect(
        double.parse(aceptacion[1]!), closeTo(diaAnterior + 20.5 / 24, 1e-8));
    expect(xml, isNot(contains('r="AB2"')));
    expect(xml, contains('r="AC2" s="3"'));
    expect(xml, isNot(contains('r="AD2"')));
    expect(
        xml, contains('r="AE2" t="inlineStr"><is><t xml:space="preserve">No'));
  });
}

String _hoja(List<int> bytes) => _parteXlsx(bytes, 'xl/worksheets/sheet1.xml');

String _parteXlsx(List<int> bytes, String ruta) {
  final archivo = ZipDecoder().decodeBytes(bytes, verify: true);
  return utf8.decode(archivo.findFile(ruta)!.content as List<int>);
}

List<String> _encabezados(String hoja) {
  final fila = RegExp(r'<row r="1">(.*?)</row>').firstMatch(hoja)![1]!;
  return RegExp(r'<c r="[A-Z]+1" s="5" t="inlineStr"><is>'
          r'<t xml:space="preserve">([^<]+)</t>')
      .allMatches(fila)
      .map((celda) => celda[1]!)
      .toList();
}
