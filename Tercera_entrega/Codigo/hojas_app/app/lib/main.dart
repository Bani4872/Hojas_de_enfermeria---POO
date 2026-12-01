import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hojas_core/hojas_core.dart';

import 'app/rutas.dart';
import 'app/tema.dart';
import 'datos/almacenamiento.dart';
import 'datos/perfil.dart';
import 'estado/proveedores.dart';
import 'estado/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Abrir la base de datos cifrada y leer el perfil antes de dibujar nada.
  const seguro = FlutterSecureStorage();
  final bd = await BaseDatosCifrada.abrir(seguro);
  const almacenPerfil = AlmacenPerfil(seguro);
  final perfil = await almacenPerfil.leer();
  final modoTema = await ModoTemaNotifier.leer();

  // 2. Entregar esas piezas a Riverpod para que cualquier pantalla las use.
  runApp(ProviderScope(
    overrides: [
      repositorioProvider.overrideWithValue(bd),
      firmasProvider.overrideWithValue(bd),
      almacenPerfilProvider.overrideWithValue(almacenPerfil),
      perfilInicialProvider.overrideWithValue(perfil),
      modoTemaInicialProvider.overrideWithValue(modoTema),
    ],
    child: const AppHojas(),
  ));
}

class AppHojas extends ConsumerStatefulWidget {
  const AppHojas({super.key});

  @override
  ConsumerState<AppHojas> createState() => _AppHojasState();
}

class _AppHojasState extends ConsumerState<AppHojas> with WidgetsBindingObserver {
  Turno _turno = turnoActual();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver a primer plano: actualizar el color del turno y borrar hojas
  /// vencidas (RF-19). En iOS las tareas en segundo plano no son confiables.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) {
      setState(() => _turno = turnoActual());
      ref.read(hojasProvider.notifier).limpiarVencidas();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Hojas de Enfermería',
      debugShowCheckedModeBanner: false,
      theme: temaPara(_turno, Brightness.light),
      darkTheme: temaPara(_turno, Brightness.dark),
      themeMode: ref.watch(modoTemaProvider),
      locale: const Locale('es', 'MX'),
      supportedLocales: const [Locale('es', 'MX'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: rutas,
    );
  }
}
