import '../comun/json.dart';
import '../comun/turno.dart';

/// Una opción seleccionable (un botón en la interfaz, RF-04).
class OpcionEscala {
  const OpcionEscala(this.texto, this.puntos);
  final String texto;
  final int puntos;
}

/// Un criterio de la escala (ej. "Respuesta ocular" en Glasgow).
class ItemEscala {
  const ItemEscala(this.id, this.titulo, this.opciones, {this.multiple = false});

  final String id;
  final String titulo;
  final List<OpcionEscala> opciones;

  /// Si `true` se pueden marcar varias opciones y se suman (ej. Downton).
  final bool multiple;
}

enum NivelRiesgo { ninguno, bajo, moderado, alto }

/// Color de tarjeta de identificación de riesgo (ej. Downton "M" = amarillo).
enum Semaforo { verde, amarillo, rojo }

/// Tramo de interpretación: si el puntaje está en [min, max] → [texto].
class Tramo {
  const Tramo(this.min, this.max, this.texto, this.nivel, {this.letra, this.semaforo});
  final int min;
  final int max;
  final String texto;
  final NivelRiesgo nivel;

  /// Letra que se anota junto al puntaje (rubro 33: "2 M").
  final String? letra;
  final Semaforo? semaforo;
}

/// Definición completa de una escala. Es solo datos: la interfaz la dibuja
/// recorriendo [items] y sus [ItemEscala.opciones].
class DefinicionEscala {
  const DefinicionEscala({
    required this.id,
    required this.nombre,
    required this.items,
    required this.tramos,
  });

  final String id;
  final String nombre;
  final List<ItemEscala> items;
  final List<Tramo> tramos;

  int get puntajeMinimo => items.fold(0, (s, i) {
        final pts = i.opciones.map((o) => o.puntos);
        return s + (i.multiple ? 0 : pts.reduce((a, b) => a < b ? a : b));
      });

  int get puntajeMaximo => items.fold(0, (s, i) {
        final pts = i.opciones.map((o) => o.puntos);
        return s +
            (i.multiple
                ? pts.fold(0, (a, b) => a + b)
                : pts.reduce((a, b) => a > b ? a : b));
      });

  Tramo interpretar(int puntaje) => tramos.firstWhere(
        (t) => puntaje >= t.min && puntaje <= t.max,
        orElse: () => throw RangeError('Puntaje $puntaje fuera de la escala $id'),
      );
}

/// Una aplicación de la escala a un paciente en un momento dado.
class RegistroEscala {
  RegistroEscala({
    required this.escala,
    required this.hora,
    required this.turno,
    Map<String, List<int>>? selecciones,
  }) : selecciones = selecciones ?? {};

  final DefinicionEscala escala;
  final DateTime hora;
  final Turno turno;

  /// Por cada item, los índices de las opciones marcadas.
  final Map<String, List<int>> selecciones;

  ItemEscala _item(String itemId) => escala.items.firstWhere(
        (i) => i.id == itemId,
        orElse: () => throw ArgumentError('Item "$itemId" no existe en ${escala.id}'),
      );

  /// Marca una opción. En items de una sola opción, reemplaza la anterior;
  /// en items múltiples, la activa o desactiva.
  void seleccionar(String itemId, int indiceOpcion) {
    final item = _item(itemId);
    RangeError.checkValidIndex(indiceOpcion, item.opciones, 'indiceOpcion');
    if (!item.multiple) {
      selecciones[itemId] = [indiceOpcion];
      return;
    }
    final actual = selecciones.putIfAbsent(itemId, () => []);
    actual.contains(indiceOpcion) ? actual.remove(indiceOpcion) : actual.add(indiceOpcion);
  }

  /// Items de una sola opción que todavía no se contestan.
  List<ItemEscala> get pendientes => [
        for (final i in escala.items)
          if (!i.multiple && (selecciones[i.id]?.isEmpty ?? true)) i
      ];

  bool get completa => pendientes.isEmpty;

  int get puntaje {
    var total = 0;
    for (final item in escala.items) {
      for (final idx in selecciones[item.id] ?? const <int>[]) {
        total += item.opciones[idx].puntos;
      }
    }
    return total;
  }

  /// Interpretación; `null` mientras la escala no esté completa.
  Tramo? get interpretacion => completa ? escala.interpretar(puntaje) : null;

  Json toJson() => {
        'escala': escala.id,
        'hora': hora.toIso8601String(),
        'turno': turno.abreviatura,
        'selecciones': selecciones,
      };

  factory RegistroEscala.fromJson(Json j, DefinicionEscala Function(String id) buscar) =>
      RegistroEscala(
        escala: buscar(j['escala'] as String),
        hora: aFecha(j['hora']),
        turno: Turno.desdeAbreviatura(j['turno'] as String),
        selecciones: {
          for (final e in (j['selecciones'] as Map<String, Object?>).entries)
            e.key: (e.value as List<Object?>).cast<int>().toList(),
        },
      );
}
