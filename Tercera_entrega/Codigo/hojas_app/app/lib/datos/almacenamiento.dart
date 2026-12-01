import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hojas_core/hojas_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

/// Firmas a mano (RF-10), guardadas como trazos en JSON (ver
/// `TrazosFirma`). Se guardan aparte de las hojas porque una misma firma se
/// usa en muchas casillas (RF-11).
abstract interface class AlmacenFirmas {
  Future<void> guardarFirma(String id, String trazosJson);
  Future<String?> firma(String id);
}

/// Base de datos local cifrada con SQLCipher (RNF-03 offline, RNF-07 cifrado
/// en reposo). Cada hoja se guarda como un JSON completo: así no hace falta
/// una tabla por cada sección del formato.
class BaseDatosCifrada implements RepositorioHojas, AlmacenFirmas {
  BaseDatosCifrada._(this._db);
  final Database _db;

  static const _nombreLlave = 'llave_bd';

  /// Abre (o crea) la base. La contraseña es aleatoria y vive en el
  /// almacenamiento seguro del sistema (Keychain en iOS, Keystore en Android).
  static Future<BaseDatosCifrada> abrir(FlutterSecureStorage seguro) async {
    var llave = await seguro.read(key: _nombreLlave);
    if (llave == null) {
      llave = idAleatorio(longitud: 64);
      await seguro.write(key: _nombreLlave, value: llave);
    }
    final ruta = p.join(await getDatabasesPath(), 'hojas_enfermeria.db');
    final db = await openDatabase(
      ruta,
      password: llave,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE hojas (id TEXT PRIMARY KEY, json TEXT NOT NULL)');
        await db.execute('CREATE TABLE firmas (id TEXT PRIMARY KEY, trazos TEXT NOT NULL)');
      },
      // Al borrar, SQLite sobreescribe con ceros en vez de solo marcar como
      // libre: no quedan restos de la hoja en el archivo (RNF-05).
      onOpen: (db) => db.rawQuery('PRAGMA secure_delete = ON'),
    );
    return BaseDatosCifrada._(db);
  }

  @override
  Future<void> guardar(HojaHospitalizacion hoja) => _db.insert(
        'hojas',
        {'id': hoja.id, 'json': jsonEncode(hoja.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  @override
  Future<HojaHospitalizacion?> obtener(String id) async {
    final filas = await _db.query('hojas', where: 'id = ?', whereArgs: [id]);
    return filas.isEmpty ? null : _leer(filas.first);
  }

  @override
  Future<List<HojaHospitalizacion>> listar() async =>
      [for (final f in await _db.query('hojas')) _leer(f)];

  @override
  Future<void> eliminar(String id) => _db.delete('hojas', where: 'id = ?', whereArgs: [id]);

  HojaHospitalizacion _leer(Map<String, Object?> fila) =>
      HojaHospitalizacion.fromJson(jsonDecode(fila['json']! as String) as Map<String, Object?>);

  @override
  Future<void> guardarFirma(String id, String trazosJson) => _db.insert(
        'firmas',
        {'id': id, 'trazos': trazosJson},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  @override
  Future<String?> firma(String id) async {
    final filas = await _db.query('firmas', where: 'id = ?', whereArgs: [id]);
    return filas.isEmpty ? null : filas.first['trazos']! as String;
  }
}

/// Versión en memoria, para pruebas y para el modo de demostración.
class AlmacenMemoria extends RepositorioHojasMemoria implements AlmacenFirmas {
  final Map<String, String> _firmas = {};

  @override
  Future<void> guardarFirma(String id, String trazosJson) async => _firmas[id] = trazosJson;

  @override
  Future<String?> firma(String id) async => _firmas[id];
}

/// Identificador aleatorio en hexadecimal.
String idAleatorio({int longitud = 16}) {
  final r = Random.secure();
  return List.generate(longitud, (_) => r.nextInt(16).toRadixString(16)).join();
}
