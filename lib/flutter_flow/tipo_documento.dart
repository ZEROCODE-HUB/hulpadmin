/// Unifica las grafías históricas de la cédula de ciudadanía.
String? normalizarTipoDocumento(String? valor) {
  if (valor == null) return null;
  final limpio = valor.trim();
  final clave = limpio.toLowerCase().replaceAll('é', 'e').replaceAll('í', 'i').replaceAll(
        RegExp(r'\s+'),
        ' ',
      );
  if (const {
    'cedula de ciudadana',
    'cedula de ciudadania',
    'cedula ciudadania',
  }.contains(clave)) {
    return 'Cédula de ciudadanía';
  }
  return limpio;
}
