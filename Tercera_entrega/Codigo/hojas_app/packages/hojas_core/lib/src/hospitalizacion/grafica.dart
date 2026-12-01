import '../comun/turno.dart';
import 'signos_vitales.dart';

/// Forma de cada marca en la gráfica (rubros 19 y 20).
enum SimboloGrafica {
  /// Sistólica: punta de flecha hacia abajo, tinta azul.
  flechaAbajo,

  /// Diastólica: punta de flecha hacia arriba, tinta azul.
  flechaArriba,

  /// Temperatura: punto rojo; los puntos se unen con línea.
  punto,
}

/// Una marca lista para dibujar. [fila] es continua: 0 = renglón superior
/// (TA 240 / 41 °C), 21 = renglón inferior (TA 30 / 35 °C). Las decimales
/// indican una posición entre renglones.
class MarcaGrafica {
  const MarcaGrafica(this.columna, this.fila, this.simbolo, this.tinta, this.valor);
  final int columna;
  final double fila;
  final SimboloGrafica simbolo;
  final Tinta tinta;
  final num valor;

  bool get seUneConLinea => simbolo == SimboloGrafica.punto;
}

/// Escalas verticales impresas en la hoja DM-5-9. La de temperatura no es
/// lineal (41, 40.5, 40, 39.5, 39.2, 39 …), por eso se interpola por tramos.
abstract final class EscalaGrafica {
  static const filasTA = [
    240, 230, 220, 210, 200, 190, 180, 170, 160, 150, 140, //
    130, 120, 110, 100, 90, 80, 70, 60, 50, 40, 30,
  ];

  static const filasTemperatura = [
    41.0, 40.5, 40.0, 39.5, 39.2, 39.0, 38.7, 38.5, 38.2, 38.0, 37.7, //
    37.5, 37.2, 37.0, 36.7, 36.5, 36.2, 36.0, 35.7, 35.5, 35.2, 35.0,
  ];

  /// Fila para una TA; `null` si queda fuera de la gráfica.
  static double? filaTA(num mmHg) => _interpolar(filasTA, mmHg.toDouble());

  /// Fila para una temperatura; `null` si queda fuera de la gráfica.
  static double? filaTemperatura(num c) => _interpolar(filasTemperatura, c.toDouble());

  /// Marcas a dibujar, en orden de la jornada.
  static List<MarcaGrafica> marcas(SignosVitales sv, HorarioJornada horario) {
    final r = <MarcaGrafica>[];
    for (final t in sv.tomas(horario)) {
      void agregar(CampoSV c, double? Function(num) fila, SimboloGrafica s, Tinta tinta) {
        final v = t[c];
        final f = v == null ? null : fila(v);
        if (f != null) r.add(MarcaGrafica(t.columna, f, s, tinta, v!));
      }

      agregar(CampoSV.sistolica, filaTA, SimboloGrafica.flechaAbajo, Tinta.azul);
      agregar(CampoSV.diastolica, filaTA, SimboloGrafica.flechaArriba, Tinta.azul);
      agregar(CampoSV.temperatura, filaTemperatura, SimboloGrafica.punto, Tinta.rojo);
    }
    return r;
  }

  static double? _interpolar(List<num> filas, double v) {
    if (v > filas.first || v < filas.last) return null;
    for (var i = 0; i < filas.length - 1; i++) {
      final arriba = filas[i].toDouble(), abajo = filas[i + 1].toDouble();
      if (v <= arriba && v >= abajo) return i + (arriba - v) / (arriba - abajo);
    }
    return null;
  }
}
