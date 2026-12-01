import '../comun/json.dart';
import '../comun/turno.dart';
import 'control_liquidos.dart';
import 'dispositivos.dart';
import 'ficha_identificacion.dart';
import 'firma.dart';
import 'piel_y_cuidados.dart';
import 'plan_cuidados.dart';
import 'signos_vitales.dart';
import 'terapeutica.dart';
import 'tiempo_fuera_y_dieta.dart';
import 'valoraciones.dart';

enum EstadoHoja {
  /// Se está llenando.
  abierta,

  /// Ya se imprimió; falta el segundo paso de verificación (RF-19).
  impresa,

  /// Impresa y verificada: se puede borrar del dispositivo (RNF-05).
  finalizada,
}

/// Registro de quién hizo qué y cuándo (rastreabilidad, RNF-06).
class EventoBitacora {
  const EventoBitacora(this.fecha, this.autor, this.accion);
  final DateTime fecha;
  final String autor;
  final String accion;

  Json toJson() => {'fecha': fecha.toIso8601String(), 'autor': autor, 'accion': accion};
  factory EventoBitacora.fromJson(Json j) =>
      EventoBitacora(aFecha(j['fecha']), j['autor'] as String, j['accion'] as String);
}

/// Hoja de Registros Clínicos de Enfermería Hospitalización (DM-5-9 1/1/1),
/// Guía Operativa 39 del ISSSTE. Una hoja = un paciente en una jornada
/// (7:00 a 7:00).
///
/// Alcance según la guía: hospitalización adultos y pediátricos,
/// tococirugía en área de labor, urgencias adultos y urgencias pediatría.
class HojaHospitalizacion {
  HojaHospitalizacion({
    required this.id,
    required DateTime jornada,
    required this.ficha,
    this.horario = const HorarioJornada(),
  }) : jornada = DateTime(jornada.year, jornada.month, jornada.day);

  static const codigoFormato = 'DM-5-9 1/1/1';
  static const version = 1;

  final String id;

  /// Rubro 2: fecha de la jornada.
  final DateTime jornada;
  final HorarioJornada horario;

  /// Rubros 1-18.
  final FichaIdentificacion ficha;

  /// Rubros 19-28.
  SignosVitales signos = SignosVitales();

  /// Rubros 29-33.
  Valoraciones valoraciones = Valoraciones();

  /// Rubros 34-49.
  Dispositivos dispositivos = Dispositivos();

  /// Rubros 50-62.
  PielYCuidados piel = PielYCuidados();

  /// Rubro 63.
  final List<TiempoFuera> tiemposFuera = [];

  /// Rubro 64.
  Dieta dieta = Dieta();

  /// Rubros 65-104.
  Terapeutica terapeutica = Terapeutica();

  /// Rubros 105-122.
  ControlLiquidos liquidos = ControlLiquidos();

  /// Rubros 123-130.
  PlanCuidados plan = PlanCuidados();

  EstadoHoja _estado = EstadoHoja.abierta;
  EstadoHoja get estado => _estado;

  final List<EventoBitacora> _bitacora = [];
  List<EventoBitacora> get bitacora => List.unmodifiable(_bitacora);

  DateTime get inicio => horario.inicioDe(jornada);

  RangosSignosVitales get rangos =>
      ficha.esPediatrico(jornada) ? RangosSignosVitales.pediatrico : RangosSignosVitales.adulto;

  /// Única forma de modificar la hoja: revisa que siga abierta y deja
  /// constancia en la bitácora.
  void editar(String autor, String accion, void Function(HojaHospitalizacion h) cambio,
      {DateTime? cuando}) {
    if (_estado != EstadoHoja.abierta) {
      throw StateError('La hoja ya fue impresa; no se puede modificar');
    }
    cambio(this);
    _bitacora.add(EventoBitacora(cuando ?? DateTime.now(), autor, accion));
  }

  /// Rubro 130 (RF-11/RF-16): inserta la firma del responsable del turno.
  void firmarTurno(Turno turno, Firma firma) => editar(
      firma.nombre, 'Firma ${turno.abreviatura}', (h) => h.plan.responsables[turno] = firma,
      cuando: firma.fecha);

  /// Tinta de cada rubro (RF-17), según las instrucciones generales.
  /// La ficha va en azul (alergias en rojo); en la gráfica la TA se marca
  /// en azul y la temperatura en rojo; lo demás va con la tinta del turno.
  static Tinta tintaDeRubro(int rubro, {Turno? turno}) {
    if (rubro == 12 || rubro == 20) return Tinta.rojo;
    if (rubro <= 19) return Tinta.azul;
    if (turno == null) throw ArgumentError('El rubro $rubro necesita el turno para saber la tinta');
    return turno.tinta;
  }

  void marcarImpresa(String autor, DateTime cuando) {
    if (_estado != EstadoHoja.abierta) throw StateError('La hoja ya estaba impresa');
    _estado = EstadoHoja.impresa;
    _bitacora.add(EventoBitacora(cuando, autor, 'Impresión'));
  }

  /// Segundo paso de la verificación post-impresión (RF-19).
  void finalizar(String verificadoPor, DateTime cuando) {
    if (_estado != EstadoHoja.impresa) throw StateError('Primero hay que imprimir la hoja');
    _estado = EstadoHoja.finalizada;
    _bitacora.add(EventoBitacora(cuando, verificadoPor, 'Verificación post-impresión'));
  }

  Json toJson() => {
        'formato': codigoFormato,
        'version': version,
        'id': id,
        'jornada': jornada.toIso8601String(),
        'horario': [horario.inicioJornada, horario.inicioVespertino, horario.inicioNocturno],
        'estado': _estado.name,
        'ficha': ficha.toJson(),
        'signos': signos.toJson(),
        'valoraciones': valoraciones.toJson(),
        'dispositivos': dispositivos.toJson(),
        'piel': piel.toJson(),
        'tiemposFuera': [for (final t in tiemposFuera) t.toJson()],
        'dieta': dieta.toJson(),
        'terapeutica': terapeutica.toJson(),
        'liquidos': liquidos.toJson(),
        'plan': plan.toJson(),
        'bitacora': [for (final b in _bitacora) b.toJson()],
      };

  factory HojaHospitalizacion.fromJson(Json j) {
    if (j['formato'] != codigoFormato) throw const FormatException('No es una hoja $codigoFormato');
    if (j['version'] != version) throw FormatException('Versión no soportada: ${j['version']}');
    final hor = listaEnteros(j['horario']);
    return HojaHospitalizacion(
      id: j['id'] as String,
      jornada: aFecha(j['jornada']),
      ficha: FichaIdentificacion.fromJson(j['ficha'] as Json),
      horario: HorarioJornada(inicioJornada: hor[0], inicioVespertino: hor[1], inicioNocturno: hor[2]),
    )
      .._estado = EstadoHoja.values.byName(j['estado'] as String)
      ..signos = SignosVitales.fromJson(j['signos'] as Json)
      ..valoraciones = Valoraciones.fromJson(j['valoraciones'] as Json)
      ..dispositivos = Dispositivos.fromJson(j['dispositivos'] as Json)
      ..piel = PielYCuidados.fromJson(j['piel'] as Json)
      ..tiemposFuera.addAll([for (final t in listaJson(j['tiemposFuera'])) TiempoFuera.fromJson(t)])
      ..dieta = Dieta.fromJson(j['dieta'] as Json)
      ..terapeutica = Terapeutica.fromJson(j['terapeutica'] as Json)
      ..liquidos = ControlLiquidos.fromJson(j['liquidos'] as Json)
      ..plan = PlanCuidados.fromJson(j['plan'] as Json)
      .._bitacora.addAll([for (final b in listaJson(j['bitacora'])) EventoBitacora.fromJson(b)]);
  }
}
