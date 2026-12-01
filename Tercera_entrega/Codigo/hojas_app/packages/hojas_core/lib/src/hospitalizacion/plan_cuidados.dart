import '../comun/hallazgo.dart';
import '../comun/json.dart';
import '../comun/turno.dart';
import 'firma.dart';

/// Rubros 123 a 125 de un turno.
class PlanTurno {
  PlanTurno({this.diagnostico = '', this.intervenciones = '', this.resultado = ''});

  /// Rubro 123: diagnóstico NANDA (etiqueta, definición, características
  /// definitorias / factores relacionados o de riesgo).
  String diagnostico;

  /// Rubro 124: cuidados dependientes e interdependientes.
  String intervenciones;

  /// Rubro 125: resultados esperados (NOC) con las intervenciones realizadas.
  String resultado;

  bool get estaVacio =>
      diagnostico.trim().isEmpty && intervenciones.trim().isEmpty && resultado.trim().isEmpty;

  Json toJson() => {'diagnostico': diagnostico, 'intervenciones': intervenciones, 'resultado': resultado};
  factory PlanTurno.fromJson(Object? o) {
    final j = o as Json;
    return PlanTurno(
      diagnostico: j['diagnostico'] as String,
      intervenciones: j['intervenciones'] as String,
      resultado: j['resultado'] as String,
    );
  }
}

/// Rubro 127: temas de educación para la salud que enumera la guía.
enum TemaEducacion {
  cuidadoCateteresEstomasHeridas('Cuidado de catéteres, estomas y heridas'),
  prevencionAccidentes('Prevención de accidentes'),
  prevencionInfeccionSitioQuirurgico('Prevención de infecciones de sitio quirúrgico en casa'),
  ministracionMedicamentos('Ministración de medicamentos y reacciones adversas'),
  alimentacionSaludable('Alimentación saludable'),
  habitosHigienicos('Hábitos higiénicos'),
  manejoProcedimientos('Manejo correcto de procedimientos'),
  ejercicioRecreacion('Ejercicio / recreación'),
  controlCitas('Control de citas'),
  saludMental('Salud mental'),
  saludBucal('Salud bucal'),
  cuidadosPaliativos('Cuidados paliativos'),
  prevencionSuicidio('Prevención del suicidio');

  const TemaEducacion(this.texto);
  final String texto;
}

/// Rubros 123 a 130.
class PlanCuidados {
  PlanCuidados();

  final Map<Turno, PlanTurno> porTurno = {};

  /// Rubro 126.
  String observaciones = '';

  /// Rubro 127.
  final Set<TemaEducacion> educacion = {};
  String educacionOtros = '';

  /// Rubro 128: cuidados en domicilio (solo al egreso).
  String planAlta = '';

  /// Rubro 129: paciente o familiar que recibe las instrucciones.
  Firma? firmaPacienteFamiliar;

  /// Rubro 130: enfermera(o) responsable por turno (nombre, cédula, firma).
  final Map<Turno, Firma> responsables = {};

  bool get hayEducacionOAlta =>
      educacion.isNotEmpty || educacionOtros.trim().isNotEmpty || planAlta.trim().isNotEmpty;

  List<Hallazgo> validar(Set<Turno> turnos) {
    final h = <Hallazgo>[];
    for (final t in turnos) {
      final p = porTurno[t];
      if (p == null || p.estaVacio) {
        h.add(Hallazgo(123, 'Plan de cuidados ${t.abreviatura}', 'Sin registrar', Severidad.advertencia));
      } else {
        for (final (rubro, nombre, texto) in [
          (123, 'Diagnóstico de enfermería', p.diagnostico),
          (124, 'Intervenciones de enfermería', p.intervenciones),
          (125, 'Resultado o evolución', p.resultado),
        ]) {
          if (texto.trim().isEmpty) {
            h.add(Hallazgo(rubro, '$nombre ${t.abreviatura}', 'Sin registrar', Severidad.advertencia));
          }
        }
      }
      final f = responsables[t];
      if (f == null) {
        h.add(Hallazgo(130, 'Firma ${t.abreviatura}', 'Falta nombre, cédula y firma del responsable',
            Severidad.error));
      } else if (f.cedula.trim().isEmpty) {
        h.add(Hallazgo(130, 'Firma ${t.abreviatura}', 'Falta la cédula profesional', Severidad.error));
      }
    }
    if (hayEducacionOAlta && firmaPacienteFamiliar == null) {
      h.add(const Hallazgo(129, 'Firma del paciente o familiar',
          'Se dio educación o plan de alta sin firma de quien lo recibe', Severidad.advertencia));
    }
    return h;
  }

  Json toJson() => {
        'porTurno': porTurnoJson(porTurno, (p) => p.toJson()),
        'observaciones': observaciones,
        'educacion': [for (final e in educacion) e.name],
        'educacionOtros': educacionOtros,
        'planAlta': planAlta,
        'firmaPacienteFamiliar': firmaPacienteFamiliar?.toJson(),
        'responsables': porTurnoJson(responsables, (f) => f.toJson()),
      };

  factory PlanCuidados.fromJson(Json j) => PlanCuidados()
    ..porTurno.addAll(porTurnoDesde(j['porTurno'], PlanTurno.fromJson))
    ..observaciones = j['observaciones'] as String
    ..educacion.addAll([for (final e in listaTexto(j['educacion'])) TemaEducacion.values.byName(e)])
    ..educacionOtros = j['educacionOtros'] as String
    ..planAlta = j['planAlta'] as String
    ..firmaPacienteFamiliar = Firma.fromJsonOpcional(j['firmaPacienteFamiliar'])
    ..responsables.addAll(porTurnoDesde(j['responsables'], (v) => Firma.fromJson(v as Json)));
}
