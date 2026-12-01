import '../comun/hallazgo.dart';
import '../comun/json.dart';
import '../comun/turno.dart';
import '../escalas/catalogo_escalas.dart';
import '../escalas/escala.dart';

/// Rubro 50: vistas del diagrama del cuerpo.
enum VistaCuerpo { frontal, posterior, lateral }

/// Una "X" sobre el diagrama. [x] y [y] van de 0 a 1 (relativo a la figura).
class MarcaDanoTisular {
  MarcaDanoTisular(this.vista, this.x, this.y) {
    if (x < 0 || x > 1 || y < 0 || y > 1) {
      throw ArgumentError('Coordenadas fuera de la figura: ($x, $y)');
    }
  }
  final VistaCuerpo vista;
  final double x;
  final double y;

  Json toJson() => {'vista': vista.name, 'x': x, 'y': y};
  factory MarcaDanoTisular.fromJson(Json j) => MarcaDanoTisular(
      VistaCuerpo.values.byName(j['vista'] as String), (j['x'] as num).toDouble(), (j['y'] as num).toDouble());
}

/// Rubro 53: dispositivo de oxigenoterapia.
enum DispositivoOxigeno { puntasNasales, mascarilla, nebulizador, ventilacionMecanica, cpap, otro }

/// Oxígeno de un turno (rubro 53).
class RegistroOxigeno {
  RegistroOxigeno.puntasNasales(double this.litrosMinuto)
      : dispositivo = DispositivoOxigeno.puntasNasales;
  RegistroOxigeno.mascarilla(double this.litrosMinuto, {required bool this.conReservorio})
      : dispositivo = DispositivoOxigeno.mascarilla;
  RegistroOxigeno.nebulizador(int this.fio2, {required bool this.continuo})
      : dispositivo = DispositivoOxigeno.nebulizador;
  RegistroOxigeno.ventilacionMecanica(int this.fio2)
      : dispositivo = DispositivoOxigeno.ventilacionMecanica;
  RegistroOxigeno.cpap(int this.fio2) : dispositivo = DispositivoOxigeno.cpap;
  RegistroOxigeno.otro(String this.descripcion) : dispositivo = DispositivoOxigeno.otro;
  RegistroOxigeno._(this.dispositivo, this.litrosMinuto, this.conReservorio, this.fio2,
      this.continuo, this.descripcion);

  final DispositivoOxigeno dispositivo;
  double? litrosMinuto;
  bool? conReservorio;
  int? fio2;
  bool? continuo;
  String? descripcion;

  /// Lo que se escribe en la casilla, como en los ejemplos de la guía:
  /// puntas "3", mascarilla "S 3" / "R 3", nebulizador "40% C".
  String get texto => switch (dispositivo) {
        DispositivoOxigeno.puntasNasales => _num(litrosMinuto!),
        DispositivoOxigeno.mascarilla => '${conReservorio! ? 'R' : 'S'} ${_num(litrosMinuto!)}',
        DispositivoOxigeno.nebulizador => '$fio2% ${continuo! ? 'C' : 'I'}',
        DispositivoOxigeno.ventilacionMecanica || DispositivoOxigeno.cpap => '$fio2%',
        DispositivoOxigeno.otro => descripcion!,
      };

  List<Hallazgo> validar(Turno t) {
    final f = fio2;
    if (f != null && (f < 21 || f > 100)) {
      return [Hallazgo(53, 'Oxígeno ${t.abreviatura}', 'FiO2 debe estar entre 21 y 100 %', Severidad.error)];
    }
    final l = litrosMinuto;
    if (l != null && (l <= 0 || l > 15)) {
      return [Hallazgo(53, 'Oxígeno ${t.abreviatura}', '$l L/min fuera de rango', Severidad.error)];
    }
    return const [];
  }

  static String _num(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

  Json toJson() => {
        'dispositivo': dispositivo.name,
        'litrosMinuto': litrosMinuto,
        'conReservorio': conReservorio,
        'fio2': fio2,
        'continuo': continuo,
        'descripcion': descripcion,
      };

  factory RegistroOxigeno.fromJson(Object? o) {
    final j = o as Json;
    return RegistroOxigeno._(
      DispositivoOxigeno.values.byName(j['dispositivo'] as String),
      decimalOpcional(j['litrosMinuto']),
      j['conReservorio'] as bool?,
      enteroOpcional(j['fio2']),
      j['continuo'] as bool?,
      j['descripcion'] as String?,
    );
  }
}

/// Rubro 56.
enum CaracteristicaEvacuacion { melena, acolia, conMoco, conSangre, conParasitos }

/// Evacuación de un turno (rubros 54 a 56).
class Evacuacion {
  Evacuacion({this.bristol, this.frecuencia = 0, Set<CaracteristicaEvacuacion>? caracteristicas})
      : caracteristicas = caracteristicas ?? {};

  /// Rubro 54: tipo 1-7.
  int? bristol;

  /// Rubro 55: veces que evacuó en el turno.
  int frecuencia;
  final Set<CaracteristicaEvacuacion> caracteristicas;

  Tramo? get interpretacion => bristol == null ? null : CatalogoEscalas.bristol.interpretar(bristol!);

  List<Hallazgo> validar(Turno t) => [
        if (bristol != null && (bristol! < 1 || bristol! > 7))
          Hallazgo(54, 'Bristol ${t.abreviatura}', 'Debe ser de 1 a 7', Severidad.error),
        if (frecuencia < 0) Hallazgo(55, 'Frecuencia ${t.abreviatura}', 'No puede ser negativa', Severidad.error),
        if (frecuencia > 0 && bristol == null)
          Hallazgo(54, 'Bristol ${t.abreviatura}', 'Evacuó pero no se clasificó', Severidad.advertencia),
      ];

  Json toJson() => {
        'bristol': bristol,
        'frecuencia': frecuencia,
        'caracteristicas': [for (final c in caracteristicas) c.name],
      };

  factory Evacuacion.fromJson(Object? o) {
    final j = o as Json;
    return Evacuacion(
      bristol: enteroOpcional(j['bristol']),
      frecuencia: j['frecuencia'] as int,
      caracteristicas: {for (final c in listaTexto(j['caracteristicas'])) CaracteristicaEvacuacion.values.byName(c)},
    );
  }
}

/// Rubro 57.
enum TipoOstomia { colostomia, ileostomia, urostomia, traqueostomia }

/// Rubro 59.
enum MedidaHigienica { banoRegadera, aseoParcial, banoEsponja, lavadoManos, aseoBucal }

/// Rubro 61: medidas preventivas de úlceras por presión.
enum MedidaUpp { higienePiel, liberadoresPresion, colchonPresionAlterna, almohadillas, cambioPanal, lubricacionPiel }

/// Rubro 62: medidas preventivas de caídas.
enum MedidaCaidas { barandalesEnAlto, contencionMecanica, nivelBajoCama, familiarPermanente, educacionFamiliares, vigilanciaContinua }

/// Rubros 50 a 62.
class PielYCuidados {
  PielYCuidados();

  /// Rubros 50-52.
  final List<MarcaDanoTisular> danoTisular = [];
  String descripcionDano = '';
  final Map<Turno, String> cuidadosPiel = {};

  /// Rubro 53.
  final Map<Turno, RegistroOxigeno> oxigeno = {};

  /// Rubros 54-56.
  final Map<Turno, Evacuacion> evacuacion = {};

  /// Rubros 57-58: tipo de estoma → estado de la piel periostomal.
  final Map<TipoOstomia, String> ostomias = {};

  /// Rubro 59.
  final Map<Turno, Set<MedidaHigienica>> higiene = {};

  /// Rubro 60.
  final Map<Turno, RegistroEscala> braden = {};

  /// Rubro 61 y cambios posturales (columnas de hora encerradas en círculo).
  final Map<Turno, Set<MedidaUpp>> medidasUpp = {};
  final Set<int> cambiosPosturales = {};

  /// Rubro 62.
  final Map<Turno, Set<MedidaCaidas>> medidasCaidas = {};

  void registrarCambioPostural(int columna) {
    if (columna < 1 || columna > 24) throw RangeError.range(columna, 1, 24, 'columna');
    cambiosPosturales.add(columna);
  }

  List<Hallazgo> validar({required bool riesgoCaidas}) {
    final h = <Hallazgo>[];
    if (danoTisular.isNotEmpty && descripcionDano.trim().isEmpty) {
      h.add(const Hallazgo(51, 'Descripción del daño tisular',
          'Hay zonas marcadas sin describir el tipo de daño', Severidad.error));
    }
    for (final e in oxigeno.entries) {
      h.addAll(e.value.validar(e.key));
    }
    for (final e in evacuacion.entries) {
      h.addAll(e.value.validar(e.key));
    }
    for (final e in ostomias.entries) {
      if (e.value.trim().isEmpty) {
        h.add(Hallazgo(58, 'Piel periostomal (${e.key.name})', 'Sin describir', Severidad.advertencia));
      }
    }
    for (final MapEntry(key: t, value: r) in braden.entries) {
      if (!r.completa) {
        h.add(Hallazgo(60, 'Braden ${t.abreviatura}', 'Escala sin terminar', Severidad.advertencia));
      } else if (r.interpretacion!.nivel != NivelRiesgo.bajo && (medidasUpp[t]?.isEmpty ?? true)) {
        h.add(Hallazgo(61, 'Medidas preventivas UPP ${t.abreviatura}',
            '${r.interpretacion!.texto} (${r.puntaje}) sin medidas preventivas marcadas',
            Severidad.advertencia));
      }
    }
    if (riesgoCaidas && medidasCaidas.values.every((m) => m.isEmpty)) {
      h.add(const Hallazgo(62, 'Medidas preventivas de caídas',
          'Hay riesgo de caídas y no se marcó ninguna medida', Severidad.advertencia));
    }
    return h;
  }

  Json toJson() => {
        'danoTisular': [for (final m in danoTisular) m.toJson()],
        'descripcionDano': descripcionDano,
        'cuidadosPiel': porTurnoJson(cuidadosPiel, (s) => s),
        'oxigeno': porTurnoJson(oxigeno, (o) => o.toJson()),
        'evacuacion': porTurnoJson(evacuacion, (e) => e.toJson()),
        'ostomias': {for (final e in ostomias.entries) e.key.name: e.value},
        'higiene': porTurnoJson(higiene, _nombres),
        'braden': porTurnoJson(braden, (r) => r.toJson()),
        'medidasUpp': porTurnoJson(medidasUpp, _nombres),
        'cambiosPosturales': cambiosPosturales.toList()..sort(),
        'medidasCaidas': porTurnoJson(medidasCaidas, _nombres),
      };

  static List<String> _nombres(Set<Enum> s) => [for (final e in s) e.name];

  factory PielYCuidados.fromJson(Json j) {
    Set<T> conjunto<T extends Enum>(Object? v, List<T> valores) =>
        {for (final n in listaTexto(v)) valores.byName(n)};
    return PielYCuidados()
      ..danoTisular.addAll([for (final m in listaJson(j['danoTisular'])) MarcaDanoTisular.fromJson(m)])
      ..descripcionDano = j['descripcionDano'] as String
      ..cuidadosPiel.addAll(porTurnoDesde(j['cuidadosPiel'], (v) => v as String))
      ..oxigeno.addAll(porTurnoDesde(j['oxigeno'], RegistroOxigeno.fromJson))
      ..evacuacion.addAll(porTurnoDesde(j['evacuacion'], Evacuacion.fromJson))
      ..ostomias.addAll({
        for (final e in mapaJson(j['ostomias']).entries) TipoOstomia.values.byName(e.key): e.value as String
      })
      ..higiene.addAll(porTurnoDesde(j['higiene'], (v) => conjunto(v, MedidaHigienica.values)))
      ..braden.addAll(porTurnoDesde(j['braden'], (v) => RegistroEscala.fromJson(v as Json, CatalogoEscalas.porId)))
      ..medidasUpp.addAll(porTurnoDesde(j['medidasUpp'], (v) => conjunto(v, MedidaUpp.values)))
      ..cambiosPosturales.addAll(listaEnteros(j['cambiosPosturales']))
      ..medidasCaidas.addAll(porTurnoDesde(j['medidasCaidas'], (v) => conjunto(v, MedidaCaidas.values)));
  }
}
