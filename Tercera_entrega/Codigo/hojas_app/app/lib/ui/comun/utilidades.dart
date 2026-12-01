import 'package:flutter/material.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';

/// Mensaje corto en la parte inferior de la pantalla.
void avisar(BuildContext context, String mensaje) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mensaje)));
}

/// Pregunta Sí / No. Devuelve `true` solo si el usuario confirma.
Future<bool> confirmar(BuildContext context, String titulo, String mensaje,
    {String si = 'Aceptar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: Text(mensaje),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(si)),
      ],
    ),
  );
  return r ?? false;
}

/// Número sin ".0" innecesario: 75.0 → "75", 1.6 → "1.6".
String num2(num? v, {int decimales = 1}) {
  if (v == null) return '-';
  if (v == v.roundToDouble()) return v.round().toString();
  return v.toStringAsFixed(decimales);
}

double? leerDecimal(String t) => double.tryParse(t.trim().replaceAll(',', '.'));
int? leerEntero(String t) => int.tryParse(t.trim());

/// Selector de fecha en español.
Future<DateTime?> elegirFecha(BuildContext context, {DateTime? inicial, DateTime? primera}) =>
    showDatePicker(
      context: context,
      initialDate: inicial ?? DateTime.now(),
      firstDate: primera ?? DateTime(1900),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );

/// Selector de fecha y hora.
Future<DateTime?> elegirFechaHora(BuildContext context, {DateTime? inicial}) async {
  final base = inicial ?? DateTime.now();
  final f = await elegirFecha(context, inicial: base);
  if (f == null || !context.mounted) return null;
  final h = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
  if (h == null) return null;
  return DateTime(f.year, f.month, f.day, h.hour, h.minute);
}

/// Etiqueta de turno con su color de tinta: "TM", "TV", "TN".
class EtiquetaTurno extends StatelessWidget {
  const EtiquetaTurno(this.turno, {super.key});
  final Turno turno;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: colorDe(turno.tinta),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(turno.abreviatura,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      );
}

/// Título de un bloque dentro de una sección, con su número de rubro.
class TituloRubro extends StatelessWidget {
  const TituloRubro(this.texto, {super.key, this.rubros});
  final String texto;
  final String? rubros;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(children: [
        Expanded(child: Text(texto, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
        if (rubros != null)
          Text('Rubro $rubros', style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.outline)),
      ]),
    );
  }
}

/// Mensaje cuando una lista está vacía.
class Vacio extends StatelessWidget {
  const Vacio(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(texto,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.outline)),
      );
}
