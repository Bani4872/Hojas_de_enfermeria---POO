import 'package:hojas_core/hojas_core.dart';
import 'package:test/test.dart';

import 'ejemplo.dart';

const validador = ValidadorImpresion();

void main() {
  group('Ficha de identificación (1-18)', () {
    test('calcula edad, IMC y días de estancia', () {
      final f = fichaEjemplo();
      expect(f.edad(jornada), '61');
      expect(f.imc!, closeTo(29.30, 0.01));
      expect(f.diasEstancia(DateTime(2026, 11, 26, 9)), 3); // ingresó 24/11 10:30
      expect(f.validar(jornada), isEmpty);
    });

    test('expediente con formato incorrecto y talla en cm', () {
      final f = fichaEjemplo()
        ..numExpediente = '12345'
        ..tallaM = 160;
      final h = f.validar(jornada);
      expect(h.advertencias.single.rubro, 7);
      expect(h.errores.single.rubro, 14);
    });

    test('pediátrico usa sus propios rangos', () {
      final h = HojaHospitalizacion(
          id: 'p', jornada: jornada, ficha: fichaEjemplo()..fechaNacimiento = DateTime(2020));
      expect(h.rangos, same(RangosSignosVitales.pediatrico));
    });
  });

  group('Hoja completa', () {
    test('una hoja bien llenada no genera avisos', () {
      final r = validador.revisar(hojaCompleta(), ahora: DateTime(2026, 11, 27, 6));
      expect(r.map((x) => x.toString()).toList(), isEmpty);
    });

    test('JSON ida y vuelta conserva todo', () {
      final h = hojaCompleta();
      h.editar('Enf. Ana', 'más datos', (h) {
        h.dispositivos.accesos.add(AccesoVenoso(
            tipo: TipoAccesoVenoso.cvpc,
            calibre: '20',
            sitioAnatomico: 'basílica',
            fechaInstalacion: DateTime(2026, 11, 24)));
        h.piel.oxigeno[Turno.matutino] = RegistroOxigeno.mascarilla(3, conReservorio: false);
        h.piel.danoTisular.add(MarcaDanoTisular(VistaCuerpo.posterior, 0.5, 0.8));
        h.piel.descripcionDano = 'UPP grado I sacro';
        h.tiemposFuera.add(TiempoFuera(procedimiento: 'Instalación de CVPC', pacienteCorrecto: true));
        h.terapeutica.medicamentos.add(Medicamento(
            nombreGenerico: 'Paracetamol',
            dosis: '1 g',
            via: 'IV',
            frecuencia: 'c/8 hrs',
            horario: Medicamento.horarioCada(primera: 8, cadaHoras: 8))
          ..ministrar(8));
        h.dieta.consumo[TiempoComida.desayuno] = ConsumoAlimento(alimentos: 'Papilla', porcentaje: 50);
      });
      final copia = HojaHospitalizacion.fromJson(h.toJson());
      expect(copia.toJson(), equals(h.toJson()));
      expect(copia.bitacora, hasLength(2));
    });

    test('rechaza JSON de otro formato', () {
      expect(() => HojaHospitalizacion.fromJson({'formato': 'DM-5-60'}), throwsFormatException);
    });

    test('hoja vacía: avisos con número de rubro', () {
      final h = HojaHospitalizacion(id: 'v', jornada: jornada, ficha: fichaEjemplo());
      final r = validador.revisar(h, ahora: DateTime(2026, 11, 27, 6));
      expect(r.rubros, containsAll([21, 28, 29, 30, 32, 33, 59, 60, 105, 123, 130]));
      expect(r.errores.map((x) => x.campo).toList(), equals(['Firma TM', 'Firma TV', 'Firma TN']));
    });

    test('solo revisa los turnos pedidos', () {
      final h = HojaHospitalizacion(id: 'v', jornada: jornada, ficha: fichaEjemplo());
      final r = validador.revisar(h, ahora: inicio, turnos: {Turno.matutino});
      expect(r.where((x) => x.campo.endsWith('TV')), isEmpty);
    });

    test('impresa ya no se edita; finalizar exige imprimir', () {
      final h = hojaCompleta();
      expect(() => h.finalizar('Jefa', inicio), throwsStateError);
      h.marcarImpresa('Enf TN', inicio);
      expect(() => h.editar('x', 'x', (_) {}), throwsStateError);
      h.finalizar('Jefa', inicio);
      expect(h.estado, EstadoHoja.finalizada);
      expect(h.bitacora.last.accion, 'Verificación post-impresión');
    });

    test('tinta por rubro (RF-17)', () {
      expect(HojaHospitalizacion.tintaDeRubro(1), Tinta.azul);
      expect(HojaHospitalizacion.tintaDeRubro(12), Tinta.rojo);
      expect(HojaHospitalizacion.tintaDeRubro(19), Tinta.azul);
      expect(HojaHospitalizacion.tintaDeRubro(20), Tinta.rojo);
      expect(HojaHospitalizacion.tintaDeRubro(21, turno: Turno.vespertino), Tinta.verde);
      expect(() => HojaHospitalizacion.tintaDeRubro(21), throwsArgumentError);
    });
  });

  group('Signos vitales y gráfica (19-28)', () {
    test('valor imposible es error con su rubro', () {
      final sv = SignosVitales();
      sv.columna(10)[CampoSV.temperatura] = 3.65;
      final r = sv.validar(RangosSignosVitales.adulto, horario);
      expect(r.single.rubro, 20);
      expect(r.single.severidad, Severidad.error);
    });

    test('llenado capilar > 2 s es advertencia', () {
      final sv = SignosVitales();
      sv.columna(9)[CampoSV.llenadoCapilar] = 4;
      expect(sv.validar(RangosSignosVitales.adulto, horario).single.rubro, 26);
    });

    test('TA 120/80 y PAM', () {
      final t = TomaSignosVitales(8)
        ..[CampoSV.sistolica] = 120
        ..[CampoSV.diastolica] = 80;
      expect(t.presionArterial, '120/80');
      expect(t.presionArterialMedia!, closeTo(93.33, 0.01));
    });

    test('filas de la gráfica según la escala impresa', () {
      expect(EscalaGrafica.filaTA(240), 0);
      expect(EscalaGrafica.filaTA(125), 11.5);
      expect(EscalaGrafica.filaTemperatura(37.0), 13);
      expect(EscalaGrafica.filaTemperatura(39.1), closeTo(4.5, 0.001));
      expect(EscalaGrafica.filaTemperatura(42), isNull);
    });

    test('marcas: flechas azules para TA y punto rojo para temperatura', () {
      final sv = SignosVitales();
      sv.columna(8)
        ..[CampoSV.sistolica] = 120
        ..[CampoSV.diastolica] = 80
        ..[CampoSV.temperatura] = 37;
      final m = EscalaGrafica.marcas(sv, horario);
      expect(m.map((x) => x.simbolo).toList(),
          equals([SimboloGrafica.flechaAbajo, SimboloGrafica.flechaArriba, SimboloGrafica.punto]));
      expect(m.map((x) => x.tinta).toSet(), equals({Tinta.azul, Tinta.rojo}));
    });
  });

  group('Dispositivos (34-49)', () {
    test('días catéter, N/A y Maddox ≥ 2 sin retirar', () {
      final a = AccesoVenoso(
          tipo: TipoAccesoVenoso.cvpc,
          calibre: '20',
          sitioAnatomico: 'radial',
          fechaInstalacion: DateTime(2026, 11, 23),
          maddox: 2);
      expect(a.diasCateter(jornada), 3);
      expect(a.textoMantenimiento, 'N/A');
      expect(a.validar(jornada).single.mensaje, contains('RETIRE'));
    });

    test('retiro sin motivo es error', () {
      final s = SondaDrenaje(
          tipo: 'vesical', fechaInstalacion: DateTime(2026, 11, 20), fechaRetiro: DateTime(2026, 11, 26));
      expect(s.validar().single.rubro, 48);
    });
  });

  group('Piel y cuidados (50-62)', () {
    test('texto de oxígeno como en la guía', () {
      expect(RegistroOxigeno.puntasNasales(3).texto, '3');
      expect(RegistroOxigeno.mascarilla(3, conReservorio: true).texto, 'R 3');
      expect(RegistroOxigeno.nebulizador(40, continuo: true).texto, '40% C');
    });

    test('Braden con riesgo exige medidas preventivas', () {
      final p = PielYCuidados()..braden[Turno.matutino] = escalaLlena(CatalogoEscalas.braden, Turno.matutino);
      expect(p.validar(riesgoCaidas: false).single.rubro, 61);
      p.medidasUpp[Turno.matutino] = {MedidaUpp.colchonPresionAlterna};
      expect(p.validar(riesgoCaidas: false), isEmpty);
    });

    test('riesgo de caídas exige medidas', () {
      expect(PielYCuidados().validar(riesgoCaidas: true).single.rubro, 62);
    });
  });

  group('Terapéutica (65-104)', () {
    test('horario a partir del intervalo', () {
      expect(Medicamento.horarioCada(primera: 8, cadaHoras: 8), equals([8, 16, 24]));
      expect(Medicamento.horarioCada(primera: 6, cadaHoras: 6), equals([6, 12, 18, 24]));
    });

    test('dosis no ministrada y falta de doble verificación', () {
      final m = Medicamento(
          nombreGenerico: 'Ceftriaxona', dosis: '1 g', via: 'IV', frecuencia: 'c/12 hrs', horario: [8, 20]);
      final r = m.validar({Turno.matutino}, horario);
      expect(r.map((x) => x.rubro).toList(), equals([69, 70]));
      expect(() => m.ministrar(9), throwsArgumentError);
    });

    test('vía con abreviatura no estándar', () {
      final m = Medicamento(nombreGenerico: 'X', dosis: '1', via: 'SC', frecuencia: 'c/24', horario: [8]);
      expect(m.validar({}, horario).single.rubro, 67);
    });

    test('transfusión ABO incompatible', () {
      final t = Transfusion(
          tipo: TipoHemocomponente.concentradoEritrocitario,
          numeroUnidad: 'U-1',
          grupoComponente: GrupoSanguineo.b,
          rhComponente: FactorRh.positivo,
          cantidadMl: 300,
          tiempoInfusionH: 2);
      expect(t.validar(fichaEjemplo()).single.rubro, 85); // paciente A+
      expect(t.mlHora, 150);
      t.grupoComponente = GrupoSanguineo.o;
      expect(t.validar(fichaEjemplo()), isEmpty);
    });

    test('Rh positivo a paciente Rh negativo', () {
      final t = Transfusion(
          tipo: TipoHemocomponente.concentradoEritrocitario,
          numeroUnidad: 'U-2',
          grupoComponente: GrupoSanguineo.a,
          rhComponente: FactorRh.positivo,
          cantidadMl: 300,
          tiempoInfusionH: 2);
      expect(t.validar(fichaEjemplo()..rh = FactorRh.negativo).single.mensaje, contains('Rh'));
    });

    test('cierres de turno deben cuadrar y encadenarse', () {
      final n = NutricionParenteral(componentes: 'Aminoácidos 10%', cantidadMl: 1000, tiempoInfusionH: 24)
        ..cierres[Turno.matutino] = const CierreTurno(recibida: 1000, ministrada: 300, entregada: 700)
        ..cierres[Turno.vespertino] = const CierreTurno(recibida: 650, ministrada: 300, entregada: 350);
      final r = n.validar({});
      expect(r.single.campo, 'NPT TM→TV');
    });

    test('FXP calculado al cierre de cada turno', () {
      final s = SolucionParenteral(
          tipo: 'Hartmann', cantidadMl: 1000, tiempoInfusionH: 8, inicio: DateTime(2026, 11, 26, 8));
      expect(s.mlHora, 125);
      expect(s.termino, DateTime(2026, 11, 26, 16));
      expect(s.fxpCalculado(Turno.matutino, jornada, horario), 250); // a las 14:00
      expect(s.fxpCalculado(Turno.vespertino, jornada, horario), 0);
    });

    test('FXP que aumenta es sospechoso', () {
      final s = SolucionParenteral(tipo: 'Salina 0.9%', cantidadMl: 1000, tiempoInfusionH: 24)
        ..faltantePorPasar[Turno.matutino] = 700
        ..faltantePorPasar[Turno.vespertino] = 800;
      expect(s.validar({}).single.rubro, 102);
    });
  });

  group('Control de líquidos (105-122)', () {
    test('totales por turno, 24 h y balance con signo', () {
      final c = ControlLiquidos()
        ..registrar(9, ConceptoLiquido.viaOral, 200)
        ..registrar(9, ConceptoLiquido.viaOral, 100) // se acumula
        ..registrar(10, ConceptoLiquido.infusionesParenterales, 125)
        ..registrar(12, ConceptoLiquido.miccion, 400)
        ..registrar(23, ConceptoLiquido.miccion, 300);
      expect(c.totalesPorConcepto(Turno.matutino, horario)[ConceptoLiquido.viaOral], 300);
      expect(c.turno(Turno.matutino, horario).textoBalance, '+25');
      expect(c.total24h(horario).textoBalance, '-275');
      final copia = ControlLiquidos.fromJson(c.toJson());
      expect(copia.total24h(horario).balance, -275);
    });

    test('pérdidas insensibles del turno', () {
      final c = ControlLiquidos()
        ..calcularPerdidasInsensibles(
            Turno.nocturno, horario, Formulas.perdidasInsensiblesPorHora(pesoKg: 70));
      expect(c.turno(Turno.nocturno, horario).egresos, 350); // 10 h × 35 ml
    });

    test('captura sospechosa', () {
      final c = ControlLiquidos()..registrar(9, ConceptoLiquido.miccion, 4000);
      expect(validarLiquidos(c, horario).single.rubro, 112);
    });
  });

  group('Plan de cuidados (123-130)', () {
    test('educación sin firma del familiar', () {
      final p = PlanCuidados()..educacion.add(TemaEducacion.alimentacionSaludable);
      expect(p.validar({}).single.rubro, 129);
    });

    test('firma sin cédula', () {
      final p = PlanCuidados()
        ..porTurno[Turno.matutino] = PlanTurno(diagnostico: 'a', intervenciones: 'b', resultado: 'c')
        ..responsables[Turno.matutino] = Firma(nombre: 'Ana', firmaId: 'f', fecha: inicio);
      expect(p.validar({Turno.matutino}).single.mensaje, contains('cédula'));
    });
  });

  group('Retención y repositorio', () {
    const p = PoliticaRetencion();

    test('sin finalizar se borra a las 24 + 10 h del inicio de la jornada', () {
      final h = hojaCompleta();
      expect(p.debeEliminarse(h, inicio.add(const Duration(hours: 33))), isFalse);
      expect(p.debeEliminarse(h, inicio.add(const Duration(hours: 34))), isTrue);
    });

    test('limpieza del repositorio y copia independiente', () async {
      final repo = RepositorioHojasMemoria();
      final vieja = hojaCompleta();
      await repo.guardar(vieja);
      await repo.guardar(HojaHospitalizacion(id: 'nueva', jornada: DateTime(2026, 11, 27), ficha: fichaEjemplo()));
      vieja.editar('x', 'cambio sin guardar', (h) => h.dieta.indicacion = 'Ayuno');
      expect((await repo.obtener('hoja-1'))!.dieta.indicacion, 'Blanda de 1500 kcal');
      expect(await p.limpiar(repo, DateTime(2026, 11, 28, 2)), equals(['hoja-1']));
    });
  });

  group('Transferencia por QR', () {
    test('lote de hojas ida y vuelta', () async {
      const codec = CodecTransferencia(CifradorNulo(), tamanoFragmento: 400);
      final paquete = PaqueteTransferencia(
          emisor: 'Enf TM', creado: inicio, hojas: [hojaCompleta(), hojaCompleta()]);
      final cod = await codec.codificar(paquete);
      final r = ReensambladorQr(codec);
      for (final f in cod.fragmentos.reversed) {
        r.agregar(f);
      }
      final (recibido, codigo) = await r.terminar();
      expect(codigo, cod.codigoVerificacion);
      expect(recibido.toJson(), equals(paquete.toJson()));
    });
  });
}
