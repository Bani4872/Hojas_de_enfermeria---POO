import 'package:cryptography/cryptography.dart';
import 'package:hojas_core/hojas_core.dart';

/// Cifrado de los paquetes de transferencia por QR (RNF-04) con AES-256-GCM.
///
/// GCM es "cifrado autenticado": si alguien altera un solo byte del QR,
/// [descifrar] falla en lugar de devolver datos corruptos.
class CifradorAesGcm implements Cifrador {
  CifradorAesGcm(List<int> llave) : _llave = SecretKey(llave) {
    if (llave.length != 32) throw ArgumentError('La llave debe tener 32 bytes');
  }

  /// Llave compartida por todas las instalaciones de la app, para que dos
  /// teléfonos puedan leerse entre sí sin internet. Así la cámara del
  /// teléfono u otra app no pueden interpretar los QR (RNF-04).
  ///
  /// ⚠️ Limitación conocida: alguien que descompile la app podría extraerla.
  /// Para producción conviene un intercambio de llaves por sesión (ECDH).
  static final llaveApp = <int>[
    0x6b, 0x31, 0xa9, 0x0e, 0x5c, 0xd2, 0x77, 0x18, 0xf4, 0x2a, 0x93, 0x4d, 0xc0, 0x5e, 0x81, 0x3f, //
    0x27, 0xb6, 0x0d, 0xe8, 0x49, 0x9c, 0x13, 0x75, 0xae, 0x62, 0xd7, 0x3b, 0x08, 0xf1, 0x54, 0xc9,
  ];

  final SecretKey _llave;
  final AesGcm _algoritmo = AesGcm.with256bits();

  @override
  Future<List<int>> cifrar(List<int> datos) async {
    // El nonce (número de un solo uso) se genera aleatorio en cada llamada.
    final caja = await _algoritmo.encrypt(datos, secretKey: _llave);
    return caja.concatenation();
  }

  @override
  Future<List<int>> descifrar(List<int> datos) async {
    final caja = SecretBox.fromConcatenation(
      datos,
      nonceLength: _algoritmo.nonceLength,
      macLength: _algoritmo.macAlgorithm.macLength,
    );
    return _algoritmo.decrypt(caja, secretKey: _llave);
  }
}
