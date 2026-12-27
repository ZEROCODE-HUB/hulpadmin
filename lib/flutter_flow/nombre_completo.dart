String normalizarNombreCompleto(String? valor) =>
    (valor ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');

String nombreCompletoDePerfil(
  String? completo,
  String? nombres,
  String? apellidos,
) {
  final canonico = normalizarNombreCompleto(completo);
  if (canonico.isNotEmpty) return canonico;
  return normalizarNombreCompleto(
      [nombres, apellidos].whereType<String>().join(' '));
}

String? validarNombreCompleto(String? valor) {
  final nombre = normalizarNombreCompleto(valor);
  if (nombre.isEmpty) return 'Ingresa el nombre completo';
  if (nombre.runes.length > 200) return 'Usa hasta 200 caracteres';
  return null;
}
