import '/backend/supabase/supabase.dart';
import '/flutter_flow/tipo_documento.dart';

enum OrigenUsuario { todos, externo, aplicativo }

typedef PaginaUsuarios = ({
  List<VwListaUsuariosConServiciosRow> filas,
  int total,
  int indice,
  int tamano,
});

String claveDocumentoUsuario(String valor) =>
    (normalizarTipoDocumento(valor) ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n');

Future<Set<String>> cargarTiposDocumentoUsuarios() async {
  const tamanoLote = 500;
  final tabla = VwListaUsuariosConServiciosTable();
  final tipos = <String>{};
  String? ultimoId;
  while (true) {
    var consulta = SupaFlow.client
        .from(tabla.tableName)
        .select('id,tipo_documento')
        .eq('rol', 'usuario');
    if (ultimoId != null) consulta = consulta.gt('id', ultimoId);
    final filas = await consulta.order('id', ascending: true).limit(tamanoLote);
    tipos.addAll(
        filas.map((fila) => fila['tipo_documento']).whereType<String>());
    if (filas.length < tamanoLote) return tipos;
    ultimoId = filas.last['id'] as String;
  }
}

Future<PaginaUsuarios> cargarPaginaUsuarios({
  required int indice,
  required int tamano,
  required String nombre,
  required DateTime? desde,
  required OrigenUsuario origen,
  required String? tipoDocumento,
  required Set<String> tiposDisponibles,
}) async {
  final tabla = VwListaUsuariosConServiciosTable();
  var consulta =
      SupaFlow.client.from(tabla.tableName).select().eq('rol', 'usuario');
  if (nombre.trim().isNotEmpty) {
    consulta = consulta.ilike('nombre_completo', '%$nombre%');
  }
  if (desde != null) {
    consulta = consulta.gte('fecha_registro', desde.toUtc().toIso8601String());
  }
  consulta = switch (origen) {
    OrigenUsuario.todos => consulta,
    OrigenUsuario.externo => consulta.eq('usuario_externo', true),
    OrigenUsuario.aplicativo => consulta.not('usuario_externo', 'is', true),
  };
  if (tipoDocumento != null) {
    final variantes = tiposDisponibles.where((valor) {
      final clave = claveDocumentoUsuario(valor);
      return tipoDocumento.isEmpty
          ? clave.isEmpty || clave == 'sin documento'
          : clave == tipoDocumento;
    }).map((valor) {
      // Las comillas protegen comas y paréntesis en los valores históricos.
      final escapado = valor.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
      return '"$escapado"';
    }).join(',');
    if (tipoDocumento.isEmpty) {
      if (variantes.isEmpty) {
        consulta = consulta.isFilter('tipo_documento', null);
      } else {
        consulta = consulta.or(
          'tipo_documento.is.null,tipo_documento.in.($variantes)',
        );
      }
    } else {
      consulta = variantes.isEmpty
          ? consulta.isFilter('id', null)
          : consulta.filter('tipo_documento', 'in', '($variantes)');
    }
  }

  final ordenada = consulta.order('fecha_registro').order('id');
  Future<PaginaUsuarios> cargar(int pagina) async {
    final inicio = pagina * tamano;
    final respuesta = await ordenada
        .range(inicio, inicio + tamano - 1)
        .count(CountOption.exact);
    return (
      filas: respuesta.data.map(tabla.createRow).toList(),
      total: respuesta.count,
      indice: pagina,
      tamano: tamano,
    );
  }

  try {
    final pagina = await cargar(indice);
    return indice > 0 && pagina.filas.isEmpty ? await cargar(0) : pagina;
  } on PostgrestException catch (error) {
    // La última página puede desaparecer tras una eliminación en tiempo real.
    if (indice > 0 && error.code == 'PGRST103') return cargar(0);
    rethrow;
  }
}
