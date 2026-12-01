import 'dart:math' as math;

import '../calculos/formulas.dart';
import '../comun/formato.dart';
import '../comun/hallazgo.dart';
import '../comun/json.dart';
import '../comun/turno.dart';
import 'ficha_identificacion.dart';
import 'firma.dart';

/// Rubro 67: abreviaturas de vía permitidas por la guía. Para cualquier otra
/// vía se escribe la palabra completa (ótico, vaginal, anal, tópica...).
const viasEstandar = {
  'VO': 'Vía oral',
  'IM': 'Intramuscular',
  'IV': 'Intravenosa',
  'IO': 'Intraósea',
  'Oft.': 'Oftálmica',
  'SNG': 'Sonda nasogástrica',
  'SOG': 'Sonda orogástrica',
  'GTT': 'Gastrostomía',
};

/// Un renglón de medicamentos (rubros 65 a 70).
class Medicamento {
  Medicamento({
    required this.nombreGenerico,
    required this.dosis,
    required this.via,
    required this.frecuencia,
    required List<int> horario,
  }) : horario = List.unmodifiable(horario) {
    for (final h in horario) {
      if (h < 1 || h > 24) throw RangeError.range(h, 1, 24, 'horario');
    }
  }

  /// Horario a partir de la primera hora y el intervalo: (8, 8) → 8, 16, 24.
  static List<int> horarioCada({required int primera, required int cadaHoras}) {
    if (cadaHoras < 1 || cadaHoras > 24) throw RangeError.range(cadaHoras, 1, 24, 'cadaHoras');
    return [for (var i = 0; i < 24 ~/ cadaHoras; i++) (primera - 1 + i * cadaHoras) % 24 + 1];
  }

  /// Rubros 65, 66, 67, 68.
  final String nombreGenerico;
  final String dosis;
  final String via;
  final String frecuencia;

  /// Rubro 69: horas programadas (columnas 1-24).
  final List<int> horario;

  /// Rubro 69: horas encerradas en círculo (ya ministradas), con la tinta
  /// del turno de cada hora.
  final Set<int> ministradas = {};

  /// Rubro 70: doble verificación, una por turno.
  final Map<Turno, Firma> dobleVerificacion = {};

  String get textoHorario => Formato.horario(horario);

  void ministrar(int hora) {
    if (!horario.contains(hora)) {
      throw ArgumentError('$nombreGenerico no está programado a las $hora');
    }
    ministradas.add(hora);
  }

  /// Horas del turno que ya pasaron y no se marcaron como ministradas.
  List<int> pendientes(Turno turno, HorarioJornada h) =>
      [for (final x in horario) if (h.turnoDeColumna(x) == turno && !ministradas.contains(x)) x];

  List<Hallazgo> validar(Set<Turno> turnos, HorarioJornada h) {
    final r = <Hallazgo>[];
    if (nombreGenerico.trim().isEmpty) r.add(const Hallazgo(65, 'Medicamento', 'Falta el nombre genérico', Severidad.error));
    if (dosis.trim().isEmpty) r.add(Hallazgo(66, 'Dosis $nombreGenerico', 'Sin registrar', Severidad.error));
    final v = via.trim();
    if (v.isEmpty) {
      r.add(Hallazgo(67, 'Vía $nombreGenerico', 'Sin registrar', Severidad.error));
    } else if (!viasEstandar.containsKey(v) && v.length <= 4) {
      r.add(Hallazgo(67, 'Vía $nombreGenerico',
          '"$v" no es abreviatura de la guía; escriba la palabra completa', Severidad.advertencia));
    }
    if (horario.isEmpty) r.add(Hallazgo(69, 'Horario $nombreGenerico', 'Sin horas programadas', Severidad.error));
    for (final t in turnos) {
      final p = pendientes(t, h);
      if (p.isNotEmpty) {
        r.add(Hallazgo(69, '$nombreGenerico ${t.abreviatura}',
            'Sin marcar como ministrado a las ${Formato.horario(p)}', Severidad.advertencia));
      }
      final tieneHoras = horario.any((x) => h.turnoDeColumna(x) == t);
      if (tieneHoras && !dobleVerificacion.containsKey(t)) {
        r.add(Hallazgo(70, 'Doble verificación $nombreGenerico ${t.abreviatura}', 'Falta la firma',
            Severidad.error));
      }
    }
    return r;
  }

  Json toJson() => {
        'nombreGenerico': nombreGenerico,
        'dosis': dosis,
        'via': via,
        'frecuencia': frecuencia,
        'horario': horario,
        'ministradas': ministradas.toList()..sort(),
        'dobleVerificacion': porTurnoJson(dobleVerificacion, (f) => f.toJson()),
      };

  factory Medicamento.fromJson(Json j) => Medicamento(
        nombreGenerico: j['nombreGenerico'] as String,
        dosis: j['dosis'] as String,
        via: j['via'] as String,
        frecuencia: j['frecuencia'] as String,
        horario: listaEnteros(j['horario']),
      )
        ..ministradas.addAll(listaEnteros(j['ministradas']))
        ..dobleVerificacion.addAll(porTurnoDesde(j['dobleVerificacion'], (v) => Firma.fromJson(v as Json)));
}

/// Cantidades recibida / ministrada / entregada en un turno (NPT y
/// hemocomponentes, rubros 77-79 y 90-92).
class CierreTurno {
  const CierreTurno({required this.recibida, required this.ministrada, required this.entregada});
  final double recibida;
  final double ministrada;
  final double entregada;

  Json toJson() => {'recibida': recibida, 'ministrada': ministrada, 'entregada': entregada};
  factory CierreTurno.fromJson(Object? o) {
    final j = o as Json;
    return CierreTurno(
      recibida: (j['recibida'] as num).toDouble(),
      ministrada: (j['ministrada'] as num).toDouble(),
      entregada: (j['entregada'] as num).toDouble(),
    );
  }
}

/// Revisa que cada turno cuadre y que lo entregado sea lo que recibe el
/// siguiente.
List<Hallazgo> _validarCierres(Map<Turno, CierreTurno> c, int rubro, String nombre) {
  final h = <Hallazgo>[];
  for (final MapEntry(key: t, value: x) in c.entries) {
    if (x.ministrada > x.recibida) {
      h.add(Hallazgo(rubro, '$nombre ${t.abreviatura}', 'Se ministró más de lo recibido', Severidad.error));
    } else if ((x.recibida - x.ministrada - x.entregada).abs() > 1) {
      h.add(Hallazgo(rubro, '$nombre ${t.abreviatura}',
          'Recibida − ministrada debe ser igual a entregada', Severidad.error));
    }
  }
  for (final (a, b) in [(Turno.matutino, Turno.vespertino), (Turno.vespertino, Turno.nocturno)]) {
    final ca = c[a], cb = c[b];
    if (ca != null && cb != null && (ca.entregada - cb.recibida).abs() > 1) {
      h.add(Hallazgo(rubro, '$nombre ${a.abreviatura}→${b.abreviatura}',
          '${a.abreviatura} entregó ${ca.entregada} ml pero ${b.abreviatura} recibió ${cb.recibida} ml',
          Severidad.error));
    }
  }
  return h;
}

/// Base común de infusiones: cantidad, tiempo, ml/h e inicio.
abstract class Infusion {
  Infusion({required this.cantidadMl, required this.tiempoInfusionH, this.inicio});

  double cantidadMl;
  double tiempoInfusionH;
  DateTime? inicio;

  /// Rubros 74, 87, 98, calculado.
  double get mlHora => Formulas.mlPorHora(mililitros: cantidadMl, horas: tiempoInfusionH);

  /// Rubros 76, 89, 100, calculado a partir del inicio.
  DateTime? get termino =>
      inicio?.add(Duration(minutes: (tiempoInfusionH * 60).round()));

  /// Lo que falta por pasar en un momento dado, según la velocidad.
  double faltanteEn(DateTime momento) {
    final i = inicio;
    if (i == null || momento.isBefore(i)) return cantidadMl;
    final horas = momento.difference(i).inMinutes / 60;
    return math.max(0, cantidadMl - mlHora * horas);
  }
}

/// Rubros 71 a 80: NPT / NPP / aminoácidos.
class NutricionParenteral extends Infusion {
  NutricionParenteral({
    required this.componentes,
    required super.cantidadMl,
    required super.tiempoInfusionH,
    super.inicio,
  });

  String componentes;
  final Map<Turno, CierreTurno> cierres = {};
  final Map<Turno, Firma> dobleVerificacion = {};

  List<Hallazgo> validar(Set<Turno> turnos) => [
        if (componentes.trim().isEmpty)
          const Hallazgo(71, 'Nutrición parenteral', 'Faltan los componentes', Severidad.error),
        ..._validarCierres(cierres, 78, 'NPT'),
        for (final t in turnos)
          if (!dobleVerificacion.containsKey(t))
            Hallazgo(80, 'Doble verificación NPT ${t.abreviatura}', 'Falta la firma', Severidad.error),
      ];

  Json toJson() => {
        'componentes': componentes,
        'cantidadMl': cantidadMl,
        'tiempoInfusionH': tiempoInfusionH,
        'inicio': isoOpcional(inicio),
        'cierres': porTurnoJson(cierres, (c) => c.toJson()),
        'dobleVerificacion': porTurnoJson(dobleVerificacion, (f) => f.toJson()),
      };

  factory NutricionParenteral.fromJson(Json j) => NutricionParenteral(
        componentes: j['componentes'] as String,
        cantidadMl: (j['cantidadMl'] as num).toDouble(),
        tiempoInfusionH: (j['tiempoInfusionH'] as num).toDouble(),
        inicio: aFechaOpcional(j['inicio']),
      )
        ..cierres.addAll(porTurnoDesde(j['cierres'], CierreTurno.fromJson))
        ..dobleVerificacion.addAll(porTurnoDesde(j['dobleVerificacion'], (v) => Firma.fromJson(v as Json)));
}

/// Rubro 82.
enum TipoHemocomponente {
  concentradoEritrocitario('Concentrado eritrocitario'),
  sangreTotal('Sangre total'),
  plasmaFrescoCongelado('Plasma fresco congelado'),
  plaquetas('Plaquetas'),
  crioprecipitados('Crioprecipitados');

  const TipoHemocomponente(this.nombre);
  final String nombre;
}

/// Compatibilidad ABO/Rh de referencia general.
/// ⚠️ La verificación oficial la hace el banco de sangre; esto es una
/// segunda barrera para detectar errores de captura.
abstract final class CompatibilidadSanguinea {
  static const _eritrocitos = {
    GrupoSanguineo.o: {GrupoSanguineo.o},
    GrupoSanguineo.a: {GrupoSanguineo.a, GrupoSanguineo.o},
    GrupoSanguineo.b: {GrupoSanguineo.b, GrupoSanguineo.o},
    GrupoSanguineo.ab: {GrupoSanguineo.a, GrupoSanguineo.b, GrupoSanguineo.o, GrupoSanguineo.ab},
  };
  static const _plasma = {
    GrupoSanguineo.o: {GrupoSanguineo.o, GrupoSanguineo.a, GrupoSanguineo.b, GrupoSanguineo.ab},
    GrupoSanguineo.a: {GrupoSanguineo.a, GrupoSanguineo.ab},
    GrupoSanguineo.b: {GrupoSanguineo.b, GrupoSanguineo.ab},
    GrupoSanguineo.ab: {GrupoSanguineo.ab},
  };

  /// `null` si no hay regla para ese componente (plaquetas, crio).
  static bool? aboCompatible(TipoHemocomponente tipo, GrupoSanguineo paciente, GrupoSanguineo donador) =>
      switch (tipo) {
        TipoHemocomponente.concentradoEritrocitario => _eritrocitos[paciente]!.contains(donador),
        TipoHemocomponente.sangreTotal => paciente == donador,
        TipoHemocomponente.plasmaFrescoCongelado => _plasma[paciente]!.contains(donador),
        _ => null,
      };
}

/// Rubros 81 a 93: una transfusión.
class Transfusion extends Infusion {
  Transfusion({
    required this.tipo,
    required this.numeroUnidad,
    required this.grupoComponente,
    required this.rhComponente,
    required super.cantidadMl,
    required super.tiempoInfusionH,
    super.inicio,
    this.reacciones = '',
  });

  final TipoHemocomponente tipo;
  String numeroUnidad;
  GrupoSanguineo grupoComponente;
  FactorRh rhComponente;
  final Map<Turno, CierreTurno> cierres = {};

  /// Rubro 93.
  String reacciones;

  List<Hallazgo> validar(FichaIdentificacion ficha) {
    final h = <Hallazgo>[];
    final campo = '${tipo.nombre} unidad $numeroUnidad';
    if (numeroUnidad.trim().isEmpty) h.add(Hallazgo(84, tipo.nombre, 'Falta el número de unidad', Severidad.error));
    final gp = ficha.grupo, rp = ficha.rh;
    if (gp == null || rp == null) {
      h.add(const Hallazgo(81, 'Grupo y Rh del paciente', 'Requerido antes de transfundir', Severidad.error));
    } else {
      if (CompatibilidadSanguinea.aboCompatible(tipo, gp, grupoComponente) == false) {
        h.add(Hallazgo(85, campo,
            'Grupo ${grupoComponente.texto} NO compatible con paciente ${gp.texto}. Verifique con banco de sangre',
            Severidad.error));
      }
      final usaRh = tipo == TipoHemocomponente.concentradoEritrocitario || tipo == TipoHemocomponente.sangreTotal;
      if (usaRh && rp == FactorRh.negativo && rhComponente == FactorRh.positivo) {
        h.add(Hallazgo(85, campo, 'Rh POSITIVO a paciente Rh NEGATIVO. Verifique con banco de sangre',
            Severidad.error));
      }
    }
    h.addAll(_validarCierres(cierres, 91, campo));
    return h;
  }

  Json toJson() => {
        'tipo': tipo.name,
        'numeroUnidad': numeroUnidad,
        'grupo': grupoComponente.name,
        'rh': rhComponente.name,
        'cantidadMl': cantidadMl,
        'tiempoInfusionH': tiempoInfusionH,
        'inicio': isoOpcional(inicio),
        'cierres': porTurnoJson(cierres, (c) => c.toJson()),
        'reacciones': reacciones,
      };

  factory Transfusion.fromJson(Json j) => Transfusion(
        tipo: TipoHemocomponente.values.byName(j['tipo'] as String),
        numeroUnidad: j['numeroUnidad'] as String,
        grupoComponente: GrupoSanguineo.values.byName(j['grupo'] as String),
        rhComponente: FactorRh.values.byName(j['rh'] as String),
        cantidadMl: (j['cantidadMl'] as num).toDouble(),
        tiempoInfusionH: (j['tiempoInfusionH'] as num).toDouble(),
        inicio: aFechaOpcional(j['inicio']),
        reacciones: j['reacciones'] as String,
      )..cierres.addAll(porTurnoDesde(j['cierres'], CierreTurno.fromJson));
}

/// Rubros 94 a 104: un renglón de soluciones parenterales.
class SolucionParenteral extends Infusion {
  SolucionParenteral({
    required this.tipo,
    required super.cantidadMl,
    required super.tiempoInfusionH,
    super.inicio,
    this.medicamentoDosis = '',
  });

  /// Rubro 94. Incluye medicamentos de alto riesgo (electrolitos
  /// concentrados, sedantes, citotóxicos, insulina, heparina...).
  String tipo;

  /// Rubro 96.
  String medicamentoDosis;

  /// Rubros 101-103: FXP (faltante por pasar) al cierre de cada turno.
  final Map<Turno, double> faltantePorPasar = {};
  final Map<Turno, Firma> dobleVerificacion = {};

  /// FXP sugerido al cierre del turno según la velocidad programada.
  double fxpCalculado(Turno turno, DateTime jornada, HorarioJornada h) =>
      faltanteEn(h.finDeTurno(jornada, turno));

  List<Hallazgo> validar(Set<Turno> turnos) {
    final r = <Hallazgo>[];
    if (tipo.trim().isEmpty) r.add(const Hallazgo(94, 'Solución', 'Falta el tipo de solución', Severidad.error));
    double? anterior;
    for (final t in Turno.values) {
      final f = faltantePorPasar[t];
      if (f == null) continue;
      if (f < 0 || f > cantidadMl) {
        r.add(Hallazgo(101 + t.index, 'FXP $tipo ${t.abreviatura}', 'Debe estar entre 0 y $cantidadMl ml', Severidad.error));
      }
      if (anterior != null && f > anterior + 1) {
        r.add(Hallazgo(101 + t.index, 'FXP $tipo ${t.abreviatura}',
            'El faltante aumentó respecto al turno anterior', Severidad.advertencia));
      }
      anterior = f;
    }
    for (final t in turnos) {
      if (!dobleVerificacion.containsKey(t)) {
        r.add(Hallazgo(104, 'Doble verificación $tipo ${t.abreviatura}', 'Falta la firma', Severidad.error));
      }
    }
    return r;
  }

  Json toJson() => {
        'tipo': tipo,
        'cantidadMl': cantidadMl,
        'tiempoInfusionH': tiempoInfusionH,
        'inicio': isoOpcional(inicio),
        'medicamentoDosis': medicamentoDosis,
        'fxp': porTurnoJson(faltantePorPasar, (v) => v),
        'dobleVerificacion': porTurnoJson(dobleVerificacion, (f) => f.toJson()),
      };

  factory SolucionParenteral.fromJson(Json j) => SolucionParenteral(
        tipo: j['tipo'] as String,
        cantidadMl: (j['cantidadMl'] as num).toDouble(),
        tiempoInfusionH: (j['tiempoInfusionH'] as num).toDouble(),
        inicio: aFechaOpcional(j['inicio']),
        medicamentoDosis: j['medicamentoDosis'] as String,
      )
        ..faltantePorPasar.addAll(porTurnoDesde(j['fxp'], (v) => (v as num).toDouble()))
        ..dobleVerificacion.addAll(porTurnoDesde(j['dobleVerificacion'], (v) => Firma.fromJson(v as Json)));
}

/// Rubros 65 a 104.
class Terapeutica {
  Terapeutica();

  final List<Medicamento> medicamentos = [];
  final List<NutricionParenteral> nutricion = [];
  final List<Transfusion> transfusiones = [];
  final List<SolucionParenteral> soluciones = [];

  List<Hallazgo> validar(FichaIdentificacion ficha, Set<Turno> turnos, HorarioJornada h) => [
        for (final m in medicamentos) ...m.validar(turnos, h),
        for (final n in nutricion) ...n.validar(turnos),
        for (final t in transfusiones) ...t.validar(ficha),
        for (final s in soluciones) ...s.validar(turnos),
      ];

  Json toJson() => {
        'medicamentos': [for (final m in medicamentos) m.toJson()],
        'nutricion': [for (final n in nutricion) n.toJson()],
        'transfusiones': [for (final t in transfusiones) t.toJson()],
        'soluciones': [for (final s in soluciones) s.toJson()],
      };

  factory Terapeutica.fromJson(Json j) => Terapeutica()
    ..medicamentos.addAll([for (final m in listaJson(j['medicamentos'])) Medicamento.fromJson(m)])
    ..nutricion.addAll([for (final n in listaJson(j['nutricion'])) NutricionParenteral.fromJson(n)])
    ..transfusiones.addAll([for (final t in listaJson(j['transfusiones'])) Transfusion.fromJson(t)])
    ..soluciones.addAll([for (final s in listaJson(j['soluciones'])) SolucionParenteral.fromJson(s)]);
}
