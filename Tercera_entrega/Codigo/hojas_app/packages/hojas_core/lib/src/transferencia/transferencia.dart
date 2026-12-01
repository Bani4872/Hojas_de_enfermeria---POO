import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math';

import '../comun/json.dart';
import '../hospitalizacion/hoja_hospitalizacion.dart';
import 'crc32.dart';

/// Cifrado del paquete (RNF-04). La app debe implementarlo con cifrado
/// autenticado, p. ej. AES-256-GCM del paquete `cryptography`, para que la
/// cámara del teléfono u otra app no pueda leer los QR.
abstract interface class Cifrador {
  Future<List<int>> cifrar(List<int> datos);

  /// Debe lanzar una excepción si los datos fueron alterados.
  Future<List<int>> descifrar(List<int> datos);
}

/// ⚠️ SOLO PARA PRUEBAS. No cifra nada.
class CifradorNulo implements Cifrador {
  const CifradorNulo();
  @override
  Future<List<int>> cifrar(List<int> datos) async => datos;
  @override
  Future<List<int>> descifrar(List<int> datos) async => datos;
}

/// Lote de hojas que pasa de un enfermero a otro en el cambio de turno.
class PaqueteTransferencia {
  PaqueteTransferencia({
    required this.emisor,
    required this.creado,
    required this.hojas,
    this.firmas = const {},
    String? id,
  }) : id = id ?? _idAleatorio() {
    if (hojas.isEmpty || hojas.length > maxHojas) {
      throw ArgumentError('Un lote lleva de 1 a $maxHojas hojas (RF-12)');
    }
  }

  static const maxHojas = 10;

  final String id;
  final String emisor;
  final DateTime creado;
  final List<HojaHospitalizacion> hojas;

  /// Firmas usadas en las hojas: firmaId → trazos de la firma (JSON).
  /// Viajan con el lote para que quien recibe pueda imprimirlas (RF-16).
  final Map<String, String> firmas;

  /// Ids de todas las firmas que aparecen en las hojas del lote.
  Set<String> get firmasUsadas => {for (final h in hojas) ...idsDeFirmas(h)};

  Json toJson() => {
        'id': id,
        'emisor': emisor,
        'creado': creado.toIso8601String(),
        'hojas': [for (final h in hojas) h.toJson()],
        'firmas': firmas,
      };

  factory PaqueteTransferencia.fromJson(Json j) => PaqueteTransferencia(
        id: j['id'] as String,
        emisor: j['emisor'] as String,
        creado: aFecha(j['creado']),
        hojas: [for (final h in listaJson(j['hojas'])) HojaHospitalizacion.fromJson(h)],
        firmas: (j['firmas'] as Map<String, Object?>? ?? const {}).cast<String, String>(),
      );

  static String _idAleatorio() {
    final r = Random.secure();
    return List.generate(8, (_) => r.nextInt(16).toRadixString(16)).join();
  }
}

/// Todos los firmaId que aparecen en una hoja (rubros 70, 80, 104, 129, 130).
Set<String> idsDeFirmas(HojaHospitalizacion h) => {
      for (final f in h.plan.responsables.values) f.firmaId,
      if (h.plan.firmaPacienteFamiliar case final f?) f.firmaId,
      for (final m in h.terapeutica.medicamentos) ...m.dobleVerificacion.values.map((f) => f.firmaId),
      for (final n in h.terapeutica.nutricion) ...n.dobleVerificacion.values.map((f) => f.firmaId),
      for (final s in h.terapeutica.soluciones) ...s.dobleVerificacion.values.map((f) => f.firmaId),
    };

/// Paquete ya codificado y partido en textos para QR.
class PaqueteCodificado {
  const PaqueteCodificado(this.fragmentos, this.crc);

  /// Un texto por QR, en orden. La app los muestra en secuencia.
  final List<String> fragmentos;
  final int crc;

  /// Código de 4 dígitos para la confirmación de dos pasos (RF-13):
  /// el receptor lo muestra y el emisor confirma que coincide antes de
  /// borrar sus datos (RNF-05).
  String get codigoVerificacion => codigoDe(crc);

  static String codigoDe(int crc) => (crc % 10000).toString().padLeft(4, '0');
}

/// Convierte paquetes en fragmentos de QR y viceversa.
///
/// Formato de cada fragmento: `HE1|<id>|<i>|<total>|<crc>|<datos>`
/// donde `<datos>` es base64url de: JSON → UTF-8 → gzip → cifrado.
class CodecTransferencia {
  const CodecTransferencia(this.cifrador, {this.tamanoFragmento = 700});

  static const prefijo = 'HE1';

  final Cifrador cifrador;

  /// Caracteres de datos por QR. ~700 se lee bien con cámaras de gama baja.
  final int tamanoFragmento;

  Future<PaqueteCodificado> codificar(PaqueteTransferencia p) async {
    final comprimido = gzip.encode(utf8.encode(jsonEncode(p.toJson())));
    final cifrado = await cifrador.cifrar(comprimido);
    final crc = Crc32.calcular(cifrado);
    final texto = base64Url.encode(cifrado);
    final total = (texto.length / tamanoFragmento).ceil();
    final crcHex = crc.toRadixString(16).padLeft(8, '0');
    return PaqueteCodificado([
      for (var i = 0; i < total; i++)
        '$prefijo|${p.id}|$i|$total|$crcHex|'
            '${texto.substring(i * tamanoFragmento, min((i + 1) * tamanoFragmento, texto.length))}',
    ], crc);
  }

  Future<PaqueteTransferencia> decodificar(List<int> cifrado) async {
    final comprimido = await cifrador.descifrar(cifrado);
    return PaqueteTransferencia.fromJson(
        jsonDecode(utf8.decode(gzip.decode(comprimido))) as Json);
  }
}

/// Junta los fragmentos que va leyendo la cámara, en cualquier orden y
/// aunque se lean repetidos.
class ReensambladorQr {
  ReensambladorQr(this.codec);

  final CodecTransferencia codec;
  String? _id;
  int? _total;
  String? _crcHex;
  final Map<int, String> _partes = {};

  int get recibidos => _partes.length;
  int? get total => _total;
  bool get completo => _total != null && _partes.length == _total;
  double get progreso => _total == null ? 0 : _partes.length / _total!;

  /// Agrega lo que leyó la cámara. Devuelve `true` si era un fragmento nuevo.
  /// Lanza [FormatException] si no es un QR de la app o es de otro lote.
  bool agregar(String leido) {
    final partes = leido.split('|');
    if (partes.length != 6 || partes[0] != CodecTransferencia.prefijo) {
      throw const FormatException('Este QR no es de Hojas de Enfermería');
    }
    final [_, id, iTxt, totalTxt, crcHex, datos] = partes;
    final i = int.parse(iTxt), total = int.parse(totalTxt);
    if (_id == null) {
      _id = id;
      _total = total;
      _crcHex = crcHex;
    } else if (id != _id || total != _total || crcHex != _crcHex) {
      throw const FormatException('Este QR es de otro lote de transferencia');
    }
    if (i < 0 || i >= total) throw FormatException('Índice $i fuera de rango');
    if (_partes.containsKey(i)) return false;
    _partes[i] = datos;
    return true;
  }

  /// Índices que faltan (para mostrar "faltan los QR 3 y 5").
  List<int> get faltantes =>
      _total == null ? const [] : [for (var i = 0; i < _total!; i++) if (!_partes.containsKey(i)) i];

  /// Une, verifica y decodifica. Devuelve el paquete y el código para RF-13.
  Future<(PaqueteTransferencia, String)> terminar() async {
    if (!completo) throw StateError('Faltan fragmentos: $faltantes');
    final texto = [for (var i = 0; i < _total!; i++) _partes[i]!].join();
    final cifrado = base64Url.decode(texto);
    final crc = Crc32.calcular(cifrado);
    if (crc.toRadixString(16).padLeft(8, '0') != _crcHex) {
      throw const FormatException('Datos dañados: vuelva a escanear');
    }
    final paquete = await codec.decodificar(cifrado);
    return (paquete, PaqueteCodificado.codigoDe(crc));
  }
}
