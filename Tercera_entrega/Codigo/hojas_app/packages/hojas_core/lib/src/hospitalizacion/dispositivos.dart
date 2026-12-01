import '../calculos/formulas.dart';
import '../comun/formato.dart';
import '../comun/hallazgo.dart';
import '../comun/json.dart';
import '../escalas/catalogo_escalas.dart';
import '../escalas/escala.dart';

/// Rubro 34: siglas universales del tipo de catéter.
enum TipoAccesoVenoso {
  cvpc('CVPC', 'Catéter Venoso Periférico Corto'),
  cpip('CPIP', 'Catéter Percutáneo de Inserción Periférica'),
  cvc('CVC', 'Catéter Venoso Central');

  const TipoAccesoVenoso(this.siglas, this.descripcion);
  final String siglas;
  final String descripcion;

  /// Rubro 38: en periféricos cortos el mantenimiento es N/A.
  bool get llevaMantenimiento => this != TipoAccesoVenoso.cvpc;
}

/// Un renglón de accesos venosos (rubros 34 a 42).
class AccesoVenoso {
  AccesoVenoso({
    required this.tipo,
    required this.calibre,
    required this.sitioAnatomico,
    required this.fechaInstalacion,
    this.fechaMantenimiento,
    this.fechaRetiro,
    this.motivoRetiro = '',
    this.maddox,
  });

  final TipoAccesoVenoso tipo;

  /// Rubro 35. Ej. "20".
  String calibre;

  /// Rubro 36. Ej. basílica, radial, subclavio, yugular, femoral.
  String sitioAnatomico;

  /// Rubros 37, 38, 40.
  DateTime fechaInstalacion;
  DateTime? fechaMantenimiento;
  DateTime? fechaRetiro;

  /// Rubro 41. Ej. flebitis, extravasación, tiempo de inserción.
  String motivoRetiro;

  /// Rubro 42: grado 0-5.
  int? maddox;

  /// Rubro 39: de la instalación a la fecha actual (o al retiro).
  int diasCateter(DateTime hoy) => Formulas.diasEntre(fechaInstalacion, fechaRetiro ?? hoy);

  /// Rubro 38 como se imprime.
  String get textoMantenimiento =>
      tipo.llevaMantenimiento ? Formato.fecha(fechaMantenimiento) : 'N/A';

  Tramo? get interpretacionMaddox =>
      maddox == null ? null : CatalogoEscalas.maddox.interpretar(maddox!);

  List<Hallazgo> validar(DateTime hoy) {
    final h = <Hallazgo>[];
    final id = '${tipo.siglas} ${sitioAnatomico.isEmpty ? '' : sitioAnatomico}'.trim();
    if (calibre.trim().isEmpty) h.add(Hallazgo(35, 'Calibre $id', 'Sin registrar', Severidad.error));
    if (sitioAnatomico.trim().isEmpty) {
      h.add(Hallazgo(36, 'Sitio anatómico ${tipo.siglas}', 'Sin registrar', Severidad.error));
    }
    if (fechaInstalacion.isAfter(hoy)) {
      h.add(Hallazgo(37, 'Fecha de instalación $id', 'Está en el futuro', Severidad.error));
    }
    final retiro = fechaRetiro;
    if (retiro != null && retiro.isBefore(fechaInstalacion)) {
      h.add(Hallazgo(40, 'Fecha de retiro $id', 'Es anterior a la instalación', Severidad.error));
    }
    if (retiro != null && motivoRetiro.trim().isEmpty) {
      h.add(Hallazgo(41, 'Motivo de retiro $id', 'Se retiró sin anotar el motivo', Severidad.error));
    }
    if (!tipo.llevaMantenimiento && fechaMantenimiento != null) {
      h.add(Hallazgo(38, 'Fecha de mantenimiento $id',
          'En catéter periférico corto se escribe N/A', Severidad.advertencia));
    }
    final m = maddox;
    if (m != null && (m < 0 || m > 5)) {
      h.add(Hallazgo(42, 'Maddox $id', 'Debe ser de 0 a 5', Severidad.error));
    } else if (m != null && m >= 2 && retiro == null) {
      h.add(Hallazgo(42, 'Maddox $id',
          'Grado $m: ${CatalogoEscalas.maddox.interpretar(m).texto}', Severidad.advertencia));
    }
    return h;
  }

  Json toJson() => {
        'tipo': tipo.name,
        'calibre': calibre,
        'sitio': sitioAnatomico,
        'instalacion': fechaInstalacion.toIso8601String(),
        'mantenimiento': isoOpcional(fechaMantenimiento),
        'retiro': isoOpcional(fechaRetiro),
        'motivoRetiro': motivoRetiro,
        'maddox': maddox,
      };

  factory AccesoVenoso.fromJson(Json j) => AccesoVenoso(
        tipo: TipoAccesoVenoso.values.byName(j['tipo'] as String),
        calibre: j['calibre'] as String,
        sitioAnatomico: j['sitio'] as String,
        fechaInstalacion: aFecha(j['instalacion']),
        fechaMantenimiento: aFechaOpcional(j['mantenimiento']),
        fechaRetiro: aFechaOpcional(j['retiro']),
        motivoRetiro: j['motivoRetiro'] as String,
        maddox: enteroOpcional(j['maddox']),
      );
}

/// Un renglón de sondas y drenajes (rubros 44 a 49).
class SondaDrenaje {
  SondaDrenaje({
    required this.tipo,
    required this.fechaInstalacion,
    this.fechaMantenimiento,
    this.fechaRetiro,
    this.motivoRetiro = '',
    this.observaciones = '',
  });

  /// Rubro 44. Ej. orogástrica, vesical, pleural, penrose.
  String tipo;
  DateTime fechaInstalacion;
  DateTime? fechaMantenimiento;
  DateTime? fechaRetiro;

  /// Rubro 48. Ej. innecesario, infección local, disfuncional, incidental.
  String motivoRetiro;

  /// Rubro 49: aspecto del líquido drenado (hemático, purulento, seroso...).
  String observaciones;

  List<Hallazgo> validar() => [
        if (tipo.trim().isEmpty)
          const Hallazgo(44, 'Tipo de dispositivo', 'Sin registrar', Severidad.error),
        if (fechaRetiro != null && fechaRetiro!.isBefore(fechaInstalacion))
          Hallazgo(47, 'Fecha de retiro $tipo', 'Es anterior a la instalación', Severidad.error),
        if (fechaRetiro != null && motivoRetiro.trim().isEmpty)
          Hallazgo(48, 'Motivo del retiro $tipo', 'Se retiró sin anotar el motivo', Severidad.error),
      ];

  Json toJson() => {
        'tipo': tipo,
        'instalacion': fechaInstalacion.toIso8601String(),
        'mantenimiento': isoOpcional(fechaMantenimiento),
        'retiro': isoOpcional(fechaRetiro),
        'motivoRetiro': motivoRetiro,
        'observaciones': observaciones,
      };

  factory SondaDrenaje.fromJson(Json j) => SondaDrenaje(
        tipo: j['tipo'] as String,
        fechaInstalacion: aFecha(j['instalacion']),
        fechaMantenimiento: aFechaOpcional(j['mantenimiento']),
        fechaRetiro: aFechaOpcional(j['retiro']),
        motivoRetiro: j['motivoRetiro'] as String,
        observaciones: j['observaciones'] as String,
      );
}

/// Accesos venosos (34-43) y sondas/drenajes (44-49).
class Dispositivos {
  Dispositivos();

  final List<AccesoVenoso> accesos = [];

  /// Rubro 43: tipo de flebitis, desplazamiento, infiltración, oclusión...
  String observacionesAccesos = '';
  final List<SondaDrenaje> sondas = [];

  List<Hallazgo> validar(DateTime hoy) => [
        for (final a in accesos) ...a.validar(hoy),
        if (accesos.any((a) => (a.maddox ?? 0) > 0) && observacionesAccesos.trim().isEmpty)
          const Hallazgo(43, 'Observaciones de accesos',
              'Hay flebitis: indique si es mecánica, química o sospecha de infección',
              Severidad.advertencia),
        for (final s in sondas) ...s.validar(),
      ];

  Json toJson() => {
        'accesos': [for (final a in accesos) a.toJson()],
        'observacionesAccesos': observacionesAccesos,
        'sondas': [for (final s in sondas) s.toJson()],
      };

  factory Dispositivos.fromJson(Json j) => Dispositivos()
    ..accesos.addAll([for (final a in listaJson(j['accesos'])) AccesoVenoso.fromJson(a)])
    ..observacionesAccesos = j['observacionesAccesos'] as String
    ..sondas.addAll([for (final s in listaJson(j['sondas'])) SondaDrenaje.fromJson(s)]);
}
