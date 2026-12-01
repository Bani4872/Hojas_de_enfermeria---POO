import 'package:hojas_core/hojas_core.dart';
import 'package:test/test.dart';

import 'ejemplo.dart';

/// Cifrador de prueba que sí cambia los bytes, para comprobar que el codec
/// realmente pasa por el cifrador.
class CifradorXor implements Cifrador {
  @override
  Future<List<int>> cifrar(List<int> d) async => [for (final b in d) b ^ 0x5A];
  @override
  Future<List<int>> descifrar(List<int> d) async => [for (final b in d) b ^ 0x5A];
}

/// Espera que el Future falle con un error de tipo [T].
Future<void> fallaCon<T extends Object>(Future<Object?> f) async {
  try {
    await f;
  } on T {
    return;
  }
  throw StateError('Se esperaba un error $T');
}

PaqueteTransferencia lote(int n) => PaqueteTransferencia(
      emisor: 'Enf TM',
      creado: inicio,
      hojas: [for (var i = 0; i < n; i++) hojaCompleta()],
    );

void main() {
  final codec = CodecTransferencia(CifradorXor(), tamanoFragmento: 300);

  test('CRC32 conocido', () {
    expect(Crc32.calcular('123456789'.codeUnits), 0xCBF43926);
  });

  test('lote de 1 a 10 hojas', () {
    expect(() => lote(0), throwsArgumentError);
    expect(() => lote(11), throwsArgumentError);
    expect(lote(10).hojas, hasLength(10));
  });

  test('ida y vuelta en desorden y con repetidos', () async {
    final p = lote(3);
    final cod = await codec.codificar(p);
    expect(cod.fragmentos.length, greaterThan(1));

    final r = ReensambladorQr(codec);
    final orden = cod.fragmentos.reversed.toList();
    expect(r.agregar(orden.first), isTrue);
    expect(r.agregar(orden.first), isFalse); // repetido
    for (final f in orden.skip(1)) {
      r.agregar(f);
    }
    expect(r.completo, isTrue);

    final (recibido, codigo) = await r.terminar();
    expect(codigo, cod.codigoVerificacion);
    expect(recibido.id, p.id);
    expect(recibido.toJson(), equals(p.toJson()));
  });

  test('comprime: 10 hojas caben en pocos QR', () async {
    final cod = await const CodecTransferencia(CifradorNulo()).codificar(lote(10));
    // Hojas casi idénticas comprimen muy bien; con datos reales serán más.
    expect(cod.fragmentos.length, lessThan(15));
  });

  test('avisa qué fragmentos faltan', () async {
    final cod = await codec.codificar(lote(2));
    final r = ReensambladorQr(codec)..agregar(cod.fragmentos.first);
    expect(r.faltantes, equals([for (var i = 1; i < cod.fragmentos.length; i++) i]));
    await fallaCon<StateError>(r.terminar());
  });

  test('rechaza QR ajenos y de otro lote', () async {
    final a = await codec.codificar(lote(1));
    final b = await codec.codificar(lote(1));
    final r = ReensambladorQr(codec)..agregar(a.fragmentos.first);
    expect(() => r.agregar('https://ejemplo.com'), throwsFormatException);
    expect(() => r.agregar(b.fragmentos.first), throwsFormatException);
  });

  test('detecta datos alterados', () async {
    final cod = await codec.codificar(lote(1));
    final f = cod.fragmentos.first;
    final i = f.length - 5;
    final alterado = f.replaceRange(i, i + 1, f[i] == 'A' ? 'B' : 'A');
    final r = ReensambladorQr(codec)..agregar(alterado);
    for (final x in cod.fragmentos.skip(1)) {
      r.agregar(x);
    }
    await fallaCon<FormatException>(r.terminar());
  });

  test('las firmas viajan con el lote', () async {
    final p = PaqueteTransferencia(
        emisor: 'Enf TM', creado: inicio, hojas: [hojaCompleta()], firmas: {'firma-Enf TM': 'iVBORw0'});
    expect(p.firmasUsadas, containsAll(['firma-Enf TM', 'firma-Enf TV', 'firma-Enf TN']));
    final r = ReensambladorQr(codec);
    for (final f in (await codec.codificar(p)).fragmentos) {
      r.agregar(f);
    }
    final (recibido, _) = await r.terminar();
    expect(recibido.firmas, equals({'firma-Enf TM': 'iVBORw0'}));
  });
}
