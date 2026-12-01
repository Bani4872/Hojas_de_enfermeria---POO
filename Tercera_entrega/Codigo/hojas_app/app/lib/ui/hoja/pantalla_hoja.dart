import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';
import '../../datos/almacenamiento.dart';
import '../../estado/proveedores.dart';
import '../comun/utilidades.dart';
import 'secciones.dart';

/// Hoja de un paciente abierta sola (ruta /hoja/:id).
class PantallaHoja extends ConsumerWidget {
  const PantallaHoja({super.key, required this.hojaId});
  final String hojaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoja = verHoja(ref, hojaId);
    if (hoja == null) return const Scaffold(body: Center(child: Text('Hoja no encontrada')));
    return Scaffold(
      appBar: AppBar(title: Text(hoja.ficha.nombre)),
      body: ContenidoHoja(hoja: hoja),
    );
  }
}

/// Resumen del paciente + menú de secciones con su avance. Se usa dentro de
/// cada pestaña de la pantalla de inicio y en /hoja/:id.
class ContenidoHoja extends ConsumerWidget {
  const ContenidoHoja({super.key, required this.hoja});
  final HojaHospitalizacion hoja;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ahora = DateTime.now();
    final hallazgos = const ValidadorImpresion()
        .revisar(hoja, ahora: ahora, turnos: turnosTranscurridos(hoja, ahora));
    final f = hoja.ficha;
    final t = Theme.of(context);
    final restante = const PoliticaRetencion().tiempoRestante(hoja, ahora);

    return ListView(padding: const EdgeInsets.all(12), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.nombre, style: t.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Cama ${f.cama} · ${_edad(f, ahora)} · ${f.servicio}'),
            Text('Dx: ${f.diagnosticoMedico}'),
            const SizedBox(height: 4),
            Text('Alergias: ${f.alergias.isEmpty ? '-' : f.alergias}',
                style: TextStyle(color: colorDe(Tinta.rojo), fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Jornada ${Formato.fecha(hoja.jornada)} · Día de estancia ${f.diasEstancia(ahora)}',
                style: t.textTheme.bodySmall),
            if (hoja.estado != EstadoHoja.abierta)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Chip(
                  avatar: const Icon(Icons.lock, size: 18),
                  label: Text(hoja.estado == EstadoHoja.impresa
                      ? 'Impresa: falta verificación'
                      : 'Finalizada'),
                ),
              ),
            if (restante < const Duration(hours: 12) && hoja.estado != EstadoHoja.finalizada)
              Text('Se borrará en ${restante.inHours} h si no se imprime (RF-19)',
                  style: TextStyle(color: t.colorScheme.error)),
          ]),
        ),
      ),
      for (final s in Seccion.values) _TarjetaSeccion(hoja: hoja, seccion: s, hallazgos: s.de(hallazgos)),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: () => context.push('/hoja/${hoja.id}/revision'),
        icon: const Icon(Icons.print),
        label: const Text('Revisar e imprimir'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => _nuevaJornada(context, ref),
        icon: const Icon(Icons.next_plan),
        label: const Text('Iniciar la siguiente jornada de este paciente'),
      ),
      const SizedBox(height: 24),
    ]);
  }

  /// Crea la hoja del día siguiente con la ficha, los dispositivos que siguen
  /// instalados, los medicamentos indicados y la dieta (sin registros del día).
  Future<void> _nuevaJornada(BuildContext context, WidgetRef ref) async {
    final siguiente = hoja.jornada.add(const Duration(days: 1));
    final existe = ref
        .read(hojasProvider)
        .valueOrNull
        ?.any((h) => h.ficha.numExpediente == hoja.ficha.numExpediente && h.jornada == siguiente);
    if (existe ?? false) {
      avisar(context, 'Ya existe la hoja del ${Formato.fecha(siguiente)}');
      return;
    }
    final ok = await confirmar(context, 'Nueva jornada',
        'Se creará la hoja del ${Formato.fecha(siguiente)} copiando la ficha, dispositivos instalados, medicamentos y dieta.',
        si: 'Crear');
    if (!ok) return;
    final nueva = HojaHospitalizacion(
      id: idAleatorio(),
      jornada: siguiente,
      ficha: FichaIdentificacion.fromJson(hoja.ficha.toJson()),
    );
    final autor = ref.read(perfilProvider)?.nombre ?? 'Sin perfil';
    nueva.editar(autor, 'Creación (continúa jornada ${Formato.fecha(hoja.jornada)})', (n) {
      for (final a in hoja.dispositivos.accesos.where((a) => a.fechaRetiro == null)) {
        n.dispositivos.accesos.add(AccesoVenoso.fromJson(a.toJson())..maddox = null);
      }
      for (final s in hoja.dispositivos.sondas.where((s) => s.fechaRetiro == null)) {
        n.dispositivos.sondas.add(SondaDrenaje.fromJson(s.toJson()));
      }
      for (final m in hoja.terapeutica.medicamentos) {
        n.terapeutica.medicamentos.add(Medicamento(
            nombreGenerico: m.nombreGenerico,
            dosis: m.dosis,
            via: m.via,
            frecuencia: m.frecuencia,
            horario: m.horario));
      }
      n.dieta = Dieta(indicacion: hoja.dieta.indicacion, conColaciones: hoja.dieta.conColaciones);
    });
    await ref.read(hojasProvider.notifier).guardar(nueva);
    if (context.mounted) avisar(context, 'Hoja del ${Formato.fecha(siguiente)} creada');
  }
}

class _TarjetaSeccion extends StatelessWidget {
  const _TarjetaSeccion({required this.hoja, required this.seccion, required this.hallazgos});
  final HojaHospitalizacion hoja;
  final Seccion seccion;
  final List<Hallazgo> hallazgos;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final errores = hallazgos.errores.length;
    final (icono, color, texto) = hallazgos.isEmpty
        ? (Icons.check_circle, const Color(0xFF2E7D32), 'Completo')
        : errores > 0
            ? (Icons.error, esquema.error, '$errores por corregir')
            : (Icons.pending, const Color(0xFFE65100), '${hallazgos.length} pendientes');
    return Card(
      child: ListTile(
        leading: Icon(seccion.icono, size: 32),
        title: Text(seccion.titulo),
        subtitle: Text('${seccion.descripcion}\nRubros ${seccion.rubros}'),
        isThreeLine: true,
        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icono, color: color),
          Text(texto, style: TextStyle(color: color, fontSize: 11)),
        ]),
        onTap: () => context.push('/hoja/${hoja.id}/seccion/${seccion.name}'),
      ),
    );
  }
}

/// Edad como texto ("45 años" o "6/12"), sin fallar con datos incompletos.
String _edad(FichaIdentificacion f, DateTime ahora) {
  try {
    final e = f.edad(ahora);
    if (e == null) return 'edad -';
    return e.contains('/') ? e : '$e años';
  } on ArgumentError {
    return 'edad -';
  }
}
