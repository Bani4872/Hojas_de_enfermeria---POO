import 'package:hojas_core/hojas_core.dart';
import 'package:test/test.dart';

RegistroEscala nueva(DefinicionEscala e) =>
    RegistroEscala(escala: e, hora: DateTime(2026, 11, 26, 8), turno: Turno.matutino);

void main() {
  test('todas las escalas cubren su rango sin huecos', () {
    for (final e in CatalogoEscalas.todas) {
      for (var p = e.puntajeMinimo; p <= e.puntajeMaximo; p++) {
        e.interpretar(p);
      }
    }
  });

  test('rangos de puntaje', () {
    expect(CatalogoEscalas.glasgow.puntajeMinimo, 3);
    expect(CatalogoEscalas.glasgow.puntajeMaximo, 15);
    expect(CatalogoEscalas.braden.puntajeMinimo, 6);
    expect(CatalogoEscalas.braden.puntajeMaximo, 23);
    expect(CatalogoEscalas.downton.puntajeMaximo, 12);
  });

  test('rubro 33: Downton según la guía (bajo 0, medio 1-2, alto > 2)', () {
    expect(CatalogoEscalas.downton.interpretar(0).letra, 'B');
    expect(CatalogoEscalas.downton.interpretar(2).letra, 'M');
    expect(CatalogoEscalas.downton.interpretar(2).semaforo, Semaforo.amarillo);
    expect(CatalogoEscalas.downton.interpretar(3).letra, 'A');

    final d = nueva(CatalogoEscalas.downton)
      ..seleccionar('caidas', 1)
      ..seleccionar('medicamentos', 1)
      ..seleccionar('mental', 0)
      ..seleccionar('deambulacion', 0);
    expect(Valoraciones.textoDownton(d), '2 M');
  });

  test('rubro 60: Braden según la guía', () {
    expect(CatalogoEscalas.braden.interpretar(12).texto, 'Riesgo alto');
    expect(CatalogoEscalas.braden.interpretar(15).texto, 'Riesgo moderado'); // ejemplo de la guía
    expect(CatalogoEscalas.braden.interpretar(18).texto, 'Riesgo moderado');
    expect(CatalogoEscalas.braden.interpretar(19).texto, 'Riesgo bajo');
  });

  test('rubro 42: Maddox 2 indica retirar el catéter', () {
    expect(CatalogoEscalas.maddox.interpretar(1).texto, contains('OBSERVE'));
    expect(CatalogoEscalas.maddox.interpretar(2).texto, contains('RETIRE'));
  });

  test('Glasgow 15; incompleta no se interpreta', () {
    final g = nueva(CatalogoEscalas.glasgow)
      ..seleccionar('ocular', 0)
      ..seleccionar('verbal', 0);
    expect(g.interpretacion, isNull);
    g.seleccionar('motora', 0);
    expect(g.puntaje, 15);
  });

  test('items múltiples alternan la selección', () {
    final d = nueva(CatalogoEscalas.downton)
      ..seleccionar('medicamentos', 0)
      ..seleccionar('medicamentos', 0);
    expect(d.selecciones['medicamentos'], isEmpty);
  });
}
