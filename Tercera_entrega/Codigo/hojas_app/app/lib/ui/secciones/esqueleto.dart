import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../estado/proveedores.dart';
import '../comun/hallazgos.dart';
import '../hoja/secciones.dart';

/// Estructura común de todas las pantallas de sección:
/// barra con el título y el paciente, aviso si la hoja ya está bloqueada,
/// y un botón con los pendientes de esa sección (RF-09 en vivo).
class EsqueletoSeccion extends ConsumerWidget {
  const EsqueletoSeccion({
    super.key,
    required this.hojaId,
    required this.seccion,
    required this.cuerpo,
    this.botonFlotante,
    this.inferior,
  });

  final String hojaId;
  final Seccion seccion;
  final Widget Function(HojaHospitalizacion hoja) cuerpo;
  final Widget? botonFlotante;

  /// Para pestañas (TabBar) bajo el título.
  final PreferredSizeWidget? inferior;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoja = verHoja(ref, hojaId);
    if (hoja == null) {
      return const Scaffold(body: Center(child: Text('Hoja no encontrada')));
    }
    final ahora = DateTime.now();
    final pendientes = seccion.de(const ValidadorImpresion()
        .revisar(hoja, ahora: ahora, turnos: turnosTranscurridos(hoja, ahora)));

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(seccion.titulo),
          Text('Cama ${hoja.ficha.cama} · ${hoja.ficha.nombre}',
              style: Theme.of(context).textTheme.bodySmall),
        ]),
        bottom: inferior,
        actions: [
          if (pendientes.isNotEmpty)
            IconButton(
              tooltip: 'Pendientes de esta sección',
              icon: Badge(
                label: Text('${pendientes.length}'),
                backgroundColor: pendientes.tieneErrores ? null : const Color(0xFFE65100),
                child: const Icon(Icons.checklist),
              ),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => SafeArea(
                  child: SingleChildScrollView(child: ListaHallazgos(pendientes)),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: hoja.estado == EstadoHoja.abierta ? botonFlotante : null,
      body: Column(children: [
        if (hoja.estado != EstadoHoja.abierta)
          MaterialBanner(
            leading: const Icon(Icons.lock),
            content: const Text('La hoja ya fue impresa: solo lectura.'),
            actions: [Container()],
          ),
        Expanded(child: cuerpo(hoja)),
      ]),
    );
  }
}
