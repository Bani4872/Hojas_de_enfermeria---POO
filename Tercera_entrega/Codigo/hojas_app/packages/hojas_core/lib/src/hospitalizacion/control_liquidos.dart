import '../comun/formato.dart';
import '../comun/hallazgo.dart';
import '../comun/json.dart';
import '../comun/turno.dart';

/// Columnas del control de líquidos (rubros 106 a 116).
enum ConceptoLiquido {
  viaOral(106, 'Vía oral', true),
  infusionesParenterales(107, 'Infusiones parenterales', true),
  medicamentos(108, 'Medicamentos', true),
  npt(109, 'NPT', true),
  transfusion(110, 'Transfusión', true),
  emesis(111, 'Emesis', false),
  miccion(112, 'Micción', false),
  evacuacion(113, 'Evacuación', false),
  drenajes(114, 'Sondas y drenajes', false),
  perdidasInsensibles(115, 'Pérdidas insensibles', false),
  otros(116, 'Otros', false);

  const ConceptoLiquido(this.rubro, this.nombre, this.esIngreso);
  final int rubro;
  final String nombre;
  final bool esIngreso;
}

/// Totales de un periodo.
class TotalesLiquidos {
  const TotalesLiquidos(this.ingresos, this.egresos);
  final double ingresos;
  final double egresos;

  /// Positivo = retención; negativo = pérdida.
  double get balance => ingresos - egresos;

  /// Rubro 122 tal como se escribe: "+250" o "-120".
  String get textoBalance => Formato.conSigno(balance);
}

/// Control de líquidos (rubros 105 a 122). Se guarda por columna de hora y
/// concepto, como en el formato.
class ControlLiquidos {
  ControlLiquidos();

  final Map<int, Map<ConceptoLiquido, double>> _celdas = {};

  /// Suma ml a una celda (varias infusiones en la misma hora se acumulan).
  void registrar(int columna, ConceptoLiquido c, double ml) {
    if (columna < 1 || columna > 24) throw RangeError.range(columna, 1, 24, 'columna');
    if (ml < 0) throw ArgumentError.value(ml, 'ml', 'no puede ser negativo');
    final fila = _celdas.putIfAbsent(columna, () => {});
    fila[c] = (fila[c] ?? 0) + ml;
  }

  /// Reemplaza el valor de una celda (para corregir una captura).
  void corregir(int columna, ConceptoLiquido c, double? ml) {
    final fila = _celdas.putIfAbsent(columna, () => {});
    ml == null ? fila.remove(c) : fila[c] = ml;
  }

  double celda(int columna, ConceptoLiquido c) => _celdas[columna]?[c] ?? 0;

  /// Rubro 115: llena las pérdidas insensibles de las horas de un turno.
  void calcularPerdidasInsensibles(Turno t, HorarioJornada h, double mlHora) {
    for (final c in h.columnasDe(t)) {
      corregir(c, ConceptoLiquido.perdidasInsensibles, mlHora);
    }
  }

  /// Rubro 117: total de cada columna de concepto en un turno.
  Map<ConceptoLiquido, double> totalesPorConcepto(Turno t, HorarioJornada h) {
    final r = {for (final c in ConceptoLiquido.values) c: 0.0};
    for (final col in h.columnasDe(t)) {
      for (final e in (_celdas[col] ?? const <ConceptoLiquido, double>{}).entries) {
        r[e.key] = r[e.key]! + e.value;
      }
    }
    return r;
  }

  /// Rubros 118 y 119: ingresos y egresos del turno.
  TotalesLiquidos turno(Turno t, HorarioJornada h) {
    var ing = 0.0, egr = 0.0;
    for (final e in totalesPorConcepto(t, h).entries) {
      e.key.esIngreso ? ing += e.value : egr += e.value;
    }
    return TotalesLiquidos(ing, egr);
  }

  /// Rubros 120 a 122: totales de 24 h y balance. Lo cierra el turno nocturno.
  TotalesLiquidos total24h(HorarioJornada h) {
    var ing = 0.0, egr = 0.0;
    for (final t in Turno.values) {
      final x = turno(t, h);
      ing += x.ingresos;
      egr += x.egresos;
    }
    return TotalesLiquidos(ing, egr);
  }

  bool tieneDatosEn(Turno t, HorarioJornada h) =>
      h.columnasDe(t).any((c) => _celdas[c]?.values.any((v) => v > 0) ?? false);

  Json toJson() => {
        for (final e in _celdas.entries)
          if (e.value.isNotEmpty) '${e.key}': {for (final c in e.value.entries) c.key.name: c.value}
      };

  factory ControlLiquidos.fromJson(Json j) {
    final c = ControlLiquidos();
    for (final e in j.entries) {
      for (final x in (e.value as Json).entries) {
        c.corregir(int.parse(e.key), ConceptoLiquido.values.byName(x.key), (x.value as num).toDouble());
      }
    }
    return c;
  }
}

/// Avisos de capturas sospechosas: un egreso u otro ingreso > 2000 ml en
/// una hora suele ser un cero de más.
List<Hallazgo> validarLiquidos(ControlLiquidos c, HorarioJornada h) => [
      for (final col in h.columnas)
        for (final con in ConceptoLiquido.values)
          if (c.celda(col, con) > 2000)
            Hallazgo(con.rubro, '${con.nombre} columna $col',
                '${c.celda(col, con)} ml en una hora; revise la captura', Severidad.advertencia),
    ];
