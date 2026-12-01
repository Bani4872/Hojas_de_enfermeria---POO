import '../calculos/formulas.dart';
import '../comun/hallazgo.dart';
import '../comun/json.dart';

/// Rubro 6.
enum Genero {
  hombre('H'),
  mujer('M'),
  otro('O');

  const Genero(this.letra);
  final String letra;
}

/// Rubro 8.
enum GrupoSanguineo {
  a('A'),
  b('B'),
  o('O'),
  ab('AB');

  const GrupoSanguineo(this.texto);
  final String texto;
}

/// Rubro 9.
enum FactorRh {
  positivo('POSITIVO'),
  negativo('NEGATIVO');

  const FactorRh(this.texto);
  final String texto;
}

/// Ficha de identificación y somatometría (rubros 1 a 18).
///
/// Se llena con tinta azul sin importar el turno, salvo alergias (rojo).
class FichaIdentificacion {
  FichaIdentificacion({
    required this.nombre,
    required this.fechaIngreso,
    this.fechaNacimiento,
    this.cama = '',
    this.genero,
    this.numExpediente = '',
    this.grupo,
    this.rh,
    this.servicio = '',
    this.diagnosticoMedico = '',
    this.alergias = '',
    this.pesoKg,
    this.tallaM,
    this.perimetroCefalicoCm,
    this.perimetroAbdominalCm,
  });

  /// Rubro 12: valores que acepta la guía cuando no hay alergias.
  static const sinAlergias = 'Ninguno';
  static const alergiasDesconocidas = 'Desconoce';

  /// Rubro 7: 4 letras + 6 dígitos (fecha de nacimiento del asegurador) +
  /// `/` + tipo de derechohabiente. Ej. `RIJP650928/2`.
  static final formatoExpediente = RegExp(r'^[A-ZÑ&]{4}\d{6}/\d{1,2}$');

  /// Rubro 1: nombre iniciando con nombre y luego apellidos.
  String nombre;

  /// Rubro 3.
  DateTime? fechaNacimiento;

  /// Rubro 5.
  String cama;

  /// Rubro 6.
  Genero? genero;

  /// Rubro 7.
  String numExpediente;

  /// Rubros 8 y 9.
  GrupoSanguineo? grupo;
  FactorRh? rh;

  /// Rubro 10.
  String servicio;

  /// Rubro 11.
  String diagnosticoMedico;

  /// Rubro 12 (tinta roja).
  String alergias;

  /// Rubros 13, 14, 16 y 17.
  double? pesoKg;
  double? tallaM;
  double? perimetroCefalicoCm;
  double? perimetroAbdominalCm;

  /// Necesario para el rubro 18 (días de estancia).
  DateTime fechaIngreso;

  /// Rubro 15, calculado.
  double? get imc => (pesoKg != null && tallaM != null)
      ? Formulas.imc(pesoKg: pesoKg!, tallaM: tallaM!)
      : null;

  /// Rubro 4, calculado: "45" o "6/12".
  String? edad(DateTime hoy) =>
      fechaNacimiento == null ? null : Formulas.edad(fechaNacimiento!, hoy);

  /// Para elegir rangos de signos vitales. Sin fecha se asume adulto.
  bool esPediatrico(DateTime hoy) {
    final n = fechaNacimiento;
    if (n == null) return false;
    return DateTime(n.year + 18, n.month, n.day).isAfter(hoy);
  }

  /// Rubro 18, calculado con la regla de la guía.
  int diasEstancia(DateTime ahora) => Formulas.diasEstancia(fechaIngreso, ahora);

  List<Hallazgo> validar(DateTime hoy) {
    final h = <Hallazgo>[];
    void falta(int rubro, String campo, bool vacio) {
      if (vacio) h.add(Hallazgo(rubro, campo, 'Dato obligatorio vacío', Severidad.error));
    }

    falta(1, 'Nombre', nombre.trim().isEmpty);
    falta(3, 'Fecha de nacimiento', fechaNacimiento == null);
    falta(5, 'Cama', cama.trim().isEmpty);
    falta(6, 'Género', genero == null);
    falta(7, 'Número de expediente', numExpediente.trim().isEmpty);
    falta(10, 'Servicio', servicio.trim().isEmpty);
    falta(11, 'Diagnóstico médico', diagnosticoMedico.trim().isEmpty);
    falta(12, 'Alergias', alergias.trim().isEmpty);

    if (numExpediente.trim().isNotEmpty &&
        !formatoExpediente.hasMatch(numExpediente.trim().toUpperCase())) {
      h.add(const Hallazgo(7, 'Número de expediente',
          'Formato esperado: 4 letras, 6 dígitos y tipo (ej. RIJP650928/2)', Severidad.advertencia));
    }
    if (grupo == null || rh == null) {
      h.add(const Hallazgo(8, 'Grupo y Rh', 'Sin registrar', Severidad.advertencia));
    }
    final n = fechaNacimiento;
    if (n != null && n.isAfter(hoy)) {
      h.add(const Hallazgo(3, 'Fecha de nacimiento', 'Está en el futuro', Severidad.error));
    }
    if (n != null && fechaIngreso.isBefore(n)) {
      h.add(const Hallazgo(18, 'Fecha de ingreso', 'Es anterior al nacimiento', Severidad.error));
    }
    final t = tallaM;
    if (t != null && (t < 0.3 || t > 2.5)) {
      h.add(Hallazgo(14, 'Talla', '$t m fuera de rango; la talla va en metros (ej. 1.60)',
          Severidad.error));
    }
    final p = pesoKg;
    if (p != null && (p < 0.3 || p > 400)) {
      h.add(Hallazgo(13, 'Peso', '$p kg fuera de rango', Severidad.error));
    }
    if (p == null) h.add(const Hallazgo(13, 'Peso', 'Sin registrar', Severidad.advertencia));
    if (t == null) h.add(const Hallazgo(14, 'Talla', 'Sin registrar', Severidad.advertencia));
    return h;
  }

  Json toJson() => {
        'nombre': nombre,
        'fechaIngreso': fechaIngreso.toIso8601String(),
        'fechaNacimiento': isoOpcional(fechaNacimiento),
        'cama': cama,
        'genero': genero?.name,
        'numExpediente': numExpediente,
        'grupo': grupo?.name,
        'rh': rh?.name,
        'servicio': servicio,
        'diagnosticoMedico': diagnosticoMedico,
        'alergias': alergias,
        'pesoKg': pesoKg,
        'tallaM': tallaM,
        'perimetroCefalicoCm': perimetroCefalicoCm,
        'perimetroAbdominalCm': perimetroAbdominalCm,
      };

  factory FichaIdentificacion.fromJson(Json j) => FichaIdentificacion(
        nombre: j['nombre'] as String,
        fechaIngreso: aFecha(j['fechaIngreso']),
        fechaNacimiento: aFechaOpcional(j['fechaNacimiento']),
        cama: j['cama'] as String,
        genero: j['genero'] == null ? null : Genero.values.byName(j['genero'] as String),
        numExpediente: j['numExpediente'] as String,
        grupo: j['grupo'] == null ? null : GrupoSanguineo.values.byName(j['grupo'] as String),
        rh: j['rh'] == null ? null : FactorRh.values.byName(j['rh'] as String),
        servicio: j['servicio'] as String,
        diagnosticoMedico: j['diagnosticoMedico'] as String,
        alergias: j['alergias'] as String,
        pesoKg: decimalOpcional(j['pesoKg']),
        tallaM: decimalOpcional(j['tallaM']),
        perimetroCefalicoCm: decimalOpcional(j['perimetroCefalicoCm']),
        perimetroAbdominalCm: decimalOpcional(j['perimetroAbdominalCm']),
      );
}
