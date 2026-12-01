import 'package:hojas_core/hojas_core.dart';

/// Jornada de ejemplo: 26/11/2026, de 7:00 a 7:00.
final jornada = DateTime(2026, 11, 26);
final inicio = DateTime(2026, 11, 26, 7);
const horario = HorarioJornada();

FichaIdentificacion fichaEjemplo() => FichaIdentificacion(
      nombre: 'Juana Pérez López',
      fechaIngreso: DateTime(2026, 11, 24, 10, 30),
      fechaNacimiento: DateTime(1965, 9, 28),
      cama: '214',
      genero: Genero.mujer,
      numExpediente: 'RIJP650928/2',
      grupo: GrupoSanguineo.a,
      rh: FactorRh.positivo,
      servicio: 'Medicina Interna',
      diagnosticoMedico: 'Neumonía adquirida en la comunidad',
      alergias: FichaIdentificacion.sinAlergias,
      pesoKg: 75,
      tallaM: 1.60,
      perimetroAbdominalCm: 92,
    );

Firma firma(String nombre, {DateTime? fecha}) =>
    Firma(nombre: nombre, cedula: '12345678', firmaId: 'firma-$nombre', fecha: fecha ?? inicio);

RegistroEscala escalaLlena(DefinicionEscala e, Turno t, {int opcion = 0}) {
  final r = RegistroEscala(escala: e, hora: inicio, turno: t);
  for (final i in e.items) {
    if (!i.multiple) r.seleccionar(i.id, opcion.clamp(0, i.opciones.length - 1));
  }
  return r;
}

/// Hoja con todo lo que la guía pide en los tres turnos.
HojaHospitalizacion hojaCompleta() {
  final h = HojaHospitalizacion(id: 'hoja-1', jornada: jornada, ficha: fichaEjemplo());
  h.editar('Enf. Ana', 'Llenado de prueba', (h) {
    for (final t in Turno.values) {
      final col = horario.columnasDe(t).first;
      h.signos.columna(col)
        ..[CampoSV.sistolica] = 120
        ..[CampoSV.diastolica] = 80
        ..[CampoSV.temperatura] = 36.5
        ..[CampoSV.frecuenciaCardiaca] = 78
        ..[CampoSV.frecuenciaRespiratoria] = 18
        ..[CampoSV.saturacion] = 95
        ..[CampoSV.llenadoCapilar] = 2;
      h.signos.conciencia[t] = EstadoConciencia.consciente;
      h.valoraciones.agregarGlasgow(escalaLlena(CatalogoEscalas.glasgow, t));
      h.valoraciones.dolor[t] = ValoracionDolor(inicial: 0, valoracionFinal: 0);
      h.piel.higiene[t] = {MedidaHigienica.lavadoManos};
      h.piel.braden[t] = escalaLlena(CatalogoEscalas.braden, t, opcion: 3); // → 22-23 pts
      h.liquidos.registrar(col, ConceptoLiquido.viaOral, 300);
      h.liquidos.registrar(col, ConceptoLiquido.miccion, 250);
      h.plan.porTurno[t] = PlanTurno(
        diagnostico: 'Riesgo de infección R/C procedimiento invasivo',
        intervenciones: 'Cuidados del catéter',
        resultado: 'Sin signos de infección',
      );
      h.plan.responsables[t] = firma('Enf ${t.abreviatura}');
    }
    final downton = RegistroEscala(escala: CatalogoEscalas.downton, hora: inicio, turno: Turno.matutino)
      ..seleccionar('caidas', 0)
      ..seleccionar('mental', 0)
      ..seleccionar('deambulacion', 0);
    h.valoraciones.agregarDownton(downton);
    h.dieta.indicacion = 'Blanda de 1500 kcal';
  }, cuando: inicio);
  return h;
}
