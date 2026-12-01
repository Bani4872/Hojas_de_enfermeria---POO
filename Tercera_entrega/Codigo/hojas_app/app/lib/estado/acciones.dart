import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../ui/comun/utilidades.dart';
import 'proveedores.dart';

/// Toda modificación de una hoja desde la interfaz pasa por aquí:
/// 1. `hoja.editar` revisa que no esté impresa y anota autor y hora en la
///    bitácora (RNF-06).
/// 2. Se guarda en la base cifrada.
/// 3. Si algo falla, se avisa con un mensaje en lugar de cerrar la app.
Future<bool> editarHoja(
  BuildContext context,
  WidgetRef ref,
  HojaHospitalizacion hoja,
  String accion,
  void Function(HojaHospitalizacion h) cambio,
) async {
  final autor = ref.read(perfilProvider)?.nombre ?? 'Sin perfil';
  try {
    hoja.editar(autor, accion, cambio);
  } on Error catch (e) {
    // ArgumentError, RangeError o StateError lanzados por el backend.
    if (context.mounted) avisar(context, mensajeDeError(e));
    return false;
  }
  await ref.read(hojasProvider.notifier).guardar(hoja);
  return true;
}

/// Texto legible de un error del backend.
String mensajeDeError(Object e) => switch (e) {
      ArgumentError(:final message?) => '$message',
      StateError(:final message) => message,
      _ => '$e',
    };
