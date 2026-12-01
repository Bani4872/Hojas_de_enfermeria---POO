import '../comun/hallazgo.dart';
import '../comun/json.dart';
import '../comun/turno.dart';

/// Rubro 63: lista de verificación "Tiempo fuera" antes de un procedimiento.
class TiempoFuera {
  TiempoFuera({
    required this.procedimiento,
    this.pacienteCorrecto,
    this.procedimientoCorrecto,
    this.materialCompleto,
    this.esterilizacionVigente,
    this.incidentes,
    this.observaciones = '',
  });

  String procedimiento;

  /// `true` = Sí, `false` = No, `null` = sin marcar.
  bool? pacienteCorrecto;
  bool? procedimientoCorrecto;
  bool? materialCompleto;
  bool? esterilizacionVigente;
  bool? incidentes;

  /// Se anota el incidente ocurrido.
  String observaciones;

  List<Hallazgo> validar() {
    final h = <Hallazgo>[];
    final campo = 'Tiempo fuera: $procedimiento';
    final checks = {
      'paciente correcto': pacienteCorrecto,
      'procedimiento correcto': procedimientoCorrecto,
      'material y equipo completo': materialCompleto,
      'fecha de esterilización vigente': esterilizacionVigente,
      'incidentes durante el procedimiento': incidentes,
    };
    final sinMarcar = [for (final e in checks.entries) if (e.value == null) e.key];
    if (sinMarcar.isNotEmpty) {
      h.add(Hallazgo(63, campo, 'Sin marcar: ${sinMarcar.join(', ')}', Severidad.error));
    }
    final enNo = [
      for (final e in checks.entries)
        if (e.value == false && e.key != 'incidentes durante el procedimiento') e.key
    ];
    if (enNo.isNotEmpty) {
      h.add(Hallazgo(63, campo, 'Marcado NO: ${enNo.join(', ')}', Severidad.advertencia));
    }
    if (incidentes == true && observaciones.trim().isEmpty) {
      h.add(Hallazgo(63, campo, 'Hubo incidente: descríbalo en observaciones', Severidad.error));
    }
    return h;
  }

  Json toJson() => {
        'procedimiento': procedimiento,
        'pacienteCorrecto': pacienteCorrecto,
        'procedimientoCorrecto': procedimientoCorrecto,
        'materialCompleto': materialCompleto,
        'esterilizacionVigente': esterilizacionVigente,
        'incidentes': incidentes,
        'observaciones': observaciones,
      };

  factory TiempoFuera.fromJson(Json j) => TiempoFuera(
        procedimiento: j['procedimiento'] as String,
        pacienteCorrecto: j['pacienteCorrecto'] as bool?,
        procedimientoCorrecto: j['procedimientoCorrecto'] as bool?,
        materialCompleto: j['materialCompleto'] as bool?,
        esterilizacionVigente: j['esterilizacionVigente'] as bool?,
        incidentes: j['incidentes'] as bool?,
        observaciones: j['observaciones'] as String,
      );
}

/// Rubro 64: los seis tiempos de comida del formato, con el turno cuya
/// tinta se usa.
enum TiempoComida {
  desayuno('Desayuno', Turno.matutino),
  colacionMatutina('Colación matutina', Turno.matutino),
  comida('Comida', Turno.vespertino),
  colacionVespertina('Colación vespertina', Turno.vespertino),
  cena('Cena', Turno.vespertino),
  colacionNocturna('Colación nocturna', Turno.nocturno);

  const TiempoComida(this.nombre, this.turno);
  final String nombre;
  final Turno turno;

  bool get esColacion => name.startsWith('colacion');
}

/// Lo que consumió el paciente en un tiempo de comida.
class ConsumoAlimento {
  ConsumoAlimento({this.alimentos = '', this.porcentaje, this.ayuno = false});
  String alimentos;
  int? porcentaje;
  bool ayuno;

  /// Texto de la casilla; en ayuno la guía pide la palabra "AYUNO".
  String get texto => ayuno
      ? 'AYUNO'
      : [if (alimentos.trim().isNotEmpty) alimentos.trim(), if (porcentaje != null) '$porcentaje%'].join(' ');

  Json toJson() => {'alimentos': alimentos, 'porcentaje': porcentaje, 'ayuno': ayuno};
  factory ConsumoAlimento.fromJson(Json j) => ConsumoAlimento(
      alimentos: j['alimentos'] as String, porcentaje: enteroOpcional(j['porcentaje']), ayuno: j['ayuno'] as bool);
}

/// Rubro 64 completo.
class Dieta {
  Dieta({this.indicacion = '', this.conColaciones = false});

  /// Ej. "Blanda de 1500 kcal, con 2000 ml de líquidos en 24 hrs, en
  /// quintos, previo residuo gástrico".
  String indicacion;

  /// Si no hay colación indicada, esas casillas se cierran con guion.
  bool conColaciones;
  final Map<TiempoComida, ConsumoAlimento> consumo = {};

  List<Hallazgo> validar() => [
        if (indicacion.trim().isEmpty)
          const Hallazgo(64, 'Dieta', 'Falta la dieta indicada por el médico', Severidad.advertencia),
        for (final MapEntry(key: t, value: c) in consumo.entries) ...[
          if (c.porcentaje != null && (c.porcentaje! < 0 || c.porcentaje! > 100))
            Hallazgo(64, 'Dieta: ${t.nombre}', 'El porcentaje debe ser de 0 a 100', Severidad.error),
          if (t.esColacion && !conColaciones && c.texto.isNotEmpty)
            Hallazgo(64, 'Dieta: ${t.nombre}', 'No hay colación indicada', Severidad.advertencia),
        ],
      ];

  Json toJson() => {
        'indicacion': indicacion,
        'conColaciones': conColaciones,
        'consumo': {for (final e in consumo.entries) e.key.name: e.value.toJson()},
      };

  factory Dieta.fromJson(Json j) => Dieta(
        indicacion: j['indicacion'] as String,
        conColaciones: j['conColaciones'] as bool,
      )..consumo.addAll({
          for (final e in mapaJson(j['consumo']).entries)
            TiempoComida.values.byName(e.key): ConsumoAlimento.fromJson(e.value as Json)
        });
}
