/// CRC-32 (IEEE 802.3). Detecta datos corruptos o fragmentos mezclados;
/// NO es seguridad (eso lo da el cifrado autenticado).
abstract final class Crc32 {
  static final List<int> _tabla = List<int>.generate(256, (n) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    return c;
  });

  static int calcular(List<int> bytes) {
    var crc = 0xFFFFFFFF;
    for (final b in bytes) {
      crc = _tabla[(crc ^ b) & 0xFF] ^ (crc >> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
