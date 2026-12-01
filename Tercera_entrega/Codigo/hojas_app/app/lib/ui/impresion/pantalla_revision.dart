import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hojas_core/hojas_core.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../estado/proveedores.dart';
import '../../pdf/generador_pdf.dart';
import '../comun/campos.dart';
import '../comun/hallazgos.dart';
import '../comun/utilidades.dart';
import '../hoja/secciones.dart';
import 'imprimir.dart';

/// Revisión antes de imprimir (RF-09), vista de la hoja (RNF-01),
/// impresión (RF-07) y verificación en dos pasos (RF-19).
class PantallaRevision extends ConsumerWidget {
  const PantallaRevision({super.key, required this.hojaId});
  final String hojaId;

  Future<void> _imprimir(BuildContext context, WidgetRef ref, HojaHospitalizacion hoja, List<Hallazgo> h) async {
    if (h.isNotEmpty &&
        !await confirmar(
          context,
          h.tieneErrores ? 'La hoja tiene datos por corregir' : 'Hay apartados sin registrar',
          '${h.errores.length} por corregir y ${h.advertencias.length} pendientes. '
              'En la hoja impresa las casillas vacías se cierran con guion.',
          si: 'Imprimir de todos modos',
        )) {
      return;
    }
    await imprimirHojas(ref, [hoja]);
    if (context.mounted) await confirmarImpresion(context, ref, [hoja]);
  }

  /// Segundo paso: otra persona (jefe de servicio, por ejemplo) confirma que
  /// la hoja impresa está en el expediente. Después se borra del teléfono.
  Future<void> _verificar(BuildContext context, WidgetRef ref, HojaHospitalizacion hoja) async {
    final nombre = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verificación post-impresión'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Confirme que la hoja impresa está completa, firmada y en el expediente. '
              'Después se borrará de este teléfono (RNF-05).'),
          espacio,
          CampoTexto(controlador: nombre, etiqueta: 'Nombre de quien verifica'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Verificar y borrar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (nombre.text.trim().isEmpty) {
      avisar(context, 'Escriba el nombre de quien verifica');
      return;
    }
    hoja.finalizar(nombre.text.trim(), DateTime.now());
    await ref.read(hojasProvider.notifier).guardar(hoja);
    await ref.read(hojasProvider.notifier).limpiarVencidas();
    if (context.mounted) {
      avisar(context, 'Hoja finalizada y borrada del teléfono');
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoja = verHoja(ref, hojaId);
    if (hoja == null) return const Scaffold(body: Center(child: Text('Hoja no encontrada')));
    final ahora = DateTime.now();
    final hallazgos = const ValidadorImpresion().revisar(hoja, ahora: ahora, turnos: turnosTranscurridos(hoja, ahora));
    final esquema = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Revisar e imprimir')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(
          color: hallazgos.isEmpty
              ? esquema.primaryContainer
              : hallazgos.tieneErrores
                  ? esquema.errorContainer
                  : esquema.tertiaryContainer,
          child: ListTile(
            leading: Icon(hallazgos.isEmpty ? Icons.check_circle : Icons.warning_amber, size: 36),
            title: Text(hallazgos.isEmpty
                ? 'La hoja está completa'
                : '${hallazgos.errores.length} por corregir · ${hallazgos.advertencias.length} pendientes'),
            subtitle: const Text('Se revisan los turnos que ya empezaron (RF-09)'),
          ),
        ),
        for (final s in Seccion.values)
          if (s.de(hallazgos) case final lista when lista.isNotEmpty)
            ExpansionTile(
              leading: Icon(s.icono),
              title: Text(s.titulo),
              subtitle: Text('${lista.length} avisos'),
              children: [
                ListaHallazgos(lista, compacta: true),
                TextButton(
                  onPressed: () => context.push('/hoja/${hoja.id}/seccion/${s.name}'),
                  child: const Text('Ir a la sección'),
                ),
              ],
            ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _VistaHoja(hoja: hoja))),
          icon: const Icon(Icons.visibility),
          label: const Text('Ver la hoja como se imprimirá'),
        ),
        const SizedBox(height: 8),
        if (hoja.estado == EstadoHoja.abierta)
          FilledButton.icon(
            onPressed: () => _imprimir(context, ref, hoja, hallazgos),
            icon: const Icon(Icons.print),
            label: const Text('Imprimir'),
          ),
        if (hoja.estado == EstadoHoja.impresa) ...[
          OutlinedButton.icon(
            onPressed: () => imprimirHojas(ref, [hoja]),
            icon: const Icon(Icons.print),
            label: const Text('Reimprimir'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _verificar(context, ref, hoja),
            icon: const Icon(Icons.verified_user),
            label: const Text('Verificación post-impresión (paso 2)'),
          ),
        ],
        const SizedBox(height: 16),
        ExpansionTile(
          leading: const Icon(Icons.history),
          title: const Text('Bitácora de cambios'),
          subtitle: Text('${hoja.bitacora.length} registros (rastreabilidad NOM-004)'),
          children: [
            for (final b in hoja.bitacora.reversed)
              ListTile(
                dense: true,
                title: Text(b.accion),
                subtitle: Text('${b.autor} · ${Formato.fecha(b.fecha)} ${Formato.hora(b.fecha)}'),
              ),
          ],
        ),
        const SizedBox(height: 32),
      ]),
    );
  }
}

/// Vista de la hoja tal como se imprime (RNF-01).
class _VistaHoja extends ConsumerWidget {
  const _VistaHoja({required this.hoja});
  final HojaHospitalizacion hoja;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text('Hoja · Cama ${hoja.ficha.cama}')),
        body: PdfPreview(
          build: (PdfPageFormat _) => GeneradorPdf.generar([hoja], ref.read(firmasProvider)),
          canChangeOrientation: false,
          canChangePageFormat: false,
          canDebug: false,
          allowSharing: false,
          allowPrinting: false,
          pdfFileName: 'hoja_${hoja.ficha.cama}.pdf',
        ),
      );
}
