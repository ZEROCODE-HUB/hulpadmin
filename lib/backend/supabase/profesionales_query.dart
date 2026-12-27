import '/backend/supabase/supabase.dart';

const tiposAsignacionSprint4 = {
  'abierta': 'Asignación abierta',
  'directa': 'Asignación directa',
  'sin_asignar': 'Guardar sin asignar',
};

Future<Set<String>> consultarProveedoresAsignacion(
    String? ciudadId, String? servicioId) async {
  if (ciudadId == null || servicioId == null) return {};
  final respuesta = await SupaFlow.client.functions.invoke(
    'solicitudes-finanzas',
    body: {
      'accion': 'proveedores_sprint4',
      'ciudad_id': ciudadId,
      'servicio_id': servicioId,
    },
  );
  return (respuesta.data as List)
      .map((fila) => (fila as Map)['id'] as String)
      .toSet();
}

Future<List<VwProfesionalesCompletoRow>> consultarProfesionalesElegibles({
  required String? ciudadId,
  required String? servicioId,
}) async {
  if (ciudadId == null ||
      ciudadId.isEmpty ||
      servicioId == null ||
      servicioId.isEmpty) {
    return [];
  }

  final ids = await consultarProveedoresAsignacion(ciudadId, servicioId);
  if (ids.isEmpty) return [];

  final profesionales = await consultarProfesionales(
    estado: 'activo',
    verificado: 'verificado',
    servicioId: servicioId,
  );
  return profesionales
      .where((profesional) => ids.contains(profesional.profesionalId))
      .toList(growable: false);
}

/// Consultas de proveedores sobre `vw_profesionales_completo`.
///
/// La vista devuelve **una fila por servicio ofrecido**, no una por proveedor:
/// un proveedor con 8 servicios ocupa 8 filas. Como PostgREST corta cualquier
/// respuesta en 1000 filas, pedir la vista de un solo tirón traía apenas ~70
/// proveedores de los 200 pendientes, y los registros nuevos se quedaban fuera
/// del corte sin ninguna señal de error. Por eso aquí se pagina con `range`
/// hasta agotar el resultado.
const int _tamanoPagina = 1000;

/// Tope de seguridad: 30 páginas = 30.000 filas. Muy por encima del volumen
/// real (≈3.800 filas pendientes) y evita un bucle infinito si el servidor
/// devolviera siempre páginas llenas.
const int _maximoPaginas = 30;

const String _vistaProfesionales = 'vw_profesionales_completo';

/// Columnas contra las que busca la caja de búsqueda del admin.
///
/// Antes sólo se comparaba contra `nombres`, así que escribir un correo o una
/// cédula no encontraba nunca al proveedor.
String filtroBusquedaProfesionales(String texto) {
  final termino = limpiarTerminoBusqueda(texto);

  return [
    'nombres.ilike.%$termino%',
    'apellidos.ilike.%$termino%',
    'nombre_completo.ilike.%$termino%',
    'correo_electronico.ilike.%$termino%',
    'numero_documento.ilike.%$termino%',
    'telefono.ilike.%$termino%',
  ].join(',');
}

/// PostgREST separa las condiciones de un `or` con comas y las delimita con
/// paréntesis: si el término los trae, la consulta se rompe.
String limpiarTerminoBusqueda(String texto) =>
    texto.replaceAll(RegExp(r'[,()]'), ' ').trim();

/// Trae **todas** las filas de la vista que cumplen los filtros, paginando.
///
/// El resultado conserva una fila por servicio (la UI necesita las categorías
/// para el desplegable de filtro); usar [porProveedor] para quedarse con una
/// fila por proveedor.
Future<List<VwProfesionalesCompletoRow>> consultarProfesionales({
  String? verificado,
  String? estado,
  String? categoriaId,
  String? servicioId,
  String busqueda = '',
}) async {
  final termino = limpiarTerminoBusqueda(busqueda);
  final filas = <VwProfesionalesCompletoRow>[];

  for (var pagina = 0; pagina < _maximoPaginas; pagina++) {
    var query = SupaFlow.client.from(_vistaProfesionales).select();

    if (verificado != null && verificado.isNotEmpty) {
      query = query.eq('verificado', verificado);
    }
    if (estado != null && estado.isNotEmpty) {
      query = query.eq('estado', estado);
    }
    if (categoriaId != null && categoriaId.isNotEmpty) {
      query = query.eq('categoria_id', categoriaId);
    }
    if (servicioId != null && servicioId.isNotEmpty) {
      query = query.eq('servicio_id', servicioId);
    }
    if (termino.isNotEmpty) {
      query = query.or(filtroBusquedaProfesionales(termino));
    }

    final desde = pagina * _tamanoPagina;
    // El orden tiene que ser total y determinista: `fecha_registro` empata
    // entre las filas de un mismo proveedor, y con empates las páginas pueden
    // repetir u omitir filas.
    final lote = await query
        .order('fecha_registro', ascending: false)
        .order('profesional_id', ascending: true)
        .order('servicio_id', ascending: true)
        .range(desde, desde + _tamanoPagina - 1);

    filas.addAll(lote.map(VwProfesionalesCompletoRow.new));

    if (lote.length < _tamanoPagina) {
      break;
    }
  }

  return filas;
}

/// Consulta ligera para la tabla de revisión de registros.
///
/// `vw_profesionales_completo` también expone varias métricas calculadas con
/// subconsultas por proveedor. Esta tabla sólo necesita datos de identificación,
/// estado, ciudad y categoría; proyectar esas columnas evita pedir y calcular
/// las métricas que aquí no se muestran.
Future<List<VwProfesionalesCompletoRow>> consultarProfesionalesRegistro({
  String? verificado,
  String busqueda = '',
}) async {
  final termino = limpiarTerminoBusqueda(busqueda);
  final filas = <VwProfesionalesCompletoRow>[];

  for (var pagina = 0; pagina < _maximoPaginas; pagina++) {
    var query = SupaFlow.client.from(_vistaProfesionales).select(
          'profesional_id,nombre_completo,fecha_registro,ultimo_acceso,'
          'verificado,servicio_id,categoria_nombre,ciudad',
        );

    if (verificado != null && verificado.isNotEmpty) {
      query = query.eq('verificado', verificado);
    }
    if (termino.isNotEmpty) {
      query = query.or(filtroBusquedaProfesionales(termino));
    }

    final desde = pagina * _tamanoPagina;
    final lote = await query
        .order('fecha_registro', ascending: false)
        .order('profesional_id', ascending: true)
        .order('servicio_id', ascending: true)
        .range(desde, desde + _tamanoPagina - 1);

    filas.addAll(lote.map(VwProfesionalesCompletoRow.new));
    if (lote.length < _tamanoPagina) break;
  }

  return filas;
}

/// Deja una sola fila por proveedor, preservando el orden de entrada.
List<VwProfesionalesCompletoRow> porProveedor(
  List<VwProfesionalesCompletoRow> filas,
) {
  final vistos = <String>{};
  return filas
      .where((fila) => vistos.add(fila.profesionalId ?? ''))
      .toList(growable: false);
}

/// Consulta qué perfiles siguen disponibles para recibir solicitudes.
/// La vista de profesionales no expone `usuarios.disponibilidad`.
Future<Set<String>> consultarIdsProfesionalesDisponibles(
  Iterable<String?> profesionalIds,
) async {
  final ids = profesionalIds
      .whereType<String>()
      .where((id) => id.isNotEmpty)
      .toSet()
      .toList(growable: false);
  if (ids.isEmpty) return <String>{};

  final filas = await SupaFlow.client
      .from('usuarios')
      .select('id')
      .inFilter('id', ids)
      .eq('disponibilidad', true);

  return filas.map((fila) => fila['id'] as String).toSet();
}

/// Revalida el estado justo antes de guardar una nueva asignación.
Future<bool> profesionalPuedeRecibirSolicitudes(String? profesionalId) async {
  if (profesionalId == null || profesionalId.isEmpty) return false;
  final idsDisponibles =
      await consultarIdsProfesionalesDisponibles([profesionalId]);
  return idsDisponibles.contains(profesionalId);
}

/// Nombres de categoría presentes en el resultado, ordenados alfabéticamente.
List<String> categoriasDe(List<VwProfesionalesCompletoRow> filas) {
  final nombres = filas
      .map((fila) => fila.categoriaNombre)
      .whereType<String>()
      .where((nombre) => nombre.isNotEmpty)
      .toSet()
      .toList();
  nombres.sort();
  return nombres;
}

/// Cuenta proveedores **distintos**, opcionalmente por estado de verificación.
///
/// Se cuenta sobre `usuarios` y no sobre la vista: la vista tiene una fila por
/// servicio, así que contar sus filas da un número inflado, y contar personas
/// distintas obligaría a descargarla entera (>4.000 filas) sólo para pintar un
/// número. `count` exacto no trae ninguna fila.
Future<int> contarProveedores({String? verificado}) async {
  var query =
      SupaFlow.client.from('usuarios').select('id').eq('rol', 'proveedor');

  if (verificado != null && verificado.isNotEmpty) {
    query = query.eq('verificado', verificado);
  }

  final respuesta = await query.count(CountOption.exact);
  return respuesta.count;
}
