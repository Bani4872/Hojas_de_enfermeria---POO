import 'package:flutter/material.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';

/// Gráfica de signos vitales dibujada como en la hoja DM-5-9 (rubros 19-20):
/// 24 columnas (8 … 7) y 22 renglones con la escala de TA (240-30) y de
/// temperatura (41-35). Las posiciones las calcula el backend
/// (`EscalaGrafica.marcas`); aquí solo se dibujan.
class GraficaSignos extends StatelessWidget {
  const GraficaSignos({super.key, required this.signos, required this.horario});
  final SignosVitales signos;
  final HorarioJornada horario;

  static const anchoEtiquetas = 76.0;
  static const anchoColumna = 30.0;
  static const altoFila = 16.0;
  static const altoEncabezado = 22.0;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final ancho = anchoEtiquetas + anchoColumna * 24;
    final alto = altoEncabezado + altoFila * EscalaGrafica.filasTA.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        color: Colors.white,
        child: CustomPaint(
          size: Size(ancho, alto),
          painter: _PintorGrafica(
            marcas: EscalaGrafica.marcas(signos, horario),
            horario: horario,
            lineas: esquema.outlineVariant,
          ),
        ),
      ),
    );
  }
}

class _PintorGrafica extends CustomPainter {
  _PintorGrafica({required this.marcas, required this.horario, required this.lineas});
  final List<MarcaGrafica> marcas;
  final HorarioJornada horario;
  final Color lineas;

  static const _l = GraficaSignos.anchoEtiquetas;
  static const _c = GraficaSignos.anchoColumna;
  static const _f = GraficaSignos.altoFila;
  static const _e = GraficaSignos.altoEncabezado;

  void _texto(Canvas canvas, String t, Offset centro, {double tam = 9, Color color = Colors.black87}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontSize: tam, color: color)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, centro - Offset(tp.width / 2, tp.height / 2));
  }

  /// Centro de una celda (columna de hora, fila continua).
  Offset _punto(int columna, double fila) =>
      Offset(_l + (horario.indiceDeColumna(columna) + 0.5) * _c, _e + (fila + 0.5) * _f);

  @override
  void paint(Canvas canvas, Size size) {
    final rejilla = Paint()
      ..color = lineas
      ..strokeWidth = 0.6;
    final filas = EscalaGrafica.filasTA.length;

    // Encabezados de hora con el color del turno.
    for (final (i, col) in horario.columnas.indexed) {
      _texto(canvas, '$col', Offset(_l + (i + 0.5) * _c, _e / 2),
          tam: 10, color: colorDe(horario.turnoDeColumna(col).tinta));
    }
    _texto(canvas, 'TA', const Offset(_l * 0.25, _e / 2), tam: 10);
    _texto(canvas, 'T °C', const Offset(_l * 0.72, _e / 2), tam: 10);

    // Renglones con las escalas impresas.
    for (var r = 0; r < filas; r++) {
      final y = _e + r * _f;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rejilla);
      _texto(canvas, '${EscalaGrafica.filasTA[r]}', Offset(_l * 0.25, y + _f / 2));
      _texto(canvas, '${EscalaGrafica.filasTemperatura[r]}', Offset(_l * 0.72, y + _f / 2));
    }
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), rejilla);
    for (var c = 0; c <= 24; c++) {
      final x = _l + c * _c;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), rejilla);
    }
    canvas.drawLine(const Offset(_l / 2, 0), Offset(_l / 2, size.height), rejilla);

    // Temperatura: puntos rojos unidos con línea (rubro 20).
    final temps = marcas.where((m) => m.simbolo == SimboloGrafica.punto).toList();
    final rojo = Paint()
      ..color = colorDe(Tinta.rojo)
      ..strokeWidth = 1.6;
    for (var i = 1; i < temps.length; i++) {
      canvas.drawLine(_punto(temps[i - 1].columna, temps[i - 1].fila),
          _punto(temps[i].columna, temps[i].fila), rojo);
    }
    for (final m in temps) {
      canvas.drawCircle(_punto(m.columna, m.fila), 3.5, rojo);
    }

    // TA: punta de flecha azul hacia abajo (sistólica) y hacia arriba
    // (diastólica), rubro 19.
    final azul = Paint()..color = colorDe(Tinta.azul);
    for (final m in marcas.where((m) => m.simbolo != SimboloGrafica.punto)) {
      final p = _punto(m.columna, m.fila);
      final abajo = m.simbolo == SimboloGrafica.flechaAbajo;
      final s = abajo ? 1.0 : -1.0;
      final flecha = Path()
        ..moveTo(p.dx, p.dy + 5 * s)
        ..lineTo(p.dx - 6, p.dy - 5 * s)
        ..lineTo(p.dx + 6, p.dy - 5 * s)
        ..close();
      canvas.drawPath(flecha, azul);
    }
  }

  @override
  bool shouldRepaint(_PintorGrafica old) => true;
}
