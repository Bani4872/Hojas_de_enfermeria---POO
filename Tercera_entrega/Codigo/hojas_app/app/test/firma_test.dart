import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hojas_enfermeria/ui/comun/firma.dart';

void main() {
  test('los trazos de la firma se guardan y se leen igual', () {
    const f = TrazosFirma([
      [Offset(0.1, 0.2), Offset(0.3, 0.4)],
      [Offset(0.5, 0.5)],
    ], 2.2);
    final copia = TrazosFirma.desdeJson(f.aJson());
    expect(copia.proporcion, 2.2);
    expect(copia.trazos.length, 2);
    expect(copia.trazos.first.last, const Offset(0.3, 0.4));
    expect(copia.vacia, isFalse);
  });
}
