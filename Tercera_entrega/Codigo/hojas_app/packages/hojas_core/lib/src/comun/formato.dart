/// Formatos de texto que exige la guía para la hoja impresa.
abstract final class Formato {
  /// `día / mes / año` con números arábigos: 26/11/2026.
  static String fecha(DateTime? f) => f == null
      ? '-'
      : '${_dos(f.day)}/${_dos(f.month)}/${f.year}';

  /// Hora de 24 h: 08:30.
  static String hora(DateTime? h) =>
      h == null ? '-' : '${_dos(h.hour)}:${_dos(h.minute)}';

  /// Horario de medicamento separado por guiones: `8 – 16 – 24` (rubro 69).
  static String horario(List<int> horas) =>
      horas.isEmpty ? '-' : horas.join(' – ');

  /// Signo explícito para el balance: `+250`, `-120`, `0` (rubro 122).
  static String conSigno(num v) {
    final t = v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
    return v > 0 ? '+$t' : t;
  }

  /// Instrucción general 3: casilla sin usar se cierra con guion.
  static String celda(Object? valor) {
    if (valor == null) return '-';
    final t = valor.toString().trim();
    return t.isEmpty ? '-' : t;
  }

  static String _dos(int n) => n.toString().padLeft(2, '0');
}
