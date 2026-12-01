import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';
import '../../estado/acciones.dart';
import '../../estado/proveedores.dart';
import '../comun/campos.dart';
import '../comun/hallazgos.dart';
import '../comun/selector_turno.dart';
import '../comun/utilidades.dart';
import '../hoja/secciones.dart';
import 'esqueleto.dart';
import 'grafica_signos.dart';

/// Signos vitales (rubros 19-28).
class PantallaSignos extends ConsumerStatefulWidget {
  const PantallaSignos({super.key, required this.hojaId});
  final String hojaId;

  @override
  ConsumerState<PantallaSignos> createState() => _PantallaSignosState();
}

class _PantallaSignosState extends ConsumerState<PantallaSignos> {
  Turno _turno = turnoActual();

  Future<void> _capturar(HojaHospitalizacion hoja, {int? columna}) async {
    final ahora = DateTime.now();
    final columnasTurno = horario.columnasDe(_turno);
    final sugerida = horario.columnaDe(ahora);
    final col = columna ?? (columnasTurno.contains(sugerida) ? sugerida : columnasTurno.first);
    final resultado = await Navigator.of(context).push<_Toma>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PantallaToma(
        hoja: hoja,
        columnas: columnasTurno,
        columna: col,
        existente: hoja.signos.tomas(horario).where((t) => t.columna == col).firstOrNull,
      ),
    ));
    if (resultado == null || !mounted) return;
    await editarHoja(context, ref, hoja, 'Signos vitales columna ${resultado.columna}', (h) {
      final t = h.signos.columna(resultado.columna);
      for (final c in CampoSV.values) {
        t[c] = resultado.valores[c];
      }
    });
  }

  @override
  Widget build(BuildContext context) => EsqueletoSeccion(
        hojaId: widget.hojaId,
        seccion: Seccion.signos,
        botonFlotante: FloatingActionButton.extended(
          onPressed: () {
            final hoja = verHojaUnaVez(ref, widget.hojaId);
            if (hoja != null) _capturar(hoja);
          },
          icon: const Icon(Icons.add),
          label: const Text('Nueva toma'),
        ),
        cuerpo: (hoja) {
          final tomas = hoja.signos
              .tomas(horario)
              .where((t) => horario.turnoDeColumna(t.columna) == _turno)
              .toList();
          return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 96), children: [
            Center(child: SelectorTurno(turno: _turno, alCambiar: (t) => setState(() => _turno = t))),
            const TituloRubro('Gráfica: TA ▼▲ azul, temperatura ● rojo', rubros: '19-20'),
            GraficaSignos(signos: hoja.signos, horario: horario),
            TituloRubro('Registros del turno ${_turno.nombre.toLowerCase()}', rubros: '21-27'),
            if (tomas.isEmpty)
              const Vacio('Sin tomas en este turno. Use "Nueva toma".')
            else
              _TablaTomas(tomas: tomas, color: colorDe(_turno.tinta), alTocar: (c) => _capturar(hoja, columna: c)),
            const TituloRubro('Estado de conciencia', rubros: '28'),
            Wrap(spacing: 8, children: [
              for (final e in EstadoConciencia.values)
                ChoiceChip(
                  label: Text(_nombreConciencia(e)),
                  selected: hoja.signos.conciencia[_turno] == e,
                  onSelected: (_) => editarHoja(context, ref, hoja, 'Estado de conciencia ${_turno.abreviatura}',
                      (h) => h.signos.conciencia[_turno] = e),
                ),
            ]),
          ]);
        },
      );
}

String _nombreConciencia(EstadoConciencia e) => switch (e) {
      EstadoConciencia.consciente => 'Consciente',
      EstadoConciencia.somnoliento => 'Somnoliento',
      EstadoConciencia.estuporoso => 'Estuporoso',
      EstadoConciencia.coma => 'Coma',
    };

class _TablaTomas extends StatelessWidget {
  const _TablaTomas({required this.tomas, required this.color, required this.alTocar});
  final List<TomaSignosVitales> tomas;
  final Color color;
  final ValueChanged<int> alTocar;

  @override
  Widget build(BuildContext context) {
    final filas = <(String, String Function(TomaSignosVitales))>[
      ('TA mmHg', (t) => t.presionArterial ?? '-'),
      ('PAM', (t) => num2(t.presionArterialMedia)),
      ('Temp °C', (t) => num2(t[CampoSV.temperatura])),
      ('FC lpm', (t) => num2(t[CampoSV.frecuenciaCardiaca])),
      ('FR rpm', (t) => num2(t[CampoSV.frecuenciaRespiratoria])),
      ('PVC cmH2O', (t) => num2(t[CampoSV.presionVenosaCentral])),
      ('SpO2 %', (t) => num2(t[CampoSV.saturacion])),
      ('Llenado cap. s', (t) => num2(t[CampoSV.llenadoCapilar])),
      ('Glucemia mg/dl', (t) => num2(t[CampoSV.glucemia])),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 18,
        headingRowHeight: 40,
        columns: [
          const DataColumn(label: Text('Hora')),
          for (final t in tomas)
            DataColumn(
              label: InkWell(
                onTap: () => alTocar(t.columna),
                child: Row(children: [Text('${t.columna}'), const Icon(Icons.edit, size: 14)]),
              ),
            ),
        ],
        rows: [
          for (final (nombre, valor) in filas)
            DataRow(cells: [
              DataCell(Text(nombre)),
              for (final t in tomas) DataCell(Text(valor(t), style: TextStyle(color: color))),
            ]),
        ],
      ),
    );
  }
}

/// Resultado de la pantalla de captura.
class _Toma {
  const _Toma(this.columna, this.valores);
  final int columna;
  final Map<CampoSV, num?> valores;
}

/// Captura rápida de una toma. Valida en el momento (RF-05) y avisa antes de
/// guardar valores imposibles o fuera de lo normal.
class _PantallaToma extends StatefulWidget {
  const _PantallaToma({required this.hoja, required this.columnas, required this.columna, this.existente});
  final HojaHospitalizacion hoja;
  final List<int> columnas;
  final int columna;
  final TomaSignosVitales? existente;

  @override
  State<_PantallaToma> createState() => _PantallaTomaState();
}

class _PantallaTomaState extends State<_PantallaToma> {
  late int _columna = widget.columna;
  late final Map<CampoSV, TextEditingController> _c = {
    for (final c in CampoSV.values)
      c: TextEditingController(text: widget.existente?[c] == null ? '' : num2(widget.existente![c])),
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final valores = <CampoSV, num?>{
      for (final e in _c.entries)
        e.key: e.key == CampoSV.temperatura ? leerDecimal(e.value.text) : leerEntero(e.value.text),
    };
    final prueba = TomaSignosVitales(_columna);
    for (final e in valores.entries) {
      prueba[e.key] = e.value;
    }
    if (prueba.estaVacia) {
      avisar(context, 'Capture al menos un signo vital');
      return;
    }
    final hallazgos = prueba.validar(widget.hoja.rangos, horario.turnoDeColumna(_columna));
    if (!await revisarAntesDeGuardar(context, hallazgos)) return;
    if (mounted) Navigator.pop(context, _Toma(_columna, valores));
  }

  Widget _campo(CampoSV c, {bool decimal = false}) => CampoNumero(
        controlador: _c[c]!,
        etiqueta: '${c.rubro} · ${c.nombre}',
        sufijo: c.unidad,
        decimal: decimal,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Toma de signos vitales'),
          actions: [TextButton(onPressed: _guardar, child: const Text('GUARDAR'))],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            const Text('Columna (hora): '),
            DropdownButton<int>(
              value: _columna,
              items: [for (final c in widget.columnas) DropdownMenuItem(value: c, child: Text('$c'))],
              onChanged: (c) => setState(() => _columna = c ?? _columna),
            ),
            const SizedBox(width: 8),
            EtiquetaTurno(horario.turnoDeColumna(_columna)),
          ]),
          espacio,
          Row(children: [
            Expanded(child: _campo(CampoSV.sistolica)),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('/', style: TextStyle(fontSize: 24))),
            Expanded(child: _campo(CampoSV.diastolica)),
          ]),
          espacio,
          _campo(CampoSV.temperatura, decimal: true),
          espacio,
          Row(children: [
            Expanded(child: _campo(CampoSV.frecuenciaCardiaca)),
            const SizedBox(width: 12),
            Expanded(child: _campo(CampoSV.frecuenciaRespiratoria)),
          ]),
          espacio,
          Row(children: [
            Expanded(child: _campo(CampoSV.saturacion)),
            const SizedBox(width: 12),
            Expanded(child: _campo(CampoSV.llenadoCapilar)),
          ]),
          espacio,
          Row(children: [
            Expanded(child: _campo(CampoSV.presionVenosaCentral)),
            const SizedBox(width: 12),
            Expanded(child: _campo(CampoSV.glucemia)),
          ]),
          espacio,
          const Text('Deje vacío lo que no se midió: en la hoja impresa se cierra con guion.',
              style: TextStyle(fontSize: 12)),
        ]),
      );
}
