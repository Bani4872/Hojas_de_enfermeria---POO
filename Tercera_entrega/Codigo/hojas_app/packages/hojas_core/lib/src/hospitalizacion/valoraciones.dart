import '../comun/hallazgo.dart';
import '../comun/json.dart';
import '../comun/turno.dart';
import '../escalas/catalogo_escalas.dart';
import '../escalas/escala.dart';

/// Rubros 30 a 32: dolor (EVA) de un turno.
class ValoracionDolor {
  ValoracionDolor({this.inicial, this.localizacion = '', this.valoracionFinal});

  /// Rubro 30: al inicio del turno (0-10).
  int? inicial;

  /// Rubro 31: sitio anatómico. Ej. "miembro superior izquierdo".
  String localizacion;

  /// Rubro 32: valoración final del turno (0-10).
  int? valoracionFinal;

  Tramo? get interpretacionInicial =>
      inicial == null ? null : CatalogoEscalas.eva.interpretar(inicial!);
  Tramo? get interpretacionFinal =>
      valoracionFinal == null ? null : CatalogoEscalas.eva.interpretar(valoracionFinal!);

  List<Hallazgo> validar(Turno t) {
    final h = <Hallazgo>[];
    for (final (rubro, nombre, v) in [(30, 'EVA inicial', inicial), (32, 'EVA final', valoracionFinal)]) {
      if (v != null && (v < 0 || v > 10)) {
        h.add(Hallazgo(rubro, '$nombre ${t.abreviatura}', 'Debe estar entre 0 y 10', Severidad.error));
      }
    }
    if ((inicial ?? 0) > 0 && localizacion.trim().isEmpty) {
      h.add(Hallazgo(31, 'Localización del dolor ${t.abreviatura}',
          'Hay dolor pero no se anotó dónde', Severidad.advertencia));
    }
    return h;
  }

  Json toJson() =>
      {'inicial': inicial, 'localizacion': localizacion, 'final': valoracionFinal};

  factory ValoracionDolor.fromJson(Object? j) {
    final m = j as Json;
    return ValoracionDolor(
      inicial: enteroOpcional(m['inicial']),
      localizacion: m['localizacion'] as String,
      valoracionFinal: enteroOpcional(m['final']),
    );
  }
}

/// Rubros 28 a 33 que se valoran con escalas.
class Valoraciones {
  Valoraciones();

  /// Rubro 29: al inicio del turno y las necesarias.
  final List<RegistroEscala> glasgow = [];

  /// Rubros 30 a 32.
  final Map<Turno, ValoracionDolor> dolor = {};

  /// Rubro 33: en la hora en que se realizó.
  final List<RegistroEscala> downton = [];

  /// Rubro 33: texto como lo pide la guía, ej. "2 M".
  static String textoDownton(RegistroEscala r) {
    final t = r.interpretacion;
    return t == null ? '-' : '${r.puntaje} ${t.letra}';
  }

  void agregarGlasgow(RegistroEscala r) => _agregar(glasgow, r, CatalogoEscalas.glasgow);
  void agregarDownton(RegistroEscala r) => _agregar(downton, r, CatalogoEscalas.downton);

  void _agregar(List<RegistroEscala> lista, RegistroEscala r, DefinicionEscala esperada) {
    if (r.escala.id != esperada.id) {
      throw ArgumentError('Se esperaba ${esperada.id}, llegó ${r.escala.id}');
    }
    lista
      ..add(r)
      ..sort((a, b) => a.hora.compareTo(b.hora));
  }

  List<Hallazgo> validar() => [
        for (final e in dolor.entries) ...e.value.validar(e.key),
        for (final (rubro, nombre, lista) in [(29, 'Glasgow', glasgow), (33, 'Downton', downton)])
          for (final r in lista)
            if (!r.completa)
              Hallazgo(rubro, '$nombre ${r.turno.abreviatura}',
                  'Escala sin terminar: falta ${r.pendientes.map((i) => i.titulo).join(', ')}',
                  Severidad.advertencia),
      ];

  Json toJson() => {
        'glasgow': [for (final r in glasgow) r.toJson()],
        'dolor': porTurnoJson(dolor, (d) => d.toJson()),
        'downton': [for (final r in downton) r.toJson()],
      };

  factory Valoraciones.fromJson(Json j) {
    final v = Valoraciones();
    v.glasgow.addAll([for (final r in listaJson(j['glasgow'])) RegistroEscala.fromJson(r, CatalogoEscalas.porId)]);
    v.dolor.addAll(porTurnoDesde(j['dolor'], ValoracionDolor.fromJson));
    v.downton.addAll([for (final r in listaJson(j['downton'])) RegistroEscala.fromJson(r, CatalogoEscalas.porId)]);
    return v;
  }
}
