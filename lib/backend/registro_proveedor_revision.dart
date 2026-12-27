import '/backend/supabase/supabase.dart';
import '/flutter_flow/upload_data.dart';
import 'package:mime/mime.dart';

const bucketRegistroProveedores = 'registro-proveedores';

const titulosDocumentosRegistro = {
  'cedula_frente': 'Frente de la cédula',
  'cedula_reverso': 'Reverso de la cédula',
  'certificado_bancario': 'Certificado bancario',
  'cedula_titular': 'Cédula del titular',
  'seguridad_social': 'Soporte de seguridad social',
  'contrato_firmado': 'Contrato firmado',
};

const documentosAnterioresProveedor = {
  'cedula': (titulo: 'Cédula', carpeta: 'cedulas'),
  'cuenta_bancaria': (titulo: 'Cuenta bancaria', carpeta: 'cuentas'),
  'contrato': (titulo: 'Contrato', carpeta: 'contratos'),
};

Map<String, String?> rutasDocumentosAnteriores(UsuariosRow usuario) => {
      'cedula': usuario.cedula,
      'cuenta_bancaria': usuario.cuentaBancaria,
      'contrato': usuario.contrato,
    };

class ArchivoRegistroProveedor {
  const ArchivoRegistroProveedor(this.titulo, this.ruta,
      {this.bucket = kBucketDocumentosPrivados});

  final String titulo;
  final String? ruta;
  final String bucket;

  bool get disponible => ruta?.trim().isNotEmpty == true;

  static List<ArchivoRegistroProveedor> actuales(
    RegistroProveedorRevision? registro,
    String? hojaVida,
  ) {
    final rutas = registro?.documentos ?? const <String, dynamic>{};
    final tipos = [
      ...titulosDocumentosRegistro.keys.where(rutas.containsKey),
      ...rutas.keys
          .where((tipo) => !titulosDocumentosRegistro.containsKey(tipo)),
    ];
    return [
      ArchivoRegistroProveedor('Hoja de vida', hojaVida,
          bucket: kBucketHojasDeVida),
      for (final tipo in tipos)
        ArchivoRegistroProveedor(
          titulosDocumentosRegistro[tipo] ?? tipo,
          rutas[tipo] as String?,
          bucket: bucketRegistroProveedores,
        ),
    ];
  }

  static List<ArchivoRegistroProveedor> delRegistro(
    UsuariosRow usuario,
    RegistroProveedorRevision? registro,
    String? hojaVida,
  ) {
    final anteriores = rutasDocumentosAnteriores(usuario);
    return [
      ...actuales(registro, hojaVida),
      for (final tipo in documentosAnterioresProveedor.entries)
        if (anteriores[tipo.key]?.trim().isNotEmpty == true)
          ArchivoRegistroProveedor(tipo.value.titulo, anteriores[tipo.key]),
    ];
  }
}

class RegistroProveedorRevision {
  const RegistroProveedorRevision(this.datos);

  final Map<String, dynamic> datos;

  String get envio => datos['envio'] as String;
  bool get aprobado => datos['aprobado_en'] != null;
  Map<String, dynamic> get documentos =>
      (datos['documentos'] as Map?)?.cast<String, dynamic>() ?? const {};
  Map<String, dynamic> get autorizaciones =>
      (datos['autorizaciones'] as Map?)?.cast<String, dynamic>() ?? const {};

  static Future<RegistroProveedorRevision?> consultar(String? proveedor) async {
    if (proveedor == null) return null;
    final data = await SupaFlow.client.rpc(
      'consultar_registro_proveedor_v2',
      params: {'p_proveedor': proveedor},
    );
    return data == null
        ? null
        : RegistroProveedorRevision((data as Map).cast<String, dynamic>());
  }

  static Future<String?> consultarHojaVida(String proveedor) async {
    final fila = await SupaFlow.client
        .from('hojas_vida_proveedor')
        .select('ruta')
        .eq('proveedor_id', proveedor)
        .maybeSingle();
    return fila?['ruta'] as String?;
  }

  static const _tipos = {
    'pdf': 'application/pdf',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };

  static Future<SelectedFile?> seleccionarArchivo() async {
    final archivo = await selectFile(allowedExtensions: _tipos.keys.toList());
    if (archivo == null) return null;
    final extension = archivo.originalFilename.split('.').last.toLowerCase();
    final mime = lookupMimeType('', headerBytes: archivo.bytes);
    if (archivo.bytes.isEmpty ||
        archivo.bytes.length > 10 * 1024 * 1024 ||
        mime == null ||
        _tipos[extension] != mime) {
      throw const FormatException(
          'Selecciona un PDF o foto JPG, PNG o WebP de hasta 10 MB.');
    }
    return archivo;
  }

  Future<String> subirArchivo(
      String proveedor, String tipo, SelectedFile archivo) async {
    final extension = archivo.originalFilename.split('.').last.toLowerCase();
    final ruta =
        '$proveedor/$envio/$tipo.${extension == 'jpeg' ? 'jpg' : extension}';
    await SupaFlow.client.storage.from(bucketRegistroProveedores).uploadBinary(
          ruta,
          archivo.bytes,
          fileOptions:
              FileOptions(contentType: _tipos[extension], upsert: true),
        );
    return ruta;
  }

  Future<void> aprobar(String proveedor, Map<String, bool> verificaciones,
      SelectedFile contrato, SelectedFile? seguridadSocial) async {
    final rutaContrato =
        await subirArchivo(proveedor, 'contrato_firmado', contrato);
    final rutaSocial = seguridadSocial == null
        ? null
        : await subirArchivo(proveedor, 'seguridad_social', seguridadSocial);
    await SupaFlow.client.rpc('aprobar_registro_proveedor_v2', params: {
      'p_proveedor': proveedor,
      'p_verificaciones': verificaciones,
      'p_contrato': rutaContrato,
      'p_seguridad_social': rutaSocial,
    });
  }

  static Future<void> aprobarAnterior(
    UsuariosRow usuario,
    Map<String, SelectedFile> archivos,
    String envio,
  ) async {
    final anteriores = rutasDocumentosAnteriores(usuario);
    final faltantes = anteriores.keys
        .where((tipo) => anteriores[tipo]?.trim().isNotEmpty != true)
        .toList();
    if (!faltantes.every(archivos.containsKey)) {
      throw StateError('Falta un documento requerido para aprobar');
    }
    final data = <String, dynamic>{'verificado': 'verificado'};
    for (final tipo in faltantes) {
      final archivo = archivos[tipo]!;
      final extension = archivo.originalFilename.split('.').last.toLowerCase();
      final ruta = '${usuario.id}/$envio/$tipo.$extension';
      data[tipo] = await uploadSupabaseStoragePrivateFile(
        selectedFile: SelectedFile(storagePath: ruta, bytes: archivo.bytes),
      );
    }
    var consulta = SupaFlow.client
        .from('usuarios')
        .update(data)
        .eq('id', usuario.id)
        .eq('rol', 'proveedor');
    final estado = usuario.verificado;
    consulta = estado == null
        ? consulta.isFilter('verificado', null)
        : consulta.eq('verificado', estado);
    for (final tipo in faltantes) {
      final anterior = anteriores[tipo];
      consulta = anterior == null
          ? consulta.isFilter(tipo, null)
          : consulta.eq(tipo, anterior);
    }
    final actualizado = await consulta.select('id').maybeSingle();
    if (actualizado == null) {
      throw StateError('El estado de la inscripción cambió');
    }
  }
}
