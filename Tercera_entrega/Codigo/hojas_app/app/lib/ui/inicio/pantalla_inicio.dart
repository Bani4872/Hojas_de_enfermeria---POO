import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../estado/proveedores.dart';
import '../../estado/tema.dart';
import '../comun/selector_tema.dart';
import '../comun/utilidades.dart';
import '../hoja/pantalla_hoja.dart';
import '../impresion/imprimir.dart';

/// Pantalla principal: un paciente por pestaña (RF-02).
class PantallaInicio extends ConsumerWidget {
  const PantallaInicio({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hojas = ref.watch(hojasProvider);
    final perfil = ref.watch(perfilProvider);
    final turno = turnoActual();

    return hojas.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('No se pudo abrir la base de datos:\n$e'))),
      data: (lista) => DefaultTabController(
        // La llave cambia con la cantidad de pestañas para reiniciar el control.
        key: ValueKey(lista.length),
        length: lista.length,
        child: Scaffold(
          appBar: AppBar(
            title: Row(children: [
              const Text('Mis pacientes'),
              const SizedBox(width: 12),
              EtiquetaTurno(turno),
            ]),
            actions: [
              IconButton(
                tooltip: 'Modo claro u oscuro',
                icon: Icon(iconoModoTema(ref.watch(modoTemaProvider))),
                onPressed: () => elegirModoTema(context),
              ),
              IconButton(
                tooltip: 'Mi perfil y firma',
                icon: const Icon(Icons.account_circle),
                onPressed: () => context.push('/perfil'),
              ),
              PopupMenuButton<String>(
                onSelected: (op) {
                  switch (op) {
                    case 'enviar':
                      context.push('/enviar');
                    case 'recibir':
                      context.push('/recibir');
                    case 'imprimir':
                      imprimirVarias(context, ref, lista);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'enviar', child: Text('Entregar turno (enviar por QR)')),
                  PopupMenuItem(value: 'recibir', child: Text('Recibir turno (escanear QR)')),
                  PopupMenuItem(value: 'imprimir', child: Text('Imprimir varias hojas')),
                ],
              ),
            ],
            bottom: lista.isEmpty
                ? null
                : TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      for (final h in lista)
                        Tab(text: 'Cama ${h.ficha.cama}${h.jornada.isBefore(horario.jornadaDe(DateTime.now())) ? ' (ayer)' : ''}'),
                    ],
                  ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.push('/nueva'),
            icon: const Icon(Icons.person_add),
            label: const Text('Nuevo paciente'),
          ),
          body: Column(children: [
            if (perfil == null)
              MaterialBanner(
                leading: const Icon(Icons.draw),
                content: const Text('Registre su nombre, cédula y firma para firmar con un toque.'),
                actions: [
                  TextButton(onPressed: () => context.push('/perfil'), child: const Text('Registrar')),
                ],
              ),
            Expanded(
              child: lista.isEmpty
                  ? const Center(
                      child: Vacio('Sin pacientes.\nRegistre uno con "Nuevo paciente" '
                          'o reciba las hojas del turno anterior por QR (menú ⋮).'),
                    )
                  : TabBarView(children: [for (final h in lista) ContenidoHoja(hoja: h)]),
            ),
          ]),
        ),
      ),
    );
  }
}
