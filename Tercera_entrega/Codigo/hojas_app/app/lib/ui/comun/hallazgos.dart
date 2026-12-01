import 'package:flutter/material.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';

/// Lista de avisos del validador, con el número de rubro de la guía.
class ListaHallazgos extends StatelessWidget {
  const ListaHallazgos(this.hallazgos, {super.key, this.compacta = false});
  final List<Hallazgo> hallazgos;
  final bool compacta;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Column(children: [
      for (final h in hallazgos)
        ListTile(
          dense: compacta,
          leading: Icon(
            h.esError ? Icons.error : Icons.warning_amber_rounded,
            color: colorSeveridad(h.severidad, esquema),
          ),
          title: Text('${h.rubro == null ? '' : 'Rubro ${h.rubro} · '}${h.campo}'),
          subtitle: Text(h.mensaje),
        ),
    ]);
  }
}

/// Muestra los avisos antes de guardar algo y pregunta si continuar.
/// Devuelve `true` si no hay avisos o si el usuario decide guardar igual.
Future<bool> revisarAntesDeGuardar(BuildContext context, List<Hallazgo> hallazgos) async {
  if (hallazgos.isEmpty) return true;
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(hallazgos.tieneErrores ? 'Revise la captura' : 'Valores fuera de lo normal'),
      content: SingleChildScrollView(child: ListaHallazgos(hallazgos, compacta: true)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Corregir')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar así')),
      ],
    ),
  );
  return r ?? false;
}
