import 'package:flutter_test/flutter_test.dart';
import '../lib/flutter_flow/tipo_documento.dart';

void main() {
  test('reconoce las grafías antiguas de la cédula de ciudadanía', () {
    for (final valor in [
      'Cédula de ciudadana',
      'Cédula de ciudadania',
      ' CÉDULA DE CIUDADANÍA ',
      'Cédula ciudadanía',
    ]) {
      expect(normalizarTipoDocumento(valor), 'Cédula de ciudadanía');
    }
  });

  test('conserva los demás tipos de documento', () {
    expect(normalizarTipoDocumento(null), isNull);
    expect(normalizarTipoDocumento('NIT'), 'NIT');
    expect(normalizarTipoDocumento(' Cédula de extranjería '),
        'Cédula de extranjería');
  });
}
