import 'package:flutter/material.dart';
import 'package:hojas_core/hojas_core.dart';

/// Color de Flutter para una tinta de la guía.
Color colorDe(Tinta t) => Color(t.argb);

/// Tema Material 3 que toma el color del turno: azul (TM), verde (TV) o
/// rojo (TN). Así el enfermero ve de un vistazo con qué "tinta" escribe.
///
/// Botones y campos más grandes que lo normal: el antecedente del ISSSTE
/// fracasó por ser difícil de ver e incómodo.
ThemeData temaPara(Turno turno, Brightness brillo) {
  final esquema = ColorScheme.fromSeed(seedColor: colorDe(turno.tinta), brightness: brillo);
  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    visualDensity: VisualDensity.standard,
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
    chipTheme: const ChipThemeData(labelPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
    listTileTheme: const ListTileThemeData(minVerticalPadding: 10),
  );
}

/// Colores del semáforo de las escalas.
Color colorSemaforo(Semaforo? s, ColorScheme esquema) => switch (s) {
      Semaforo.verde => const Color(0xFF2E7D32),
      Semaforo.amarillo => const Color(0xFFF9A825),
      Semaforo.rojo => const Color(0xFFC62828),
      null => esquema.outline,
    };

/// Color por severidad de un hallazgo.
Color colorSeveridad(Severidad s, ColorScheme esquema) => switch (s) {
      Severidad.error => esquema.error,
      Severidad.advertencia => const Color(0xFFE65100),
      Severidad.info => esquema.primary,
    };
