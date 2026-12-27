import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_saver/file_saver.dart';

import '/flutter_flow/solicitud_payment_helpers.dart';
import '/flutter_flow/solicitud_status_helpers.dart';
import 'agenda_solicitudes.dart';
import 'supabase/supabase.dart';

const _columnasSolicitud = [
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
];

const _columnasAgenda = [
  'ACEPTADO',
  'EN CAMINO',
  'EMPECÉ',
  'TERMINÉ',
  'PERFIL ENVIADO',
];

const _xml = '<?xml version="1.0" encoding="UTF-8"?>';
const _hojaNs = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _estiloTextoMultilinea = 4;
const _estiloEncabezado = 5;
const _relNs =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _seleccionDesactualizada =
    'Los resultados cambiaron. Actualiza la pantalla y vuelve a descargar.';
final _caracteresInvalidosXml =
    RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\uFFFE\uFFFF]');

enum _FormatoExcel { fecha, hora, instante }

typedef _FechaExcel = ({num valor, _FormatoExcel formato});

_FechaExcel? _fechaExcel(DateTime? fecha, _FormatoExcel formato) {
  if (fecha == null) return null;
  final dia = DateTime.utc(fecha.year, fecha.month, fecha.day);
  final dias = dia.difference(DateTime.utc(1899, 12, 30)).inDays;
  // Excel reserva el día 60 para el 29 de febrero de 1900.
  final fechaSerial = dias < 61 ? dias - 1 : dias;
  final horaSerial = Duration(
        hours: fecha.hour,
        minutes: fecha.minute,
        seconds: fecha.second,
        milliseconds: fecha.millisecond,
        microseconds: fecha.microsecond,
      ).inMicroseconds /
      Duration.microsecondsPerDay;
  return (
    valor: switch (formato) {
      _FormatoExcel.fecha => fechaSerial,
      _FormatoExcel.hora => horaSerial,
      _FormatoExcel.instante => fechaSerial + horaSerial,
    },
    formato: formato,
  );
}

DateTime? _horaGuardada(VwSolicitudesServiciosCompletaRow row) =>
    DateTime.tryParse('2000-01-01T${row.data['hora']}Z');

List<Object?> _datosSolicitud(VwSolicitudesServiciosCompletaRow row) {
  final data = row.data;
  final historica = row.finanzasVersion == null;
  return [
    _fechaExcel(row.fecha, _FormatoExcel.fecha),
    isPaymentReceived(row.estadoPago) ? 'Recibido' : 'Sin pago',
    row.solicitudCiudad,
    row.clienteNombreCompleto,
    row.ubicacion,
    row.solicitudDescripcion,
    row.servicioNombre?.trim(),
    _fechaExcel(_horaGuardada(row), _FormatoExcel.hora),
    row.informacionAdicional,
    row.notasCliente,
    row.proveedorNombreCompleto,
    data['proveedor_documento'] as String?,
    row.proveedorTelefono,
    row.precioSolicitud,
    row.precioBase,
    data['wompi_valor'],
    data['ajuste_iva_valor'],
    historica ? row.precioAdicionales : row.materialesTotal,
    historica ? row.precioTotal : row.totalCliente,
    etiquetaEstadoSprint3(row.estadoOperativo),
    data['pago_proveedor'],
    data['adelanto_proveedor'],
    data['saldo_transferir'],
    data['comision_hulp_iva'],
    data['comision_neta_hulp'],
    data['iva_valor'],
  ];
}

List<Object?> _datosAgenda(FilaAgenda fila) => [
      for (final paso in PasoAgenda.values)
        if (fila.pasos[paso]?.hora case final hora?)
          _fechaExcel(relojBogota(hora), _FormatoExcel.instante)
        else
          null,
      fila.perfilEnviado ? 'Sí' : 'No',
    ];

String _columna(int indice) => indice < 26
    ? String.fromCharCode(65 + indice)
    : 'A${String.fromCharCode(65 + indice - 26)}';

String _filaExcel(int numero, List<Object?> valores) {
  final fila = StringBuffer('<row r="$numero">');
  for (final (indice, valor) in valores.indexed) {
    final ref = '${_columna(indice)}$numero';
    switch (valor) {
      case String texto:
        final estilo = switch (numero) {
          1 => ' s="$_estiloEncabezado"',
          _ when texto.contains('\n') || texto.contains('\r') =>
            ' s="$_estiloTextoMultilinea"',
          _ => '',
        };
        final literal = const HtmlEscape(HtmlEscapeMode.element)
            .convert(texto.replaceAll(_caracteresInvalidosXml, ''));
        fila.write(
            '<c r="$ref"$estilo t="inlineStr"><is><t xml:space="preserve">$literal</t></is></c>');
      case num importe when importe.isFinite:
        fila.write('<c r="$ref"><v>$importe</v></c>');
      case (valor: final num serial, formato: final _FormatoExcel formato):
        fila.write('<c r="$ref" s="${formato.index + 1}"><v>$serial</v></c>');
    }
  }
  return (fila..write('</row>')).toString();
}

Uint8List solicitudesExcelXlsx(
  List<VwSolicitudesServiciosCompletaRow> filas, {
  List<FilaAgenda>? agenda,
}) {
  final esAgenda = agenda != null;
  if (esAgenda && agenda.length != filas.length) {
    throw StateError(_seleccionDesactualizada);
  }
  final nombreHoja = esAgenda ? 'Agenda del día' : 'Solicitudes';
  final encabezados = [..._columnasSolicitud, if (esAgenda) ..._columnasAgenda];
  final ultimaCelda = '${_columna(encabezados.length - 1)}${filas.length + 1}';
  final hoja = StringBuffer('$_xml<worksheet xmlns="$_hojaNs">')
    ..write('<dimension ref="A1:$ultimaCelda"/>')
    ..write('<sheetFormatPr defaultColWidth="23" defaultRowHeight="15"/>'
        '<cols><col min="4" max="7" width="36" customWidth="1"/>'
        '<col min="9" max="10" width="36" customWidth="1"/></cols><sheetData>')
    ..write(_filaExcel(1, encabezados));
  for (var i = 0; i < filas.length; i++) {
    final fila = filas[i];
    if (esAgenda && agenda[i].solicitud.solicitudId != fila.solicitudId) {
      throw StateError(_seleccionDesactualizada);
    }
    hoja.write(_filaExcel(i + 2, [
      ..._datosSolicitud(fila),
      if (esAgenda) ..._datosAgenda(agenda[i]),
    ]));
  }
  hoja.write('</sheetData></worksheet>');

  final archivo = Archive();
  void agregar(String ruta, String contenido) {
    final bytes = utf8.encode(contenido);
    archivo.addFile(ArchiveFile(ruta, bytes.length, bytes));
  }

  agregar('[Content_Types].xml', '''$_xml
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
<Default Extension="xml" ContentType="application/xml"/>
<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
</Types>''');
  agregar(
      '_rels/.rels',
      _relaciones(
        '<Relationship Id="rId1" Type="$_relNs/officeDocument" Target="xl/workbook.xml"/>',
      ));
  agregar(
      'xl/_rels/workbook.xml.rels',
      _relaciones(
        '<Relationship Id="rId1" Type="$_relNs/worksheet" Target="worksheets/sheet1.xml"/>'
        '<Relationship Id="rId2" Type="$_relNs/styles" Target="styles.xml"/>',
      ));
  agregar(
      'xl/workbook.xml',
      '$_xml<workbook xmlns="$_hojaNs" xmlns:r="$_relNs">'
          '<sheets><sheet name="$nombreHoja" sheetId="1" r:id="rId1"/></sheets></workbook>');
  agregar('xl/styles.xml', _estilos);
  agregar('xl/worksheets/sheet1.xml', hoja.toString());

  final zip = ZipEncoder().encode(archivo);
  if (zip == null) throw StateError('No se pudo generar el archivo Excel.');
  return Uint8List.fromList(zip);
}

String _relaciones(String contenido) =>
    '$_xml<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '$contenido</Relationships>';

const _estilos = '''$_xml
<styleSheet xmlns="$_hojaNs">
<numFmts count="3">
<numFmt numFmtId="164" formatCode="dd/mm/yyyy"/>
<numFmt numFmtId="165" formatCode="hh:mm:ss"/>
<numFmt numFmtId="166" formatCode="dd/mm/yyyy hh:mm:ss"/>
</numFmts>
<fonts count="2">
<font><sz val="11"/><name val="Calibri"/></font>
<font><b/><sz val="11"/><name val="Calibri"/></font>
</fonts>
<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>
<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
<cellXfs count="6">
<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
<xf numFmtId="165" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
<xf numFmtId="166" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment wrapText="1"/></xf>
<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>
</cellXfs>
<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>
</styleSheet>''';

class SolicitudesExcelRepository {
  const SolicitudesExcelRepository();

  Future<Map<String, VwSolicitudesServiciosCompletaRow>> _leerFilas(
    List<VwSolicitudesServiciosCompletaRow> seleccion,
  ) async {
    final ids = seleccion.map((fila) => fila.solicitudId).toSet().toList();
    if (ids.contains(null) || ids.length != seleccion.length) {
      throw StateError(_seleccionDesactualizada);
    }
    const lote = 100;
    final resultados = <String, VwSolicitudesServiciosCompletaRow>{};
    for (var inicio = 0; inicio < ids.length; inicio += lote) {
      final solicitados = ids.skip(inicio).take(lote).cast<String>().toSet();
      final respuesta = await SupaFlow.client.functions.invoke(
        'solicitudes-finanzas',
        body: {
          'accion': 'exportar_solicitudes_admin',
          'ids': solicitados.toList()
        },
      );
      final filas = (respuesta.data as List).cast<Map<String, dynamic>>();
      for (final data in filas) {
        final id = data['solicitud_id'] as String;
        if (!solicitados.remove(id)) throw StateError(_seleccionDesactualizada);
        resultados[id] = VwSolicitudesServiciosCompletaRow(data);
      }
      if (solicitados.isNotEmpty) throw StateError(_seleccionDesactualizada);
    }
    return resultados;
  }

  Future<void> descargarSolicitudes(
    List<VwSolicitudesServiciosCompletaRow> seleccion,
  ) async {
    final visibles = seleccion
        .map((fila) => VwSolicitudesServiciosCompletaRow({...fila.data}))
        .toList();
    final complemento = await _leerFilas(visibles);
    final filas = <VwSolicitudesServiciosCompletaRow>[];
    for (final fila in visibles) {
      final datos = complemento[fila.solicitudId]!;
      if (datos.profesionalId != fila.profesionalId) {
        throw StateError(_seleccionDesactualizada);
      }
      filas.add(VwSolicitudesServiciosCompletaRow({
        ...fila.data,
        'proveedor_documento': datos.data['proveedor_documento'],
      }));
    }
    return _guardar('solicitudes_${claveDiaAgenda(diaBogota(DateTime.now()))}',
        solicitudesExcelXlsx(filas));
  }

  Future<void> descargarAgenda(DateTime dia, List<FilaAgenda> seleccion) async {
    final datos = await _leerFilas(seleccion.map((f) => f.solicitud).toList());
    final filas = <VwSolicitudesServiciosCompletaRow>[];
    final fecha = claveDiaAgenda(dia);
    for (final agenda in seleccion) {
      final visible = agenda.solicitud;
      final fila = datos[visible.solicitudId]!;
      final horario =
          agenda.agendada == null ? null : relojBogota(agenda.agendada!);
      final perfilVigente =
          fila.data['perfil_enviado_en'] != null && fila.profesionalId != null;
      if (fila.data['fecha'] != fecha ||
          fila.estadoSolicitud != visible.estadoSolicitud ||
          fila.profesionalId != visible.profesionalId ||
          fila.data['publicacion_id'] != visible.data['publicacion_id'] ||
          perfilVigente != agenda.perfilEnviado ||
          _fechaExcel(_horaGuardada(fila), _FormatoExcel.hora) !=
              _fechaExcel(horario, _FormatoExcel.hora)) {
        throw StateError(_seleccionDesactualizada);
      }
      filas.add(VwSolicitudesServiciosCompletaRow({
        ...fila.data,
        'estado_operativo': visible.estadoOperativo,
      }));
    }
    return _guardar(
        'agenda_$fecha', solicitudesExcelXlsx(filas, agenda: seleccion));
  }

  Future<void> _guardar(String nombre, Uint8List bytes) async {
    await FileSaver.instance.saveFile(
      name: nombre,
      bytes: bytes,
      ext: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }
}
