import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';
import 'package:printing/printing.dart';

import '../../estado/proveedores.dart';
import '../../pdf/generador_pdf.dart';
import '../comun/utilidades.dart';

/// Manda el PDF a la impresora con el diálogo nativo (AirPrint en iOS,
/// servicio de impresión en Android). Devuelve `true` si el sistema reporta
/// que se imprimió.
Future<bool> imprimirHojas(WidgetRef ref, List<HojaHospitalizacion> hojas) async {
  final bytes = await GeneradorPdf.generar(hojas, ref.read(firmasProvider));
  return Printing.layoutPdf(
    onLayout: (_) async => bytes,
    name: hojas.length == 1
        ? 'Hoja ${hojas.first.ficha.cama} ${Formato.fecha(hojas.first.jornada)}'
        : 'Hojas de enfermería ${Formato.fecha(DateTime.now())}',
  );
}

/// Después de imprimir: el enfermero confirma que la hoja salió bien antes
/// de bloquearla (primer paso de la verificación, RF-19).
Future<void> confirmarImpresion(BuildContext context, WidgetRef ref, List<HojaHospitalizacion> hojas) async {
  final ok = await confirmar(
    context,
    '¿Se imprimió correctamente?',
    'Al confirmar, ${hojas.length == 1 ? 'la hoja queda bloqueada' : 'las ${hojas.length} hojas quedan bloqueadas'} '
        '(solo lectura) y queda pendiente la verificación final.',
    si: 'Sí, se imprimió bien',
  );
  if (!ok) return;
  final autor = ref.read(perfilProvider)?.nombre ?? 'Sin perfil';
  for (final h in hojas.where((h) => h.estado == EstadoHoja.abierta)) {
    h.marcarImpresa(autor, DateTime.now());
    await ref.read(hojasProvider.notifier).guardar(h);
  }
}

/// Impresión en conjunto (RF-08): elegir cuáles hojas van en la cola.
Future<void> imprimirVarias(BuildContext context, WidgetRef ref, List<HojaHospitalizacion> hojas) async {
  if (hojas.isEmpty) {
    avisar(context, 'No hay hojas para imprimir');
    return;
  }
  final elegidas = await showDialog<Set<String>>(
    context: context,
    builder: (ctx) {
      final sel = {for (final h in hojas) h.id};
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Imprimir ${sel.length} de ${hojas.length} hojas'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(shrinkWrap: true, children: [
              for (final h in hojas)
                CheckboxListTile(
                  value: sel.contains(h.id),
                  title: Text('Cama ${h.ficha.cama} · ${h.ficha.nombre}'),
                  subtitle: Text(Formato.fecha(h.jornada)),
                  onChanged: (v) => setState(() => v == true ? sel.add(h.id) : sel.remove(h.id)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: sel.isEmpty ? null : () => Navigator.pop(ctx, sel), child: const Text('Imprimir')),
          ],
        ),
      );
    },
  );
  if (elegidas == null || !context.mounted) return;
  final lista = hojas.where((h) => elegidas.contains(h.id)).toList();

  // RF-09 también en lote: avisar cuántas hojas tienen errores.
  final ahora = DateTime.now();
  final conErrores = lista
      .where((h) => const ValidadorImpresion().revisar(h, ahora: ahora, turnos: turnosTranscurridos(h, ahora)).tieneErrores)
      .length;
  if (conErrores > 0 &&
      !await confirmar(context, 'Hay hojas incompletas',
          '$conErrores de ${lista.length} hojas tienen datos por corregir (firmas, valores imposibles...). '
          'Revíselas antes para no desperdiciar papel.',
          si: 'Imprimir de todos modos')) {
    return;
  }
  await imprimirHojas(ref, lista);
  if (context.mounted) await confirmarImpresion(context, ref, lista);
}
