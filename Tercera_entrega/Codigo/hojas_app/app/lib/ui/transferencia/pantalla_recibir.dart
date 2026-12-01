import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../datos/cifrador_aes.dart';
import '../../estado/proveedores.dart';
import '../comun/utilidades.dart';

/// Recepción de turno: escanear la secuencia de QR, descifrar, mostrar el
/// código de verificación y guardar las hojas (RF-12, RF-13).
class PantallaRecibir extends ConsumerStatefulWidget {
  const PantallaRecibir({super.key});

  @override
  ConsumerState<PantallaRecibir> createState() => _PantallaRecibirState();
}

class _PantallaRecibirState extends ConsumerState<PantallaRecibir> {
  final _codec = CodecTransferencia(CifradorAesGcm(CifradorAesGcm.llaveApp));
  late ReensambladorQr _reensamblador = ReensambladorQr(_codec);
  final _camara = MobileScannerController();
  PaqueteTransferencia? _paquete;
  String? _codigo;
  bool _procesando = false;
  String? _ultimoError;

  @override
  void dispose() {
    _camara.dispose();
    super.dispose();
  }

  Future<void> _detectar(BarcodeCapture captura) async {
    if (_procesando || _paquete != null) return;
    var nuevo = false;
    for (final b in captura.barcodes) {
      final texto = b.rawValue;
      if (texto == null) continue;
      try {
        nuevo |= _reensamblador.agregar(texto);
      } on FormatException catch (e) {
        if (_ultimoError != e.message) {
          _ultimoError = e.message;
          avisar(context, e.message);
        }
      }
    }
    if (nuevo) setState(() {});
    if (!_reensamblador.completo) return;

    _procesando = true;
    try {
      final (paquete, codigo) = await _reensamblador.terminar();
      await _camara.stop();
      if (!mounted) return;
      setState(() {
        _paquete = paquete;
        _codigo = codigo;
      });
    } catch (_) {
      // Datos dañados o cifrado inválido: empezar de nuevo.
      if (!mounted) return;
      avisar(context, 'No se pudo leer el lote. Vuelva a escanear.');
      setState(() => _reensamblador = ReensambladorQr(_codec));
    } finally {
      _procesando = false;
    }
  }

  Future<void> _guardar() async {
    final p = _paquete!;
    final firmas = ref.read(firmasProvider);
    for (final e in p.firmas.entries) {
      await firmas.guardarFirma(e.key, e.value);
    }
    for (final h in p.hojas) {
      await ref.read(hojasProvider.notifier).guardar(h);
    }
    if (mounted) {
      avisar(context, '${p.hojas.length} hoja(s) recibidas de ${p.emisor}');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _paquete;
    return Scaffold(
      appBar: AppBar(title: const Text('Recibir turno')),
      body: p == null ? _escaner() : _resultado(p),
    );
  }

  Widget _escaner() => Column(children: [
        Expanded(child: MobileScanner(controller: _camara, onDetect: _detectar)),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            LinearProgressIndicator(value: _reensamblador.progreso),
            const SizedBox(height: 8),
            Text(_reensamblador.total == null
                ? 'Apunte la cámara a los QR del compañero'
                : 'Leídos ${_reensamblador.recibidos} de ${_reensamblador.total}'),
          ]),
        ),
      ]);

  Widget _resultado(PaqueteTransferencia p) => ListView(padding: const EdgeInsets.all(16), children: [
        Text('Dicte este código al compañero:', style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        Text(_codigo!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displayMedium?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 8)),
        const SizedBox(height: 16),
        Text('Entrega: ${p.emisor}'),
        for (final h in p.hojas)
          ListTile(
            leading: const Icon(Icons.description),
            title: Text('Cama ${h.ficha.cama} · ${h.ficha.nombre}'),
            subtitle: Text('Jornada ${Formato.fecha(h.jornada)}'),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _guardar, icon: const Icon(Icons.save), label: const Text('Guardar hojas recibidas')),
      ]);
}
