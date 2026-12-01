import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../datos/cifrador_aes.dart';
import '../../estado/proveedores.dart';
import '../comun/campos.dart';
import '../comun/utilidades.dart';

/// Entrega de turno: elegir hojas (1-10), mostrar los QR cifrados y, cuando
/// el receptor dicta el código de 4 dígitos, borrar las hojas de este
/// teléfono (RF-12, RF-13, RNF-04, RNF-05).
class PantallaEnviar extends ConsumerStatefulWidget {
  const PantallaEnviar({super.key});

  @override
  ConsumerState<PantallaEnviar> createState() => _PantallaEnviarState();
}

class _PantallaEnviarState extends ConsumerState<PantallaEnviar> {
  final Set<String> _sel = {};
  PaqueteCodificado? _codificado;
  List<String> _enviadas = [];
  int _indice = 0;
  Timer? _timer;
  final _codigo = TextEditingController();

  @override
  void dispose() {
    _timer?.cancel();
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _generar(List<HojaHospitalizacion> todas) async {
    final hojas = todas.where((h) => _sel.contains(h.id)).toList();
    final almacen = ref.read(firmasProvider);
    final firmas = <String, String>{};
    for (final id in {for (final h in hojas) ...idsDeFirmas(h)}) {
      final t = await almacen.firma(id);
      if (t != null) firmas[id] = t;
    }
    final paquete = PaqueteTransferencia(
      emisor: ref.read(perfilProvider)?.nombre ?? 'Sin perfil',
      creado: DateTime.now(),
      hojas: hojas,
      firmas: firmas,
    );
    final codificado = await CodecTransferencia(CifradorAesGcm(CifradorAesGcm.llaveApp)).codificar(paquete);
    if (!mounted) return;
    setState(() {
      _codificado = codificado;
      _enviadas = [for (final h in hojas) h.id];
      _indice = 0;
    });
    // Los QR se muestran en secuencia; el receptor los junta en cualquier orden.
    _timer = Timer.periodic(const Duration(milliseconds: 800), (_) {
      if (mounted) setState(() => _indice = (_indice + 1) % codificado.fragmentos.length);
    });
  }

  Future<void> _confirmar() async {
    if (_codigo.text.trim() != _codificado!.codigoVerificacion) {
      avisar(context, 'El código no coincide. Pida al compañero que termine de escanear.');
      return;
    }
    _timer?.cancel();
    final ok = await confirmar(context, 'Entrega confirmada',
        'El compañero recibió ${_enviadas.length} hoja(s). Se borrarán de este teléfono.',
        si: 'Borrar y terminar');
    if (!ok) return;
    for (final id in _enviadas) {
      await ref.read(hojasProvider.notifier).eliminar(id);
    }
    if (mounted) {
      avisar(context, 'Turno entregado');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final todas = ref.watch(hojasProvider).valueOrNull ?? const [];
    final c = _codificado;
    return Scaffold(
      appBar: AppBar(title: const Text('Entregar turno')),
      body: c == null ? _seleccion(todas) : _mostrarQr(c),
    );
  }

  Widget _seleccion(List<HojaHospitalizacion> todas) => ListView(padding: const EdgeInsets.all(12), children: [
        Text('Elija de 1 a ${PaqueteTransferencia.maxHojas} hojas para entregar al siguiente turno.'),
        espacio,
        for (final h in todas)
          CheckboxListTile(
            value: _sel.contains(h.id),
            title: Text('Cama ${h.ficha.cama} · ${h.ficha.nombre}'),
            subtitle: Text('Jornada ${Formato.fecha(h.jornada)}'),
            onChanged: (v) => setState(() {
              if (v != true) {
                _sel.remove(h.id);
              } else if (_sel.length < PaqueteTransferencia.maxHojas) {
                _sel.add(h.id);
              } else {
                avisar(context, 'Máximo ${PaqueteTransferencia.maxHojas} hojas por lote');
              }
            }),
          ),
        espacio,
        FilledButton.icon(
          onPressed: _sel.isEmpty ? null : () => _generar(todas),
          icon: const Icon(Icons.qr_code),
          label: Text('Generar QR (${_sel.length})'),
        ),
      ]);

  Widget _mostrarQr(PaqueteCodificado c) => ListView(padding: const EdgeInsets.all(16), children: [
        Text('Paso 1: el compañero escanea con "Recibir turno"',
            style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        espacio,
        Center(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: QrImageView(
              data: c.fragmentos[_indice],
              size: 300,
              backgroundColor: Colors.white,
              errorCorrectionLevel: QrErrorCorrectLevel.L,
            ),
          ),
        ),
        Text('QR ${_indice + 1} de ${c.fragmentos.length}', textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Text('Paso 2: escriba el código que aparece en el teléfono del compañero',
            style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        espacio,
        CampoNumero(controlador: _codigo, etiqueta: 'Código de 4 dígitos'),
        espacio,
        FilledButton(onPressed: _confirmar, child: const Text('Confirmar entrega')),
      ]);
}
