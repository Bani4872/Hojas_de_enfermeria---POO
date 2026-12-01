import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Modo de color elegido por el usuario: automático (igual que el celular),
/// claro u oscuro. Se guarda en el teléfono para la próxima vez.
final modoTemaInicialProvider = Provider<ThemeMode>((ref) => ThemeMode.system);
final modoTemaProvider = NotifierProvider<ModoTemaNotifier, ThemeMode>(ModoTemaNotifier.new);

class ModoTemaNotifier extends Notifier<ThemeMode> {
  static const _clave = 'modo_tema';

  @override
  ThemeMode build() => ref.read(modoTemaInicialProvider);

  Future<void> cambiar(ThemeMode modo) async {
    state = modo;
    await const FlutterSecureStorage().write(key: _clave, value: modo.name);
  }

  /// Lee el modo guardado (se llama en main.dart antes de abrir la app).
  static Future<ThemeMode> leer() async {
    final v = await const FlutterSecureStorage().read(key: _clave);
    return ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
  }
}
