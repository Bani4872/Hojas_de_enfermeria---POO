import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../datos/almacenamiento.dart';
import '../../estado/proveedores.dart';
import 'campos.dart';
import 'utilidades.dart';

/// Firma a mano guardada como trazos (líneas), con coordenadas de 0 a 1.
///
/// Por qué trazos y no una imagen: la guía pide firmar con la tinta del
/// turno, y con trazos el PDF dibuja la misma firma en azul, verde o rojo.
/// Además pesan muy poco para la transferencia por QR.
class TrazosFirma {
  const TrazosFirma(this.trazos, this.proporcion);

  /// Cada trazo es una lista de puntos (x, y) entre 0 y 1.
  final List<List<Offset>> trazos;

  /// Ancho / alto del área donde se firmó.
  final double proporcion;

  bool get vacia => trazos.every((t) => t.isEmpty);

  String aJson() => jsonEncode({
        'p': proporcion,
        't': [
          for (final t in trazos)
            [
              for (final o in t) [_r(o.dx), _r(o.dy)]
            ]
        ],
      });

  static double _r(double v) => (v * 1000).round() / 1000;

  factory TrazosFirma.desdeJson(String texto) {
    final j = jsonDecode(texto) as Map<String, Object?>;
    return TrazosFirma([
      for (final t in j['t']! as List<Object?>)
        [
          for (final p in (t! as List<Object?>).cast<List<Object?>>())
            Offset((p[0]! as num).toDouble(), (p[1]! as num).toDouble())
        ]
    ], (j['p']! as num).toDouble());
  }
}

/// Dibuja una firma guardada con el color que se le indique.
class DibujoFirma extends StatelessWidget {
  const DibujoFirma(this.firma, {super.key, this.color = Colors.black, this.alto = 48});
  final TrazosFirma firma;
  final Color color;
  final double alto;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: alto,
        width: alto * firma.proporcion,
        child: CustomPaint(painter: _PintorTrazos(firma.trazos, color, normalizados: true)),
      );
}

class _PintorTrazos extends CustomPainter {
  _PintorTrazos(this.trazos, this.color, {required this.normalizados});
  final List<List<Offset>> trazos;
  final Color color;
  final bool normalizados;

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = color
      ..strokeWidth = normalizados ? math.max(1.5, size.height / 40) : 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final t in trazos) {
      if (t.isEmpty) continue;
      Offset escalar(Offset o) => normalizados ? Offset(o.dx * size.width, o.dy * size.height) : o;
      final ruta = Path()..moveTo(escalar(t.first).dx, escalar(t.first).dy);
      for (final o in t.skip(1)) {
        ruta.lineTo(escalar(o).dx, escalar(o).dy);
      }
      if (t.length == 1) {
        canvas.drawCircle(escalar(t.first), pincel.strokeWidth / 2, pincel..style = PaintingStyle.fill);
        pincel.style = PaintingStyle.stroke;
      } else {
        canvas.drawPath(ruta, pincel);
      }
    }
  }

  @override
  bool shouldRepaint(_PintorTrazos old) => true;
}

/// Área para firmar con el dedo (RF-10). Hecha con `GestureDetector` para no
/// depender de paquetes externos.
class PanelFirma extends StatefulWidget {
  const PanelFirma({super.key, required this.alCambiar});
  final ValueChanged<TrazosFirma?> alCambiar;

  @override
  State<PanelFirma> createState() => _PanelFirmaState();
}

class _PanelFirmaState extends State<PanelFirma> {
  final List<List<Offset>> _trazos = [];
  Size _tamano = const Size(300, 150);

  void _notificar() {
    if (_trazos.every((t) => t.isEmpty)) {
      widget.alCambiar(null);
      return;
    }
    widget.alCambiar(TrazosFirma([
      for (final t in _trazos)
        [for (final o in t) Offset(o.dx / _tamano.width, o.dy / _tamano.height)]
    ], _tamano.width / _tamano.height));
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Column(children: [
      AspectRatio(
        aspectRatio: 2.2,
        child: LayoutBuilder(builder: (context, c) {
          _tamano = Size(c.maxWidth, c.maxHeight);
          return GestureDetector(
            onPanStart: (d) => setState(() => _trazos.add([d.localPosition])),
            onPanUpdate: (d) => setState(() => _trazos.last.add(d.localPosition)),
            onPanEnd: (_) => _notificar(),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: esquema.outline),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRect(
                child: CustomPaint(
                  painter: _PintorTrazos(_trazos, Colors.black, normalizados: false),
                  size: Size.infinite,
                ),
              ),
            ),
          );
        }),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () {
            setState(_trazos.clear);
            widget.alCambiar(null);
          },
          icon: const Icon(Icons.refresh),
          label: const Text('Borrar firma'),
        ),
      ),
    ]);
  }
}

/// Pide una firma: la del perfil (un toque, RF-11) o la de otra persona
/// (doble verificación, familiar del paciente). Guarda los trazos en el
/// almacén cifrado y devuelve la [Firma] lista para la hoja.
Future<Firma?> pedirFirma(BuildContext context, WidgetRef ref,
    {required String titulo, bool permitirPerfil = true, bool pedirCedula = true}) {
  return Navigator.of(context).push<Firma>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _PantallaFirma(titulo: titulo, permitirPerfil: permitirPerfil, pedirCedula: pedirCedula),
  ));
}

class _PantallaFirma extends ConsumerStatefulWidget {
  const _PantallaFirma({required this.titulo, required this.permitirPerfil, required this.pedirCedula});
  final String titulo;
  final bool permitirPerfil;
  final bool pedirCedula;

  @override
  ConsumerState<_PantallaFirma> createState() => _PantallaFirmaState();
}

class _PantallaFirmaState extends ConsumerState<_PantallaFirma> {
  final _nombre = TextEditingController();
  final _cedula = TextEditingController();
  TrazosFirma? _trazos;

  @override
  void dispose() {
    _nombre.dispose();
    _cedula.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_nombre.text.trim().isEmpty || _trazos == null) {
      avisar(context, 'Escriba el nombre y firme en el recuadro');
      return;
    }
    if (widget.pedirCedula && _cedula.text.trim().isEmpty) {
      avisar(context, 'Falta la cédula profesional');
      return;
    }
    final id = 'firma-${idAleatorio()}';
    await ref.read(firmasProvider).guardarFirma(id, _trazos!.aJson());
    if (!mounted) return;
    Navigator.pop(
        context,
        Firma(
            nombre: _nombre.text.trim(),
            cedula: _cedula.text.trim(),
            firmaId: id,
            fecha: DateTime.now()));
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.permitirPerfil && perfil != null) ...[
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, perfil.firmar(DateTime.now())),
            icon: const Icon(Icons.draw),
            label: Text('Usar mi firma (${perfil.nombre})'),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('— o firma de otra persona —', textAlign: TextAlign.center),
          ),
        ],
        CampoTexto(controlador: _nombre, etiqueta: 'Nombre completo'),
        if (widget.pedirCedula) ...[espacio, CampoTexto(controlador: _cedula, etiqueta: 'Cédula profesional')],
        espacio,
        PanelFirma(alCambiar: (t) => _trazos = t),
        espacio,
        FilledButton(onPressed: _guardar, child: const Text('Guardar firma')),
      ]),
    );
  }
}

/// Muestra la firma guardada con ese id (o un texto si no está en el teléfono).
class VerFirma extends ConsumerWidget {
  const VerFirma(this.firma, {super.key, this.color = Colors.black});
  final Firma firma;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<String?>(
        future: ref.read(firmasProvider).firma(firma.firmaId),
        builder: (context, s) {
          final datos = s.data;
          if (datos == null) return Text(firma.nombre, style: TextStyle(color: color));
          return DibujoFirma(TrazosFirma.desdeJson(datos), color: color);
        },
      );
}
