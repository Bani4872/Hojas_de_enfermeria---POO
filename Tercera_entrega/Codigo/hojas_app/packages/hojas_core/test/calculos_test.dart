import 'package:hojas_core/hojas_core.dart';
import 'package:test/test.dart';

void main() {
  group('Fórmulas según la guía', () {
    test('rubro 15: IMC con talla en metros', () {
      expect(Formulas.imc(pesoKg: 75, tallaM: 1.60), closeTo(29.30, 0.01));
      expect(() => Formulas.imc(pesoKg: 75, tallaM: 160), throwsArgumentError);
    });

    test('rubro 4: edad en años o meses/12', () {
      expect(Formulas.edad(DateTime(1965, 9, 28), DateTime(2026, 11, 26)), '61');
      expect(Formulas.edad(DateTime(2026, 5, 20), DateTime(2026, 11, 26)), '6/12');
      expect(Formulas.edad(DateTime(2026, 11, 20), DateTime(2026, 11, 26)), '0/12');
      expect(Formulas.edad(DateTime(2025, 11, 27), DateTime(2026, 11, 26)), '11/12');
    });

    test('rubro 18: ingreso entre 7:00 y 24:00 es día 1', () {
      final ingreso = DateTime(2026, 11, 26, 10);
      expect(Formulas.diasEstancia(ingreso, DateTime(2026, 11, 26, 12)), 1);
      expect(Formulas.diasEstancia(ingreso, DateTime(2026, 11, 27, 3)), 1); // misma jornada
      expect(Formulas.diasEstancia(ingreso, DateTime(2026, 11, 27, 8)), 2);
    });

    test('rubro 18: ingreso después de las 0:01 es día 0', () {
      final ingreso = DateTime(2026, 11, 26, 2);
      expect(Formulas.diasEstancia(ingreso, DateTime(2026, 11, 26, 5)), 0);
      expect(Formulas.diasEstancia(ingreso, DateTime(2026, 11, 26, 8)), 1);
    });

    test('rubro 39: ejemplo de la guía 10/11 → 13/11 = 3 días', () {
      expect(Formulas.diasEntre(DateTime(2023, 11, 10), DateTime(2023, 11, 13)), 3);
    });

    test('ml/h y PAM', () {
      expect(Formulas.mlPorHora(mililitros: 1000, horas: 8), 125);
      expect(Formulas.presionArterialMedia(sistolica: 120, diastolica: 80), closeTo(93.33, 0.01));
    });
  });

  group('Horario de la jornada', () {
    const h = HorarioJornada();

    test('columnas 8 … 24, 1 … 7', () {
      expect(h.columnas.first, 8);
      expect(h.columnas[16], 24);
      expect(h.columnas.last, 7);
      expect(h.columnas, hasLength(24));
    });

    test('turno de cada columna', () {
      expect(h.columnasDe(Turno.matutino), equals([8, 9, 10, 11, 12, 13, 14]));
      expect(h.columnasDe(Turno.vespertino), equals([15, 16, 17, 18, 19, 20, 21]));
      expect(h.columnasDe(Turno.nocturno), equals([22, 23, 24, 1, 2, 3, 4, 5, 6, 7]));
    });

    test('columna de un registro: redondea hacia arriba', () {
      expect(h.columnaDe(DateTime(2026, 1, 1, 9, 20)), 10);
      expect(h.columnaDe(DateTime(2026, 1, 1, 10)), 10);
      expect(h.columnaDe(DateTime(2026, 1, 2, 0)), 24);
      expect(h.columnaDe(DateTime(2026, 1, 1, 23, 30)), 24);
      expect(h.turnoDe(DateTime(2026, 1, 1, 14)), Turno.matutino);
      expect(h.turnoDe(DateTime(2026, 1, 1, 14, 5)), Turno.vespertino);
    });

    test('antes de las 7:00 pertenece a la jornada anterior', () {
      expect(h.jornadaDe(DateTime(2026, 11, 27, 6, 59)), DateTime(2026, 11, 26));
      expect(h.jornadaDe(DateTime(2026, 11, 27, 7)), DateTime(2026, 11, 27));
      expect(h.finDeTurno(DateTime(2026, 11, 26), Turno.nocturno), DateTime(2026, 11, 27, 7));
    });

    test('tinta por turno', () {
      expect(Turno.matutino.tinta, Tinta.azul);
      expect(Turno.vespertino.tinta, Tinta.verde);
      expect(Turno.nocturno.tinta, Tinta.rojo);
    });
  });

  group('Formato de impresión', () {
    test('fecha, horario, signo y celda vacía', () {
      expect(Formato.fecha(DateTime(2022, 5, 22)), '22/05/2022');
      expect(Formato.horario([8, 16, 24]), '8 – 16 – 24');
      expect(Formato.conSigno(250), '+250');
      expect(Formato.conSigno(-120.0), '-120');
      expect(Formato.celda('  '), '-');
      expect(Formato.celda(null), '-');
    });
  });
}
