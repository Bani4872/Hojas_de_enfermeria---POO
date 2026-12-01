import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:hojas_core/hojas_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../datos/almacenamiento.dart';
import '../ui/comun/firma.dart' show TrazosFirma;

/// Genera la Hoja de Registros Clínicos de Enfermería Hospitalización
/// (DM-5-9 1/1/1) en PDF, una o varias hojas en un solo documento (RF-07,
/// RF-08). Sigue las instrucciones generales de la Guía 39:
/// - tinta por turno (TM azul, TV verde, TN rojo), ficha en azul y alergias
///   en rojo (RF-17);
/// - casillas sin usar cerradas con guion en la tinta del turno;
/// - TA con flechas azules y temperatura con puntos rojos en la gráfica.
class GeneradorPdf {
  GeneradorPdf._(this._fuente, this._negrita);
  final pw.Font _fuente;
  final pw.Font _negrita;

  static const _horario = HorarioJornada();
  static const _tam = 6.5;

  static Future<Uint8List> generar(List<HojaHospitalizacion> hojas, AlmacenFirmas firmas) async {
    final g = GeneradorPdf._(
      pw.Font.ttf(await rootBundle.load('assets/fuentes/DejaVuSansCondensed.ttf')),
      pw.Font.ttf(await rootBundle.load('assets/fuentes/DejaVuSansCondensed-Bold.ttf')),
    );
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: g._fuente, bold: g._negrita),
      title: 'Registros Clínicos de Enfermería Hospitalización',
      creator: 'Hojas de Enfermería Digitales',
    );
    for (final h in hojas) {
      final trazos = <String, TrazosFirma>{};
      for (final id in idsDeFirmas(h)) {
        final t = await firmas.firma(id);
        if (t != null) trazos[id] = TrazosFirma.desdeJson(t);
      }
      g._agregarHoja(doc, h, trazos);
    }
    return doc.save();
  }

  // ───────────── utilidades de dibujo ─────────────

  static PdfColor _color(Tinta t) => PdfColor.fromInt(t.argb);
  static PdfColor _tintaTurno(Turno t) => _color(t.tinta);
  static final _azul = _color(Tinta.azul);
  static final _rojo = _color(Tinta.rojo);

  pw.Widget _t(Object? texto, {PdfColor? color, bool negrita = false, double tam = _tam, pw.TextAlign? alinear}) =>
      pw.Text(Formato.celda(texto),
          textAlign: alinear,
          style: pw.TextStyle(fontSize: tam, color: color, font: negrita ? _negrita : _fuente));

  pw.Widget _celda(Object? texto, {PdfColor? color, bool negrita = false, double? alto, pw.TextAlign? alinear}) =>
      pw.Container(
        height: alto,
        padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        alignment: alinear == pw.TextAlign.center ? pw.Alignment.center : pw.Alignment.centerLeft,
        child: _t(texto, color: color, negrita: negrita, alinear: alinear),
      );

  pw.Widget _encabezado(String t) =>
      pw.Container(color: PdfColors.grey300, padding: const pw.EdgeInsets.all(2), child: _t(t, negrita: true));

  pw.Widget _titulo(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
        child: _t(t, negrita: true, tam: 7.5),
      );

  /// Tabla con encabezado gris y celdas de texto.
  pw.Widget _tabla(List<String> encabezados, List<List<(Object?, PdfColor?)>> filas,
          {Map<int, pw.TableColumnWidth>? anchos}) =>
      pw.Table(
        border: pw.TableBorder.all(width: 0.4),
        columnWidths: anchos,
        children: [
          pw.TableRow(children: [for (final e in encabezados) _encabezado(e)]),
          for (final f in filas) pw.TableRow(children: [for (final (v, c) in f) _celda(v, color: c)]),
        ],
      );

  /// Tabla de casillas por turno (M V N) con "X" en lo realizado.
  pw.Widget _tablaMarcas<T>(String titulo, Map<T, String> nombres, Map<Turno, Set<T>> mapa) => _tabla(
        [titulo, 'M', 'V', 'N'],
        [
          for (final e in nombres.entries)
            [
              (e.value, null),
              for (final t in Turno.values) (mapa[t]?.contains(e.key) ?? false ? 'X' : '-', _tintaTurno(t)),
            ]
        ],
        anchos: const {0: pw.FlexColumnWidth(4)},
      );

  // ───────────── hoja ─────────────

  void _agregarHoja(pw.Document doc, HojaHospitalizacion h, Map<String, TrazosFirma> trazos) {
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.letter.copyWith(marginLeft: 20, marginRight: 20, marginTop: 20, marginBottom: 24),
      header: (ctx) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        _t('ISSSTE · Registros Clínicos de Enfermería Hospitalización', negrita: true, tam: 8),
        _t('Hoja ${ctx.pageNumber}/${ctx.pagesCount}', tam: 7),
      ]),
      footer: (ctx) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        _t('${h.ficha.nombre} · Cama ${h.ficha.cama} · ${Formato.fecha(h.jornada)}', tam: 6),
        _t(HojaHospitalizacion.codigoFormato, tam: 6),
      ]),
      build: (ctx) => [
        _ficha(h),
        _grafica(h),
        _renglonesSignos(h),
        _valoraciones(h),
        ..._dispositivos(h),
        ..._piel(h),
        ..._tiempoFueraYDieta(h),
        ..._terapeutica(h),
        ..._liquidos(h),
        ..._plan(h, trazos),
      ],
    ));
  }

  /// Rubros 1-18: tinta azul, alergias en rojo.
  pw.Widget _ficha(HojaHospitalizacion h) {
    final f = h.ficha;
    final hoy = h.jornada;
    pw.Widget par(String etiqueta, Object? valor, {PdfColor? color}) => pw.Padding(
          padding: const pw.EdgeInsets.only(right: 8, bottom: 2),
          child: pw.RichText(
            text: pw.TextSpan(children: [
              pw.TextSpan(text: '$etiqueta: ', style: pw.TextStyle(fontSize: 7, font: _negrita)),
              pw.TextSpan(text: Formato.celda(valor), style: pw.TextStyle(fontSize: 7, color: color ?? _azul)),
            ]),
          ),
        );
    final imc = f.pesoKg != null && f.tallaM != null && f.tallaM! <= 3 ? f.imc : null;
    return pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.4)),
      padding: const pw.EdgeInsets.all(4),
      child: pw.Wrap(children: [
        par('Nombre', f.nombre),
        par('Fecha', Formato.fecha(hoy)),
        par('Fecha de nacimiento', Formato.fecha(f.fechaNacimiento)),
        par('Edad', f.edad(hoy)),
        par('No. cama', f.cama),
        par('Género', f.genero?.letra),
        par('Núm. expediente', f.numExpediente),
        par('Grupo', f.grupo?.texto),
        par('Rh', f.rh?.texto),
        par('Servicio', f.servicio),
        par('Diagnóstico médico', f.diagnosticoMedico),
        par('Alergias', f.alergias, color: _rojo),
        par('Peso', f.pesoKg == null ? null : '${_n(f.pesoKg)} kg'),
        par('Talla', f.tallaM == null ? null : '${f.tallaM!.toStringAsFixed(2)} m'),
        par('IMC', imc == null ? null : imc.toStringAsFixed(1)),
        par('Perímetro cefálico', f.perimetroCefalicoCm == null ? null : '${_n(f.perimetroCefalicoCm)} cm'),
        par('Perímetro abdominal', f.perimetroAbdominalCm == null ? null : '${_n(f.perimetroAbdominalCm)} cm'),
        par('Días de estancia', f.diasEstancia(h.inicio.add(const Duration(hours: 23, minutes: 59)))),
      ]),
    );
  }

  static String _n(num? v) => v == null ? '-' : (v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1));

  // Medidas de la gráfica.
  static const _wEtiqueta = 26.0, _wCol = 21.0, _hFila = 8.5, _hEnc = 10.0;

  Map<int, pw.TableColumnWidth> get _anchosGrafica => {
        0: const pw.FixedColumnWidth(_wEtiqueta),
        1: const pw.FixedColumnWidth(_wEtiqueta),
        for (var i = 0; i < 24; i++) i + 2: const pw.FixedColumnWidth(_wCol),
      };

  /// Rubros 19-20: rejilla con escalas impresas + marcas encima.
  pw.Widget _grafica(HojaHospitalizacion h) {
    final columnas = _horario.columnas;
    final filas = EscalaGrafica.filasTA.length;
    final tabla = pw.Table(
      border: pw.TableBorder.all(width: 0.3, color: PdfColors.grey600),
      columnWidths: _anchosGrafica,
      children: [
        pw.TableRow(children: [
          _celda('TA', negrita: true, alto: _hEnc, alinear: pw.TextAlign.center),
          _celda('T °C', negrita: true, alto: _hEnc, alinear: pw.TextAlign.center),
          for (final c in columnas)
            _celda(c, color: _tintaTurno(_horario.turnoDeColumna(c)), alto: _hEnc, alinear: pw.TextAlign.center),
        ]),
        for (var r = 0; r < filas; r++)
          pw.TableRow(children: [
            _celda(EscalaGrafica.filasTA[r], alto: _hFila, alinear: pw.TextAlign.center),
            _celda(EscalaGrafica.filasTemperatura[r], alto: _hFila, alinear: pw.TextAlign.center),
            for (var i = 0; i < 24; i++) pw.SizedBox(height: _hFila),
          ]),
      ],
    );
    final marcas = EscalaGrafica.marcas(h.signos, _horario);
    const ancho = _wEtiqueta * 2 + _wCol * 24;
    final alto = _hEnc + _hFila * filas;

    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 6),
      child: pw.Stack(children: [
        tabla,
        pw.Positioned(
          left: 0,
          top: 0,
          child: pw.CustomPaint(
            size: PdfPoint(ancho, alto),
            painter: (canvas, tam) {
              // En PDF el origen está abajo a la izquierda: se invierte y.
              PdfPoint p(int col, double fila) => PdfPoint(
                    _wEtiqueta * 2 + (_horario.indiceDeColumna(col) + 0.5) * _wCol,
                    tam.y - (_hEnc + (fila + 0.5) * _hFila),
                  );
              final temps = marcas.where((m) => m.simbolo == SimboloGrafica.punto).toList();
              canvas
                ..setStrokeColor(_rojo)
                ..setFillColor(_rojo)
                ..setLineWidth(0.8);
              for (var i = 1; i < temps.length; i++) {
                final a = p(temps[i - 1].columna, temps[i - 1].fila), b = p(temps[i].columna, temps[i].fila);
                canvas
                  ..moveTo(a.x, a.y)
                  ..lineTo(b.x, b.y)
                  ..strokePath();
              }
              for (final m in temps) {
                final c = p(m.columna, m.fila);
                canvas
                  ..drawEllipse(c.x, c.y, 1.8, 1.8)
                  ..fillPath();
              }
              canvas.setFillColor(_azul);
              for (final m in marcas.where((m) => m.simbolo != SimboloGrafica.punto)) {
                final c = p(m.columna, m.fila);
                // Flecha abajo (sistólica): punta hacia abajo = y menor en PDF.
                final s = m.simbolo == SimboloGrafica.flechaAbajo ? -1.0 : 1.0;
                canvas
                  ..moveTo(c.x, c.y + 3 * s)
                  ..lineTo(c.x - 3.5, c.y - 3 * s)
                  ..lineTo(c.x + 3.5, c.y - 3 * s)
                  ..closePath()
                  ..fillPath();
              }
            },
          ),
        ),
      ]),
    );
  }

  /// Rubros 21-27, con la tinta del turno de cada columna.
  pw.Widget _renglonesSignos(HojaHospitalizacion h) {
    final tomas = {for (final t in h.signos.tomas(_horario)) t.columna: t};
    pw.TableRow renglon(String nombre, String Function(TomaSignosVitales t) valor) => pw.TableRow(children: [
          _celda(nombre),
          for (final c in _horario.columnas)
            _celda(tomas[c] == null ? null : valor(tomas[c]!),
                color: _tintaTurno(_horario.turnoDeColumna(c)), alinear: pw.TextAlign.center),
        ]);
    String v(TomaSignosVitales t, CampoSV c) => _n(t[c]);
    return pw.Table(
      border: pw.TableBorder.all(width: 0.3),
      columnWidths: {
        0: const pw.FixedColumnWidth(_wEtiqueta * 2),
        for (var i = 0; i < 24; i++) i + 1: const pw.FixedColumnWidth(_wCol),
      },
      children: [
        renglon('Frecuencia cardiaca', (t) => v(t, CampoSV.frecuenciaCardiaca)),
        renglon('Frecuencia respiratoria', (t) => v(t, CampoSV.frecuenciaRespiratoria)),
        renglon('Presión arterial mm/Hg', (t) => t.presionArterial ?? '-'),
        renglon('PVC cmH2O', (t) => v(t, CampoSV.presionVenosaCentral)),
        renglon('Saturación O2 %', (t) => v(t, CampoSV.saturacion)),
        renglon('Llenado capilar s', (t) => v(t, CampoSV.llenadoCapilar)),
        renglon('Glucemia capilar mg/dl', (t) => v(t, CampoSV.glucemia)),
      ],
    );
  }

  /// Rubros 28-33.
  pw.Widget _valoraciones(HojaHospitalizacion h) {
    final v = h.valoraciones;
    String glasgow(Turno t) => v.glasgow
        .where((g) => g.turno == t && g.completa)
        .map((g) => '${g.puntaje} (${Formato.hora(g.hora)})')
        .join(', ');
    String downton(Turno t) => v.downton
        .where((g) => g.turno == t && g.completa)
        .map((g) => '${Valoraciones.textoDownton(g)} (${Formato.hora(g.hora)})')
        .join(', ');
    String conciencia(Turno t) => switch (h.signos.conciencia[t]) {
          EstadoConciencia.consciente => 'Consciente',
          EstadoConciencia.somnoliento => 'Somnoliento',
          EstadoConciencia.estuporoso => 'Estuporoso',
          EstadoConciencia.coma => 'Coma',
          null => '-',
        };
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 4),
      child: _tabla(
        ['Turno', 'Estado de conciencia', 'Glasgow', 'EVA inicial', 'Localización', 'EVA final', 'Riesgo de caídas Downton'],
        [
          for (final t in Turno.values)
            [
              (t.abreviatura, _tintaTurno(t)),
              (conciencia(t), _tintaTurno(t)),
              (glasgow(t), _tintaTurno(t)),
              (v.dolor[t]?.inicial, _tintaTurno(t)),
              (v.dolor[t]?.localizacion, _tintaTurno(t)),
              (v.dolor[t]?.valoracionFinal, _tintaTurno(t)),
              (downton(t), _tintaTurno(t)),
            ]
        ],
      ),
    );
  }

  /// Tinta del turno en el que se registró algo (por fecha).
  PdfColor _tintaDe(DateTime? momento) => momento == null ? PdfColors.black : _tintaTurno(_horario.turnoDe(momento));

  /// Rubros 34-49.
  List<pw.Widget> _dispositivos(HojaHospitalizacion h) {
    final d = h.dispositivos;
    return [
      _titulo('Accesos venosos (34-42)'),
      _tabla(
        ['Acceso', 'Calibre', 'Sitio', 'Instalación', 'Mantenimiento', 'Días', 'Retiro', 'Motivo', 'Maddox'],
        [
          for (final a in d.accesos)
            [
              (a.tipo.siglas, null),
              (a.calibre, null),
              (a.sitioAnatomico, null),
              (Formato.fecha(a.fechaInstalacion), null),
              (a.textoMantenimiento, null),
              (a.diasCateter(h.jornada), null),
              (Formato.fecha(a.fechaRetiro), _tintaDe(a.fechaRetiro)),
              (a.motivoRetiro, _tintaDe(a.fechaRetiro)),
              (a.maddox, null),
            ],
          if (d.accesos.isEmpty) [for (var i = 0; i < 9; i++) ('-', null)],
        ],
      ),
      _celda('Observaciones (43): ${Formato.celda(d.observacionesAccesos)}'),
      _titulo('Sondas y drenajes (44-49)'),
      _tabla(
        ['Tipo de dispositivo', 'Instalación', 'Mantenimiento', 'Retiro', 'Motivo del retiro', 'Observaciones'],
        [
          for (final s in d.sondas)
            [
              (s.tipo, null),
              (Formato.fecha(s.fechaInstalacion), null),
              (Formato.fecha(s.fechaMantenimiento), null),
              (Formato.fecha(s.fechaRetiro), null),
              (s.motivoRetiro, null),
              (s.observaciones, null),
            ],
          if (d.sondas.isEmpty) [for (var i = 0; i < 6; i++) ('-', null)],
        ],
      ),
    ];
  }

  static const _higiene = {
    MedidaHigienica.banoRegadera: 'Baño en regadera',
    MedidaHigienica.aseoParcial: 'Aseo parcial',
    MedidaHigienica.banoEsponja: 'Baño de esponja',
    MedidaHigienica.lavadoManos: 'Lavado de manos',
    MedidaHigienica.aseoBucal: 'Aseo bucal',
  };
  static const _upp = {
    MedidaUpp.higienePiel: 'Higiene de la piel',
    MedidaUpp.liberadoresPresion: 'Uso de liberadores de presión',
    MedidaUpp.colchonPresionAlterna: 'Uso de colchón de presión alterna',
    MedidaUpp.almohadillas: 'Almohadillas',
    MedidaUpp.cambioPanal: 'Cambio de pañal',
    MedidaUpp.lubricacionPiel: 'Lubricación de la piel',
  };
  static const _caidas = {
    MedidaCaidas.barandalesEnAlto: 'Barandales en alto',
    MedidaCaidas.contencionMecanica: 'Contención mecánica',
    MedidaCaidas.nivelBajoCama: 'Nivel bajo de cama',
    MedidaCaidas.familiarPermanente: 'Familiar permanente',
    MedidaCaidas.educacionFamiliares: 'Educación a familiares',
    MedidaCaidas.vigilanciaContinua: 'Vigilancia continua',
  };

  /// Rubros 50-62.
  List<pw.Widget> _piel(HojaHospitalizacion h) {
    final p = h.piel;
    String evacuacion(Turno t) {
      final e = p.evacuacion[t];
      if (e == null) return '-';
      final car = e.caracteristicas.map((c) => switch (c) {
            CaracteristicaEvacuacion.melena => 'melena',
            CaracteristicaEvacuacion.acolia => 'acolia',
            CaracteristicaEvacuacion.conMoco => 'c/moco',
            CaracteristicaEvacuacion.conSangre => 'c/sangre',
            CaracteristicaEvacuacion.conParasitos => 'c/parásitos',
          });
      return 'Bristol ${e.bristol ?? '-'} · Frec. ${e.frecuencia}${car.isEmpty ? '' : ' · ${car.join(', ')}'}';
    }

    String braden(Turno t) {
      final b = p.braden[t];
      return b == null || !b.completa ? '-' : '${b.puntaje} ${b.interpretacion!.texto}';
    }

    return [
      _titulo('Piel, oxígeno, evacuación y ostomías (50-58)'),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.SizedBox(width: 120, height: 80, child: _diagramaCuerpo(p.danoTisular)),
        pw.SizedBox(width: 6),
        pw.Expanded(
          child: _tabla(
            ['Turno', 'Cuidados de la piel (52)', 'Oxígeno (53)', 'Evacuación (54-56)', 'Braden (60)'],
            [
              for (final t in Turno.values)
                [
                  (t.abreviatura, _tintaTurno(t)),
                  (p.cuidadosPiel[t], _tintaTurno(t)),
                  (p.oxigeno[t]?.texto, _tintaTurno(t)),
                  (evacuacion(t), _tintaTurno(t)),
                  (braden(t), _tintaTurno(t)),
                ]
            ],
            anchos: const {0: pw.FixedColumnWidth(22)},
          ),
        ),
      ]),
      _celda('Descripción del daño tisular (51): ${Formato.celda(p.descripcionDano)}'),
      _celda('Ostomías (57-58): ${p.ostomias.isEmpty ? '-' : p.ostomias.entries.map((e) => '${e.key.name}: ${Formato.celda(e.value)}').join(' · ')}'),
      pw.SizedBox(height: 4),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(child: _tablaMarcas('Medidas higiénicas (59)', _higiene, p.higiene)),
        pw.SizedBox(width: 4),
        pw.Expanded(child: _tablaMarcas('Medidas preventivas UPP (61)', _upp, p.medidasUpp)),
        pw.SizedBox(width: 4),
        pw.Expanded(child: _tablaMarcas('Medidas preventivas caídas (62)', _caidas, p.medidasCaidas)),
      ]),
      _celda('Cambios posturales (horas): '
          '${p.cambiosPosturales.isEmpty ? '-' : Formato.horario([for (final c in _horario.columnas) if (p.cambiosPosturales.contains(c)) c])}'),
    ];
  }

  /// Figuras simples (frente, espalda, perfil) con las X del rubro 50.
  pw.Widget _diagramaCuerpo(List<MarcaDanoTisular> marcas) => pw.Row(children: [
        for (final v in VistaCuerpo.values)
          pw.Expanded(
            child: pw.CustomPaint(
              size: const PdfPoint(40, 80),
              painter: (canvas, s) {
                final w = s.x, h = s.y;
                // y invertida: convertir coordenadas "desde arriba".
                void rect(double x, double y, double ancho, double alto) =>
                    canvas.drawRect(w * x, h - h * (y + alto), w * ancho, h * alto);
                canvas
                  ..setStrokeColor(PdfColors.grey700)
                  ..setLineWidth(0.5);
                final lateral = v == VistaCuerpo.lateral;
                final ancho = lateral ? 0.22 : 0.40;
                rect(0.5 - ancho / 2, 0.15, ancho, 0.35);
                if (lateral) {
                  rect(0.40, 0.49, 0.20, 0.47);
                  rect(0.44, 0.17, 0.12, 0.33);
                } else {
                  rect(0.31, 0.49, 0.17, 0.47);
                  rect(0.52, 0.49, 0.17, 0.47);
                  rect(0.12, 0.16, 0.14, 0.34);
                  rect(0.74, 0.16, 0.14, 0.34);
                }
                canvas
                  ..strokePath()
                  ..drawEllipse(w * 0.5, h - h * 0.08, w * 0.13, w * 0.13)
                  ..strokePath()
                  ..setStrokeColor(_rojo)
                  ..setLineWidth(1);
                for (final m in marcas.where((m) => m.vista == v)) {
                  final x = m.x * w, y = h - m.y * h;
                  canvas
                    ..moveTo(x - 3, y - 3)
                    ..lineTo(x + 3, y + 3)
                    ..moveTo(x - 3, y + 3)
                    ..lineTo(x + 3, y - 3)
                    ..strokePath();
                }
              },
            ),
          ),
      ]);

  /// Rubros 63-64.
  List<pw.Widget> _tiempoFueraYDieta(HojaHospitalizacion h) {
    String sn(bool? b) => b == null ? '-' : (b ? 'Sí' : 'No');
    final d = h.dieta;
    return [
      _titulo('Tiempo fuera (63)'),
      _tabla(
        ['Procedimiento', 'Paciente correcto', 'Procedimiento correcto', 'Material completo', 'Esterilización vigente', 'Incidentes', 'Observaciones'],
        [
          for (final t in h.tiemposFuera)
            [
              (t.procedimiento, null),
              (sn(t.pacienteCorrecto), null),
              (sn(t.procedimientoCorrecto), null),
              (sn(t.materialCompleto), null),
              (sn(t.esterilizacionVigente), null),
              (sn(t.incidentes), null),
              (t.observaciones, null),
            ],
          if (h.tiemposFuera.isEmpty) [for (var i = 0; i < 7; i++) ('-', null)],
        ],
      ),
      _titulo('Dieta (64): ${Formato.celda(d.indicacion)}'),
      _tabla(
        [for (final t in TiempoComida.values) t.nombre],
        [
          [
            for (final t in TiempoComida.values)
              (t.esColacion && !d.conColaciones ? '-' : d.consumo[t]?.texto, _tintaTurno(t.turno)),
          ]
        ],
      ),
    ];
  }

  /// Horas del medicamento; las ministradas van en un círculo de la tinta del
  /// turno (rubro 69).
  pw.Widget _horas(Medicamento m) => pw.Wrap(spacing: 2, runSpacing: 1, children: [
        for (final hora in m.horario)
          pw.Container(
            width: 12,
            height: 12,
            alignment: pw.Alignment.center,
            decoration: m.ministradas.contains(hora)
                ? pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    border: pw.Border.all(color: _tintaTurno(_horario.turnoDeColumna(hora)), width: 0.8))
                : null,
            child: _t(hora, color: _tintaTurno(_horario.turnoDeColumna(hora)), tam: 6),
          ),
      ]);

  String _firmas(Map<Turno, Firma> f) =>
      f.isEmpty ? '-' : Turno.values.where(f.containsKey).map((t) => '${t.abreviatura}: ${f[t]!.nombre}').join(' / ');

  /// Rubros 65-104.
  List<pw.Widget> _terapeutica(HojaHospitalizacion h) {
    final t = h.terapeutica;
    String hora(DateTime? d) => d == null ? '-' : '${d.hour}';
    return [
      _titulo('Medicamentos (65-70)'),
      pw.Table(
        border: pw.TableBorder.all(width: 0.4),
        columnWidths: const {0: pw.FlexColumnWidth(3), 4: pw.FlexColumnWidth(3), 5: pw.FlexColumnWidth(3)},
        children: [
          pw.TableRow(children: [
            for (final e in ['Nombre genérico', 'Dosis', 'Vía', 'Frecuencia', 'Hora', 'Doble verificación']) _encabezado(e)
          ]),
          for (final m in t.medicamentos)
            pw.TableRow(children: [
              _celda(m.nombreGenerico),
              _celda(m.dosis),
              _celda(m.via),
              _celda(m.frecuencia),
              pw.Padding(padding: const pw.EdgeInsets.all(1), child: _horas(m)),
              _celda(_firmas(m.dobleVerificacion)),
            ]),
          if (t.medicamentos.isEmpty) pw.TableRow(children: [for (var i = 0; i < 6; i++) _celda('-')]),
        ],
      ),
      _titulo('NTP / NPP / Aminoácidos (71-80)'),
      _tabla(
        ['Componentes', 'ml', 'Tiempo', 'ml/h', 'Inicio', 'Término', 'Recibida', 'Ministrada', 'Entregada', 'Doble verificación'],
        [
          for (final n in t.nutricion)
            [
              (n.componentes, null),
              (_n(n.cantidadMl), null),
              ('${_n(n.tiempoInfusionH)} h', null),
              (_n(n.mlHora), null),
              (hora(n.inicio), null),
              (hora(n.termino), null),
              (Turno.values.map((x) => _n(n.cierres[x]?.recibida)).join(' / '), null),
              (Turno.values.map((x) => _n(n.cierres[x]?.ministrada)).join(' / '), null),
              (Turno.values.map((x) => _n(n.cierres[x]?.entregada)).join(' / '), null),
              (_firmas(n.dobleVerificacion), null),
            ],
          if (t.nutricion.isEmpty) [for (var i = 0; i < 10; i++) ('-', null)],
        ],
      ),
      _titulo('Transfusión de hemocomponentes (81-93) · Paciente: ${h.ficha.grupo?.texto ?? '-'} ${h.ficha.rh?.texto ?? '-'}'),
      _tabla(
        ['Tipo', 'ml', 'Unidad', 'Grupo y Rh', 'Tiempo', 'ml/h', 'Inicio', 'Término', 'Rec. / Min. / Ent. (M · V · N)', 'Reacciones'],
        [
          for (final x in t.transfusiones)
            [
              (x.tipo.nombre, null),
              (_n(x.cantidadMl), null),
              (x.numeroUnidad, null),
              ('${x.grupoComponente.texto} ${x.rhComponente.texto}', null),
              ('${_n(x.tiempoInfusionH)} h', null),
              (_n(x.mlHora), null),
              (hora(x.inicio), null),
              (hora(x.termino), null),
              (
                Turno.values
                    .map((tt) => x.cierres[tt] == null
                        ? '-'
                        : '${_n(x.cierres[tt]!.recibida)}/${_n(x.cierres[tt]!.ministrada)}/${_n(x.cierres[tt]!.entregada)}')
                    .join(' · '),
                null
              ),
              (x.reacciones, null),
            ],
          if (t.transfusiones.isEmpty) [for (var i = 0; i < 10; i++) ('-', null)],
        ],
      ),
      _titulo('Soluciones parenterales (94-104)'),
      _tabla(
        ['Tipo de solución', 'ml', 'Medicamento / dosis', 'Tiempo', 'ml/h', 'Inicio', 'Término', 'FXP M', 'FXP V', 'FXP N', 'Doble verificación'],
        [
          for (final s in t.soluciones)
            [
              (s.tipo, null),
              (_n(s.cantidadMl), null),
              (s.medicamentoDosis, null),
              ('${_n(s.tiempoInfusionH)} h', null),
              (_n(s.mlHora), null),
              (hora(s.inicio), null),
              (hora(s.termino), null),
              for (final tt in Turno.values) (_n(s.faltantePorPasar[tt]), _tintaTurno(tt)),
              (_firmas(s.dobleVerificacion), null),
            ],
          if (t.soluciones.isEmpty) [for (var i = 0; i < 11; i++) ('-', null)],
        ],
        anchos: const {0: pw.FlexColumnWidth(2.5), 2: pw.FlexColumnWidth(2), 10: pw.FlexColumnWidth(2.5)},
      ),
    ];
  }

  /// Rubros 105-122.
  List<pw.Widget> _liquidos(HojaHospitalizacion h) {
    final l = h.liquidos;
    final conceptos = ConceptoLiquido.values;
    final dia = l.total24h(_horario);
    return [
      _titulo('Control de líquidos (105-122)'),
      pw.Table(
        border: pw.TableBorder.all(width: 0.3),
        children: [
          pw.TableRow(children: [_encabezado('Hora'), for (final c in conceptos) _encabezado(c.nombre)]),
          for (final col in _horario.columnas)
            pw.TableRow(children: [
              _celda('${col.toString().padLeft(2, '0')}:00'),
              for (final c in conceptos)
                _celda(l.celda(col, c) == 0 ? '-' : _n(l.celda(col, c)),
                    color: _tintaTurno(_horario.turnoDeColumna(col)), alinear: pw.TextAlign.center),
            ]),
          for (final t in Turno.values)
            pw.TableRow(children: [
              _celda('Total ${t.abreviatura}', color: _tintaTurno(t), negrita: true),
              for (final c in conceptos)
                _celda(_n(l.totalesPorConcepto(t, _horario)[c]), color: _tintaTurno(t), alinear: pw.TextAlign.center),
            ]),
        ],
      ),
      pw.SizedBox(height: 3),
      _tabla(
        ['Turno', 'Ingresos', 'Egresos', 'Balance'],
        [
          for (final t in Turno.values)
            [
              (t.nombre, _tintaTurno(t)),
              (_n(l.turno(t, _horario).ingresos), _tintaTurno(t)),
              (_n(l.turno(t, _horario).egresos), _tintaTurno(t)),
              (l.turno(t, _horario).textoBalance, _tintaTurno(t)),
            ],
          [
            ('Total 24 h', _tintaTurno(Turno.nocturno)),
            (_n(dia.ingresos), _tintaTurno(Turno.nocturno)),
            (_n(dia.egresos), _tintaTurno(Turno.nocturno)),
            (dia.textoBalance, _tintaTurno(Turno.nocturno)),
          ],
        ],
      ),
    ];
  }

  /// Firma dibujada con sus trazos en la tinta indicada.
  pw.Widget _firma(TrazosFirma? f, PdfColor color, {double alto = 26}) {
    if (f == null) return pw.SizedBox(height: alto);
    final ancho = alto * f.proporcion;
    return pw.CustomPaint(
      size: PdfPoint(ancho, alto),
      painter: (canvas, s) {
        canvas
          ..setStrokeColor(color)
          ..setLineWidth(0.7)
          ..setLineCap(PdfLineCap.round)
          ..setLineJoin(PdfLineJoin.round);
        for (final t in f.trazos) {
          if (t.isEmpty) continue;
          canvas.moveTo(t.first.dx * s.x, s.y - t.first.dy * s.y);
          for (final o in t.skip(1)) {
            canvas.lineTo(o.dx * s.x, s.y - o.dy * s.y);
          }
          canvas.strokePath();
        }
      },
    );
  }

  /// Rubros 123-130.
  List<pw.Widget> _plan(HojaHospitalizacion h, Map<String, TrazosFirma> trazos) {
    final p = h.plan;
    pw.TableRow fila(String nombre, String Function(PlanTurno x) valor) => pw.TableRow(children: [
          _encabezado(nombre),
          for (final t in Turno.values)
            _celda(p.porTurno[t] == null ? null : valor(p.porTurno[t]!), color: _tintaTurno(t)),
        ]);
    final educacion = [
      ...p.educacion.map((e) => e.texto),
      if (p.educacionOtros.trim().isNotEmpty) p.educacionOtros.trim(),
    ];
    return [
      _titulo('Plan de cuidados (123-125)'),
      pw.Table(
        border: pw.TableBorder.all(width: 0.4),
        columnWidths: const {0: pw.FixedColumnWidth(70)},
        children: [
          pw.TableRow(children: [_encabezado(''), for (final t in Turno.values) _encabezado(t.nombre)]),
          fila('Diagnóstico de enfermería', (x) => x.diagnostico),
          fila('Intervenciones de enfermería', (x) => x.intervenciones),
          fila('Resultado o evolución', (x) => x.resultado),
        ],
      ),
      _celda('Observaciones (126): ${Formato.celda(p.observaciones)}'),
      _tabla(
        ['Educación para la salud paciente y/o familiar (127)', 'Plan de alta (128)', 'Nombre y firma del paciente y/o familiar (129)'],
        [
          [
            (educacion.isEmpty ? '-' : educacion.join(', '), null),
            (p.planAlta, null),
            (p.firmaPacienteFamiliar?.nombre, null),
          ]
        ],
      ),
      if (p.firmaPacienteFamiliar case final f?)
        pw.Align(alignment: pw.Alignment.centerRight, child: _firma(trazos[f.firmaId], PdfColors.black, alto: 22)),
      pw.SizedBox(height: 8),
      _titulo('Nombre, cédula y firma del personal de enfermería responsable (130)'),
      pw.Row(children: [
        for (final t in Turno.values)
          pw.Expanded(
            child: pw.Column(children: [
              if (p.responsables[t] case final f?) ...[
                _firma(trazos[f.firmaId], _tintaTurno(t)),
                pw.Container(height: 0.5, color: PdfColors.black, margin: const pw.EdgeInsets.symmetric(horizontal: 8)),
                _t('${f.nombre} · Céd. ${f.cedula}', color: _tintaTurno(t)),
              ] else ...[
                pw.SizedBox(height: 26),
                pw.Container(height: 0.5, color: PdfColors.black, margin: const pw.EdgeInsets.symmetric(horizontal: 8)),
                _t('-', color: _tintaTurno(t)),
              ],
              _t('Turno ${t.nombre.toLowerCase()}', tam: 6),
            ]),
          ),
      ]),
    ];
  }
}
