/// Turnos y horario de la jornada según la hoja DM-5-9.
///
/// La jornada va de las 7:00 a las 7:00 del día siguiente. La gráfica de
/// signos vitales y el control de líquidos tienen 24 columnas por hora:
/// 8, 9, …, 24, 1, …, 7.
enum Turno {
  matutino('TM', 'Matutino', Tinta.azul),
  vespertino('TV', 'Vespertino', Tinta.verde),
  nocturno('TN', 'Nocturno', Tinta.rojo);

  const Turno(this.abreviatura, this.nombre, this.tinta);

  final String abreviatura;
  final String nombre;

  /// Color de bolígrafo del turno (instrucción general 2).
  final Tinta tinta;

  /// Letra de las casillas M / V / N del formato.
  String get letra => nombre[0];

  static Turno desdeAbreviatura(String abreviatura) => Turno.values.firstWhere(
        (t) => t.abreviatura == abreviatura,
        orElse: () => throw FormatException('Turno desconocido: $abreviatura'),
      );
}

/// Colores de tinta permitidos por la guía.
enum Tinta {
  azul(0xFF1A47B8),
  verde(0xFF1B7F3B),
  rojo(0xFFC62828);

  const Tinta(this.argb);

  /// Formato `0xAARRGGBB`, igual que `Color` de Flutter y `PdfColor.fromInt`.
  final int argb;
}

/// Horario de la hoja. Los límites de turno se pueden cambiar si una unidad
/// médica usa otros, pero por defecto son 7–14, 14–21 y 21–7.
class HorarioJornada {
  const HorarioJornada({
    this.inicioJornada = 7,
    this.inicioVespertino = 14,
    this.inicioNocturno = 21,
  });

  final int inicioJornada;
  final int inicioVespertino;
  final int inicioNocturno;

  /// Columnas de hora en el orden del formato: 8 … 24, 1 … 7.
  List<int> get columnas =>
      [for (var i = 1; i <= 24; i++) (inicioJornada + i - 1) % 24 + 1];

  /// Columna en la que se anota un registro hecho a cierta hora.
  /// Se redondea hacia arriba: 9:20 → columna 10; 10:00 → columna 10;
  /// 0:00 → columna 24.
  int columnaDe(DateTime momento) {
    var h = momento.hour;
    if (momento.minute > 0 || momento.second > 0) h++;
    if (h == 0) h = 24;
    return h > 24 ? h - 24 : h;
  }

  /// Turno al que pertenece una columna (8–14 TM, 15–21 TV, 22–7 TN).
  Turno turnoDeColumna(int columna) {
    if (columna < 1 || columna > 24) {
      throw RangeError.range(columna, 1, 24, 'columna');
    }
    final posicion = indiceDeColumna(columna); // 0 = columna 8
    final finMatutino = inicioVespertino - inicioJornada; // 7 columnas
    final finVespertino = inicioNocturno - inicioJornada; // 14 columnas
    if (posicion < finMatutino) return Turno.matutino;
    if (posicion < finVespertino) return Turno.vespertino;
    return Turno.nocturno;
  }

  Turno turnoDe(DateTime momento) => turnoDeColumna(columnaDe(momento));

  /// Posición 0-23 de la columna dentro de la jornada (sirve para ordenar).
  int indiceDeColumna(int columna) => (columna - inicioJornada - 1) % 24;

  List<int> columnasDe(Turno turno) =>
      [for (final c in columnas) if (turnoDeColumna(c) == turno) c];

  /// Fecha de la jornada (rubro 2): antes de las 7:00 cuenta como el día anterior.
  DateTime jornadaDe(DateTime momento) {
    final m = momento.subtract(Duration(hours: inicioJornada));
    return DateTime(m.year, m.month, m.day);
  }

  /// Momento en que termina un turno de la jornada dada.
  DateTime finDeTurno(DateTime jornada, Turno turno) {
    final inicio = inicioDe(jornada);
    return switch (turno) {
      Turno.matutino => inicio.add(Duration(hours: inicioVespertino - inicioJornada)),
      Turno.vespertino => inicio.add(Duration(hours: inicioNocturno - inicioJornada)),
      Turno.nocturno => inicio.add(const Duration(hours: 24)),
    };
  }

  /// Momento en que empieza la jornada de una fecha.
  DateTime inicioDe(DateTime jornada) =>
      DateTime(jornada.year, jornada.month, jornada.day, inicioJornada);
}
