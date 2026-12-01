import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../estado/tema.dart';

/// Ícono que corresponde a cada modo.
IconData iconoModoTema(ThemeMode m) => switch (m) {
      ThemeMode.system => Icons.brightness_auto,
      ThemeMode.light => Icons.light_mode,
      ThemeMode.dark => Icons.dark_mode,
    };

/// Hoja inferior para elegir modo automático, claro u oscuro.
Future<void> elegirModoTema(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => Consumer(builder: (context, ref, _) {
        final actual = ref.watch(modoTemaProvider);
        const opciones = [
          (ThemeMode.system, 'Automático (como el celular)'),
          (ThemeMode.light, 'Claro'),
          (ThemeMode.dark, 'Oscuro (recomendado de noche)'),
        ];
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Apariencia', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final (modo, texto) in opciones)
              ListTile(
                leading: Icon(iconoModoTema(modo)),
                title: Text(texto),
                trailing: actual == modo ? const Icon(Icons.check) : null,
                selected: actual == modo,
                onTap: () {
                  ref.read(modoTemaProvider.notifier).cambiar(modo);
                  Navigator.pop(context);
                },
              ),
            const SizedBox(height: 8),
          ]),
        );
      }),
    );
