import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hojas_core/hojas_core.dart';

/// Datos del enfermero que usa el teléfono. Se piden una vez y se usan para
/// firmar con un solo botón (RF-11, RF-16) y para la bitácora.
class Perfil {
  const Perfil({
    required this.nombre,
    required this.cedula,
    required this.categoria,
    required this.firmaId,
  });

  final String nombre;
  final String cedula;

  /// Categoría laboral (ej. Enfermera General, Especialista).
  final String categoria;

  /// Id de la imagen de firma en el almacén de firmas.
  final String firmaId;

  Firma firmar(DateTime cuando) =>
      Firma(nombre: nombre, cedula: cedula, firmaId: firmaId, fecha: cuando);

  Map<String, Object?> toJson() =>
      {'nombre': nombre, 'cedula': cedula, 'categoria': categoria, 'firmaId': firmaId};

  factory Perfil.fromJson(Map<String, Object?> j) => Perfil(
        nombre: j['nombre']! as String,
        cedula: j['cedula']! as String,
        categoria: j['categoria']! as String,
        firmaId: j['firmaId']! as String,
      );
}

/// El perfil se guarda en el almacenamiento seguro del sistema.
class AlmacenPerfil {
  const AlmacenPerfil(this._seguro);
  final FlutterSecureStorage _seguro;
  static const _clave = 'perfil';

  Future<Perfil?> leer() async {
    final t = await _seguro.read(key: _clave);
    return t == null ? null : Perfil.fromJson(jsonDecode(t) as Map<String, Object?>);
  }

  Future<void> guardar(Perfil p) => _seguro.write(key: _clave, value: jsonEncode(p.toJson()));
}
