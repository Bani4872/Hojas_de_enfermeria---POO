/// Qué tan grave es un hallazgo de validación.
enum Severidad {
  /// Solo informativo.
  info,

  /// El enfermero debe revisarlo, pero puede continuar.
  advertencia,

  /// No se debe imprimir así (valor imposible, firma faltante...).
  error,
}

/// Resultado de una validación. [rubro] es el número del instructivo de la
/// Guía 39, para que el aviso diga exactamente dónde está el problema.
class Hallazgo {
  const Hallazgo(this.rubro, this.campo, this.mensaje, this.severidad);

  final int? rubro;
  final String campo;
  final String mensaje;
  final Severidad severidad;

  bool get esError => severidad == Severidad.error;

  @override
  String toString() =>
      '[${severidad.name}] ${rubro == null ? '' : 'Rubro $rubro · '}$campo: $mensaje';
}

extension ExtHallazgos on Iterable<Hallazgo> {
  bool get tieneErrores => any((h) => h.esError);
  Iterable<Hallazgo> get errores => where((h) => h.esError);
  Iterable<Hallazgo> get advertencias =>
      where((h) => h.severidad == Severidad.advertencia);
  Set<int> get rubros => {for (final h in this) if (h.rubro != null) h.rubro!};
}
