import 'escala.dart';

/// Escalas de la hoja DM-5-9, transcritas de la Guía Operativa 39
/// (7.1.1, rubros 29, 30-32, 33, 42, 54 y 60).
abstract final class CatalogoEscalas {
  /// Rubro 29. Textos y puntos de la tabla de la guía. La guía no da
  /// interpretación; los tramos son los de uso clínico habitual.
  static const glasgow = DefinicionEscala(
    id: 'glasgow',
    nombre: 'Escala de Glasgow',
    items: [
      ItemEscala('ocular', 'Apertura ocular', [
        OpcionEscala('Espontánea', 4),
        OpcionEscala('Al hablar', 3),
        OpcionEscala('Al dolor', 2),
        OpcionEscala('Sin respuesta', 1),
      ]),
      ItemEscala('verbal', 'Respuesta verbal', [
        OpcionEscala('Orientado', 5),
        OpcionEscala('Confuso', 4),
        OpcionEscala('Inapropiada', 3),
        OpcionEscala('Incomprensible', 2),
        OpcionEscala('Nula', 1),
      ]),
      ItemEscala('motora', 'Respuesta motora', [
        OpcionEscala('Obedece', 6),
        OpcionEscala('Localiza el dolor', 5),
        OpcionEscala('Retira al dolor', 4),
        OpcionEscala('Flexión al dolor', 3),
        OpcionEscala('Extensión al dolor', 2),
        OpcionEscala('Nula', 1),
      ]),
    ],
    tramos: [
      Tramo(3, 8, 'Grave', NivelRiesgo.alto, semaforo: Semaforo.rojo),
      Tramo(9, 12, 'Moderado', NivelRiesgo.moderado, semaforo: Semaforo.amarillo),
      Tramo(13, 15, 'Leve', NivelRiesgo.bajo, semaforo: Semaforo.verde),
    ],
  );

  /// Rubros 30 y 32. Escala de 0 a 10 con las etiquetas de la imagen de la guía.
  static final eva = DefinicionEscala(
    id: 'eva',
    nombre: 'Escala del dolor EVA',
    items: [
      ItemEscala('dolor', 'Intensidad del dolor',
          [for (var i = 0; i <= 10; i++) OpcionEscala('$i', i)]),
    ],
    tramos: const [
      Tramo(0, 0, 'Sin dolor', NivelRiesgo.ninguno),
      Tramo(1, 2, 'Poco dolor', NivelRiesgo.bajo),
      Tramo(3, 4, 'Dolor moderado', NivelRiesgo.moderado),
      Tramo(5, 6, 'Dolor fuerte', NivelRiesgo.moderado),
      Tramo(7, 8, 'Dolor muy fuerte', NivelRiesgo.alto),
      Tramo(9, 10, 'Dolor insoportable', NivelRiesgo.alto),
    ],
  );

  /// Rubro 33. Riesgo bajo < 1, medio 1-2, alto > 2.
  /// Se anota el puntaje y la letra: "2 M" (tarjeta amarilla).
  static const downton = DefinicionEscala(
    id: 'downton',
    nombre: 'Riesgo de caídas (J.H. Downton)',
    items: [
      ItemEscala('caidas', 'Caídas previas', [
        OpcionEscala('No', 0),
        OpcionEscala('Sí', 1),
      ]),
      ItemEscala(
          'medicamentos',
          'Medicamentos',
          [
            OpcionEscala('Tranquilizantes / sedantes', 1),
            OpcionEscala('Diuréticos', 1),
            OpcionEscala('Hipotensores (no diuréticos)', 1),
            OpcionEscala('Antiparkinsonianos', 1),
            OpcionEscala('Antidepresivos', 1),
            OpcionEscala('Otros medicamentos', 1),
          ],
          multiple: true),
      ItemEscala(
          'deficits',
          'Déficits sensoriales',
          [
            OpcionEscala('Alteraciones visuales', 1),
            OpcionEscala('Alteraciones auditivas', 1),
            OpcionEscala('Extremidades (amputación, ictus...)', 1),
          ],
          multiple: true),
      ItemEscala('mental', 'Estado mental', [
        OpcionEscala('Orientado', 0),
        OpcionEscala('Confuso', 1),
      ]),
      ItemEscala('deambulacion', 'Deambulación', [
        OpcionEscala('Normal', 0),
        OpcionEscala('Segura con ayuda', 1),
        OpcionEscala('Insegura con / sin ayuda', 1),
        OpcionEscala('Imposible', 1),
      ]),
    ],
    tramos: [
      Tramo(0, 0, 'Riesgo bajo', NivelRiesgo.bajo, letra: 'B', semaforo: Semaforo.verde),
      Tramo(1, 2, 'Riesgo medio', NivelRiesgo.moderado,
          letra: 'M', semaforo: Semaforo.amarillo),
      Tramo(3, 12, 'Riesgo alto', NivelRiesgo.alto, letra: 'A', semaforo: Semaforo.rojo),
    ],
  );

  /// Rubro 60. Puntos de corte de la tabla de la guía: alto < 13,
  /// moderado 13-18, bajo > 19.
  ///
  /// ⚠️ La guía deja sin clasificar el 19 exacto; aquí se toma como bajo.
  /// Confírmenlo con enfermería.
  static const braden = DefinicionEscala(
    id: 'braden',
    nombre: 'Escala de Braden (riesgo de UPP)',
    items: [
      ItemEscala('percepcion', 'Percepción sensorial', [
        OpcionEscala('Completamente limitada', 1),
        OpcionEscala('Muy limitada', 2),
        OpcionEscala('Ligeramente limitada', 3),
        OpcionEscala('Sin limitaciones', 4),
      ]),
      ItemEscala('humedad', 'Exposición a la humedad', [
        OpcionEscala('Completamente húmeda', 1),
        OpcionEscala('A menudo húmeda', 2),
        OpcionEscala('Ocasionalmente húmeda', 3),
        OpcionEscala('Raramente húmeda', 4),
      ]),
      ItemEscala('actividad', 'Actividad', [
        OpcionEscala('Encamado', 1),
        OpcionEscala('En silla', 2),
        OpcionEscala('Deambula ocasionalmente', 3),
        OpcionEscala('Deambula frecuentemente', 4),
      ]),
      ItemEscala('movilidad', 'Movilidad', [
        OpcionEscala('Completamente inmóvil', 1),
        OpcionEscala('Muy limitada', 2),
        OpcionEscala('Ligeramente limitada', 3),
        OpcionEscala('Sin limitaciones', 4),
      ]),
      ItemEscala('nutricion', 'Nutrición', [
        OpcionEscala('Muy pobre', 1),
        OpcionEscala('Probablemente inadecuada', 2),
        OpcionEscala('Adecuada', 3),
        OpcionEscala('Excelente', 4),
      ]),
      ItemEscala('lesiones', 'Riesgo de lesiones cutáneas', [
        OpcionEscala('Problema', 1),
        OpcionEscala('Problema potencial', 2),
        OpcionEscala('No existe problema aparente', 3),
      ]),
    ],
    tramos: [
      Tramo(6, 12, 'Riesgo alto', NivelRiesgo.alto, semaforo: Semaforo.rojo),
      Tramo(13, 18, 'Riesgo moderado', NivelRiesgo.moderado, semaforo: Semaforo.amarillo),
      Tramo(19, 23, 'Riesgo bajo', NivelRiesgo.bajo, semaforo: Semaforo.verde),
    ],
  );

  /// Rubro 42. Escala visual de flebitis "Maddox" de la guía.
  static const maddox = DefinicionEscala(
    id: 'maddox',
    nombre: 'Escala de flebitis Maddox',
    items: [
      ItemEscala('grado', 'Grado', [
        OpcionEscala('Sin dolor, eritema, edema ni cordón palpable', 0),
        OpcionEscala('Dolor sin eritema, edema ni cordón palpable en la zona de punción', 1),
        OpcionEscala('Dolor con eritema y/o edema sin cordón palpable en la zona de punción', 2),
        OpcionEscala(
            'Dolor, eritema, edema, endurecimiento o cordón venoso palpable < 6 cm '
            'por encima del sitio de inserción',
            3),
        OpcionEscala(
            'Dolor, eritema, edema, endurecimiento, cordón venoso palpable > 6 cm '
            'por encima del sitio de inserción y/o purulencia',
            4),
        OpcionEscala(
            'Trombosis venosa franca con todos los signos anteriores y dificultad '
            'o detención de la perfusión',
            5),
      ]),
    ],
    tramos: [
      Tramo(0, 0, 'No signos de flebitis. OBSERVE punto de inserción', NivelRiesgo.ninguno,
          semaforo: Semaforo.verde),
      Tramo(1, 1, 'Posible signo de flebitis. OBSERVE punto de inserción', NivelRiesgo.bajo,
          semaforo: Semaforo.verde),
      Tramo(2, 2, 'Inicio de flebitis. RETIRE el catéter', NivelRiesgo.moderado,
          semaforo: Semaforo.amarillo),
      Tramo(3, 3, 'Etapa media de flebitis. RETIRE el catéter y valore tratamiento',
          NivelRiesgo.alto, semaforo: Semaforo.rojo),
      Tramo(4, 4, 'Avanzado estado de flebitis. RETIRE el catéter y valore tratamiento',
          NivelRiesgo.alto, semaforo: Semaforo.rojo),
      Tramo(5, 5, 'Tromboflebitis. RETIRE el catéter e inicie tratamiento', NivelRiesgo.alto,
          semaforo: Semaforo.rojo),
    ],
  );

  /// Rubro 54. Tipos de la imagen de la guía. La guía no da interpretación;
  /// los tramos son los de uso clínico habitual.
  static const bristol = DefinicionEscala(
    id: 'bristol',
    nombre: 'Escala de Bristol',
    items: [
      ItemEscala('tipo', 'Tipo de evacuación', [
        OpcionEscala('Tipo 1: pedazos duros separados, como nueces', 1),
        OpcionEscala('Tipo 2: forma de salchicha, pero grumosa', 2),
        OpcionEscala('Tipo 3: forma de salchicha con grietas en la superficie', 3),
        OpcionEscala('Tipo 4: forma de salchicha o serpiente, lisa y suave', 4),
        OpcionEscala('Tipo 5: trozos pastosos con bordes bien definidos', 5),
        OpcionEscala('Tipo 6: pedazos blandos y esponjosos con bordes irregulares', 6),
        OpcionEscala('Tipo 7: acuosa, sin pedazos sólidos, totalmente líquida', 7),
      ]),
    ],
    tramos: [
      Tramo(1, 2, 'Estreñimiento', NivelRiesgo.moderado),
      Tramo(3, 4, 'Normal', NivelRiesgo.ninguno),
      Tramo(5, 5, 'Tendencia a diarrea', NivelRiesgo.bajo),
      Tramo(6, 7, 'Diarrea', NivelRiesgo.moderado),
    ],
  );

  static final List<DefinicionEscala> todas = [glasgow, eva, downton, braden, maddox, bristol];

  static DefinicionEscala porId(String id) => todas.firstWhere(
        (e) => e.id == id,
        orElse: () => throw ArgumentError('Escala desconocida: $id'),
      );
}
