import '../comun/hallazgo.dart';
import '../comun/turno.dart';
import '../escalas/escala.dart';
import 'control_liquidos.dart';
import 'hoja_hospitalizacion.dart';

/// Revisión antes de imprimir (RF-09). Junta las validaciones de cada
/// sección y agrega los apartados que la guía pide registrar por turno.
/// Cada hallazgo trae el número de rubro del instructivo.
class ValidadorImpresion {
  const ValidadorImpresion();

  List<Hallazgo> revisar(
    HojaHospitalizacion hoja, {
    required DateTime ahora,
    Set<Turno> turnos = const {Turno.matutino, Turno.vespertino, Turno.nocturno},
  }) {
    final h = hoja.horario;
    final r = <Hallazgo>[
      ...hoja.ficha.validar(ahora),
      ...hoja.signos.validar(hoja.rangos, h),
      ...hoja.valoraciones.validar(),
      ...hoja.dispositivos.validar(ahora),
      ...hoja.piel.validar(riesgoCaidas: _hayRiesgoDeCaidas(hoja)),
      for (final t in hoja.tiemposFuera) ...t.validar(),
      ...hoja.dieta.validar(),
      ...hoja.terapeutica.validar(hoja.ficha, turnos, h),
      ...validarLiquidos(hoja.liquidos, h),
      ...hoja.plan.validar(turnos),
    ];

    void faltaPorTurno(int rubro, String nombre, bool Function(Turno) tiene) {
      for (final t in turnos) {
        if (!tiene(t)) r.add(Hallazgo(rubro, '$nombre ${t.abreviatura}', 'Sin registrar', Severidad.advertencia));
      }
    }

    faltaPorTurno(21, 'Signos vitales', (t) => hoja.signos.tieneDatosEn(t, h));
    faltaPorTurno(28, 'Estado de conciencia', hoja.signos.conciencia.containsKey);
    faltaPorTurno(29, 'Glasgow', (t) => hoja.valoraciones.glasgow.any((g) => g.turno == t && g.completa));
    faltaPorTurno(30, 'EVA valoración inicial', (t) => hoja.valoraciones.dolor[t]?.inicial != null);
    faltaPorTurno(32, 'EVA valoración final', (t) => hoja.valoraciones.dolor[t]?.valoracionFinal != null);
    faltaPorTurno(59, 'Medidas higiénicas', (t) => hoja.piel.higiene[t]?.isNotEmpty ?? false);
    faltaPorTurno(60, 'Escala de Braden', (t) => hoja.piel.braden[t]?.completa ?? false);
    faltaPorTurno(105, 'Control de líquidos', (t) => hoja.liquidos.tieneDatosEn(t, h));
    if (!hoja.valoraciones.downton.any((d) => d.completa)) {
      r.add(const Hallazgo(33, 'Riesgo de caídas (Downton)', 'Sin valorar en la jornada', Severidad.advertencia));
    }
    return r;
  }

  bool _hayRiesgoDeCaidas(HojaHospitalizacion hoja) => hoja.valoraciones.downton
      .any((d) => (d.interpretacion?.nivel.index ?? 0) >= NivelRiesgo.moderado.index);
}
