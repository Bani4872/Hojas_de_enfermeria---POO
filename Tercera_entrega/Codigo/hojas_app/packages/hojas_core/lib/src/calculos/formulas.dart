import 'dart:math' as math;

/// Cálculos automáticos de la hoja (RF-15), con las reglas de la Guía 39.
abstract final class Formulas {
  /// Rubro 15. IMC = peso / talla². La guía pide talla en metros (1.60 m).
  static double imc({required double pesoKg, required double tallaM}) {
    _positivo(pesoKg, 'pesoKg');
    _positivo(tallaM, 'tallaM');
    if (tallaM > 3) {
      throw ArgumentError.value(tallaM, 'tallaM', 'la talla va en metros (ej. 1.60)');
    }
    return pesoKg / (tallaM * tallaM);
  }

  /// Clasificación del IMC en adultos (OMS). La guía solo pide el número;
  /// esto es una ayuda visual para la app.
  static String clasificarImc(double imc) {
    if (imc < 18.5) return 'Bajo peso';
    if (imc < 25) return 'Normal';
    if (imc < 30) return 'Sobrepeso';
    if (imc < 35) return 'Obesidad grado I';
    if (imc < 40) return 'Obesidad grado II';
    return 'Obesidad grado III';
  }

  /// Superficie corporal (Mosteller), útil en pediatría.
  static double superficieCorporal({required double pesoKg, required double tallaM}) {
    _positivo(pesoKg, 'pesoKg');
    _positivo(tallaM, 'tallaM');
    return math.sqrt(tallaM * 100 * pesoKg / 3600);
  }

  /// Presión arterial media: (sistólica + 2 × diastólica) / 3.
  static double presionArterialMedia({required int sistolica, required int diastolica}) {
    if (diastolica >= sistolica) {
      throw ArgumentError('La diastólica ($diastolica) debe ser menor que la sistólica ($sistolica)');
    }
    return (sistolica + 2 * diastolica) / 3;
  }

  /// Rubro 115. Pérdidas insensibles por hora. Por defecto 0.5 ml/kg/h
  /// (adulto); la institución puede usar otro factor.
  static double perdidasInsensiblesPorHora({required double pesoKg, double mlKgHora = 0.5}) {
    _positivo(pesoKg, 'pesoKg');
    return pesoKg * mlKgHora;
  }

  /// Rubro 4. Años cumplidos; menores de un año como `meses/12` (ej. `6/12`).
  static String edad(DateTime nacimiento, DateTime hoy) {
    if (hoy.isBefore(nacimiento)) {
      throw ArgumentError('La fecha de nacimiento está en el futuro');
    }
    var anios = hoy.year - nacimiento.year;
    var meses = hoy.month - nacimiento.month;
    if (hoy.day < nacimiento.day) meses--;
    if (meses < 0) {
      anios--;
      meses += 12;
    }
    return anios >= 1 ? '$anios' : '$meses/12';
  }

  /// Rubro 18. Días de estancia según la guía: si el paciente ingresa entre
  /// las 7:00 y las 24:00 ese día cuenta como día 1; si ingresa a partir de
  /// las 0:01 (y antes de las 7:00) cuenta como día 0. Cada jornada de
  /// 7:00 a 7:00 suma un día.
  static int diasEstancia(DateTime ingreso, DateTime ahora, {int inicioJornada = 7}) {
    DateTime jornada(DateTime d) {
      final m = d.subtract(Duration(hours: inicioJornada));
      return DateTime.utc(m.year, m.month, m.day);
    }

    final jornadas = jornada(ahora).difference(jornada(ingreso)).inDays;
    final ingresoNocturno = ingreso.hour < inicioJornada;
    return jornadas + (ingresoNocturno ? 0 : 1);
  }

  /// Rubro 39. Días catéter: de la fecha de instalación a la fecha actual
  /// (ejemplo de la guía: 10/11 → 13/11 = 3).
  static int diasEntre(DateTime desde, DateTime hasta) =>
      DateTime.utc(hasta.year, hasta.month, hasta.day)
          .difference(DateTime.utc(desde.year, desde.month, desde.day))
          .inDays;

  /// Velocidad de infusión en ml/h (rubros 74, 87, 98).
  static double mlPorHora({required double mililitros, required double horas}) {
    _positivo(horas, 'horas');
    return mililitros / horas;
  }

  static void _positivo(double v, String nombre) {
    if (v <= 0 || v.isNaN) throw ArgumentError.value(v, nombre, 'debe ser > 0');
  }
}
