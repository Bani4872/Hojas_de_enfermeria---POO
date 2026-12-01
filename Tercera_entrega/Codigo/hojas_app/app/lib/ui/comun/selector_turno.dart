import 'package:flutter/material.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';

/// Botones TM / TV / TN. Muchos apartados del formato tienen una casilla por
/// turno; con esto el enfermero elige cuál está viendo (por defecto, el
/// actual).
class SelectorTurno extends StatelessWidget {
  const SelectorTurno({super.key, required this.turno, required this.alCambiar});
  final Turno turno;
  final ValueChanged<Turno> alCambiar;

  @override
  Widget build(BuildContext context) => SegmentedButton<Turno>(
        segments: [
          for (final t in Turno.values)
            ButtonSegment(
              value: t,
              label: Text(t.abreviatura),
              icon: Icon(Icons.circle, size: 12, color: colorDe(t.tinta)),
            ),
        ],
        selected: {turno},
        onSelectionChanged: (s) => alCambiar(s.first),
        showSelectedIcon: false,
      );
}
