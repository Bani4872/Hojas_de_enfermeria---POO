import '../calculos/formulas.dart';
import '../comun/hallazgo.dart';
import '../comun/json.dart';
import '../comun/turno.dart';

/// Rango de referencia: fuera de [minNormal, maxNormal] → advertencia;
/// fuera de [minPosible, maxPosible] → error (casi seguro un error de dedo).
class Rango {
  const Rango(this.minNormal, this.maxNormal, this.minPosible, this.maxPosible);
  final num minNormal;
  final num maxNormal;
  final num minPosible;
  final num maxPosible;
}

/// Rangos de referencia general (RF-05). La guía no los define:
/// ⚠️ validarlos con enfermería; en pediatría cambian mucho con la edad.
class RangosSignosVitales {
  const RangosSignosVitales(this.porCampo);
  final Map<CampoSV, Rango> porCampo;

  static const adulto = RangosSignosVitales({
    CampoSV.sistolica: Rango(90, 139, 40, 260),
    CampoSV.diastolica: Rango(60, 89, 20, 160),
    CampoSV.temperatura: Rango(36.0, 37.5, 30, 43),
    CampoSV.frecuenciaCardiaca: Rango(60, 100, 20, 250),
    CampoSV.frecuenciaRespiratoria: Rango(12, 20, 4, 60),
    CampoSV.presionVenosaCentral: Rango(5, 12, -5, 40),
    CampoSV.saturacion: Rango(92, 100, 50, 100),
    CampoSV.llenadoCapilar: Rango(0, 2, 0, 15),
    CampoSV.glucemia: Rango(70, 140, 10, 800),
  });

  static const pediatrico = RangosSignosVitales({
    CampoSV.sistolica: Rango(85, 120, 40, 200),
    CampoSV.diastolica: Rango(50, 80, 20, 130),
    CampoSV.temperatura: Rango(36.0, 37.5, 30, 43),
    CampoSV.frecuenciaCardiaca: Rango(70, 130, 40, 250),
    CampoSV.frecuenciaRespiratoria: Rango(18, 30, 6, 80),
    CampoSV.presionVenosaCentral: Rango(5, 12, -5, 40),
    CampoSV.saturacion: Rango(94, 100, 50, 100),
    CampoSV.llenadoCapilar: Rango(0, 2, 0, 15),
    CampoSV.glucemia: Rango(70, 140, 10, 800),
  });
}

/// Renglones de la sección de signos vitales, con su rubro de la guía.
enum CampoSV {
  sistolica(19, 'TA sistólica', 'mmHg'),
  diastolica(19, 'TA diastólica', 'mmHg'),
  temperatura(20, 'Temperatura', '°C'),
  frecuenciaCardiaca(21, 'Frecuencia cardiaca', 'lpm'),
  frecuenciaRespiratoria(22, 'Frecuencia respiratoria', 'rpm'),
  presionVenosaCentral(24, 'Presión venosa central', 'cmH2O'),
  saturacion(25, 'Saturación de oxígeno', '%'),
  llenadoCapilar(26, 'Llenado capilar', 's'),
  glucemia(27, 'Glucemia capilar', 'mg/dl');

  const CampoSV(this.rubro, this.nombre, this.unidad);
  final int rubro;
  final String nombre;
  final String unidad;
}

/// Una columna de hora de la sección (rubros 19 a 27).
class TomaSignosVitales {
  TomaSignosVitales(this.columna);

  /// Hora de la columna (8 … 24, 1 … 7).
  final int columna;
  final Map<CampoSV, num> valores = {};

  num? operator [](CampoSV c) => valores[c];
  void operator []=(CampoSV c, num? v) => v == null ? valores.remove(c) : valores[c] = v;

  /// Texto del rubro 23: sistólica sobre diastólica.
  String? get presionArterial {
    final s = valores[CampoSV.sistolica], d = valores[CampoSV.diastolica];
    return (s == null || d == null) ? null : '${s.round()}/${d.round()}';
  }

  double? get presionArterialMedia {
    final s = valores[CampoSV.sistolica]?.round(), d = valores[CampoSV.diastolica]?.round();
    if (s == null || d == null || d >= s) return null;
    return Formulas.presionArterialMedia(sistolica: s, diastolica: d);
  }

  bool get estaVacia => valores.isEmpty;

  List<Hallazgo> validar(RangosSignosVitales rangos, Turno turno) {
    final h = <Hallazgo>[];
    final donde = 'columna $columna (${turno.abreviatura})';
    for (final MapEntry(key: c, value: v) in valores.entries) {
      final r = rangos.porCampo[c]!;
      if (v < r.minPosible || v > r.maxPosible) {
        h.add(Hallazgo(c.rubro, '${c.nombre} $donde',
            '$v ${c.unidad} no es un valor posible; revise la captura', Severidad.error));
      } else if (v < r.minNormal || v > r.maxNormal) {
        h.add(Hallazgo(c.rubro, '${c.nombre} $donde',
            '$v ${c.unidad} fuera de lo normal (${r.minNormal}-${r.maxNormal})',
            Severidad.advertencia));
      }
    }
    final s = valores[CampoSV.sistolica], d = valores[CampoSV.diastolica];
    if ((s == null) != (d == null)) {
      h.add(Hallazgo(23, 'Presión arterial $donde', 'Capture sistólica y diastólica',
          Severidad.advertencia));
    } else if (s != null && d != null && d >= s) {
      h.add(Hallazgo(23, 'Presión arterial $donde',
          'La diastólica debe ser menor que la sistólica', Severidad.error));
    }
    return h;
  }

  Json toJson() => {
        'columna': columna,
        for (final e in valores.entries) e.key.name: e.value,
      };

  factory TomaSignosVitales.fromJson(Json j) {
    final t = TomaSignosVitales(j['columna'] as int);
    for (final c in CampoSV.values) {
      final v = j[c.name] as num?;
      if (v != null) t.valores[c] = v;
    }
    return t;
  }
}

/// Rubro 28.
enum EstadoConciencia { consciente, somnoliento, estuporoso, coma }

/// Sección de signos vitales completa (rubros 19 a 28).
class SignosVitales {
  SignosVitales();

  final Map<int, TomaSignosVitales> _tomas = {};

  /// Estado de conciencia por turno (rubro 28).
  final Map<Turno, EstadoConciencia> conciencia = {};

  /// Toma de una columna; la crea si no existe.
  TomaSignosVitales columna(int c) {
    if (c < 1 || c > 24) throw RangeError.range(c, 1, 24, 'columna');
    return _tomas.putIfAbsent(c, () => TomaSignosVitales(c));
  }

  /// Tomas con datos, en el orden de la jornada (8 → 7).
  List<TomaSignosVitales> tomas(HorarioJornada horario) => [
        for (final c in horario.columnas)
          if (_tomas[c] case final t? when !t.estaVacia) t
      ];

  bool tieneDatosEn(Turno turno, HorarioJornada horario) =>
      tomas(horario).any((t) => horario.turnoDeColumna(t.columna) == turno);

  List<Hallazgo> validar(RangosSignosVitales rangos, HorarioJornada horario) => [
        for (final t in tomas(horario)) ...t.validar(rangos, horario.turnoDeColumna(t.columna)),
      ];

  Json toJson() => {
        'tomas': [for (final t in _tomas.values) if (!t.estaVacia) t.toJson()],
        'conciencia': porTurnoJson(conciencia, (e) => e.name),
      };

  factory SignosVitales.fromJson(Json j) {
    final s = SignosVitales();
    for (final t in listaJson(j['tomas'])) {
      final toma = TomaSignosVitales.fromJson(t);
      s._tomas[toma.columna] = toma;
    }
    s.conciencia.addAll(
        porTurnoDesde(j['conciencia'], (v) => EstadoConciencia.values.byName(v as String)));
    return s;
  }
}
