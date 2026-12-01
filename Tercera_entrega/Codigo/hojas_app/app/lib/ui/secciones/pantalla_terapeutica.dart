import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';
import '../../estado/acciones.dart';
import '../../estado/proveedores.dart';
import '../comun/campos.dart';
import '../comun/firma.dart';
import '../comun/hallazgos.dart';
import '../comun/utilidades.dart';
import '../hoja/secciones.dart';
import 'esqueleto.dart';
import 'pantalla_dispositivos.dart' show Sugerencias;

/// Medicamentos (65-70), NPT (71-80), transfusiones (81-93) y soluciones
/// parenterales (94-104), en pestañas.
class PantallaTerapeutica extends ConsumerWidget {
  const PantallaTerapeutica({super.key, required this.hojaId});
  final String hojaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DefaultTabController(
        length: 4,
        child: EsqueletoSeccion(
          hojaId: hojaId,
          seccion: Seccion.terapeutica,
          inferior: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            Tab(text: 'Medicamentos'),
            Tab(text: 'Soluciones'),
            Tab(text: 'NPT'),
            Tab(text: 'Transfusiones'),
          ]),
          cuerpo: (hoja) => TabBarView(children: [
            _Medicamentos(hoja: hoja),
            _Soluciones(hoja: hoja),
            _Nutricion(hoja: hoja),
            _Transfusiones(hoja: hoja),
          ]),
        ),
      );
}

/// Firmas de doble verificación por turno (rubros 70, 80, 104).
class _FilaVerificacion extends ConsumerWidget {
  const _FilaVerificacion({required this.firmas, required this.turnos, required this.alFirmar});
  final Map<Turno, Firma> firmas;
  final Iterable<Turno> turnos;
  final ValueChanged<Turno> alFirmar;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(spacing: 6, runSpacing: 6, children: [
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Doble verificación: ')),
        for (final t in turnos)
          if (firmas[t] case final f?)
            Chip(
              avatar: Icon(Icons.verified, color: colorDe(t.tinta), size: 18),
              label: Text('${t.abreviatura} ${f.nombre}'),
            )
          else
            ActionChip(
              avatar: Icon(Icons.draw, color: colorDe(t.tinta), size: 18),
              label: Text('Firmar ${t.abreviatura}'),
              onPressed: () => alFirmar(t),
            ),
      ]);
}

Future<void> _firmarVerificacion(
  BuildContext context,
  WidgetRef ref,
  HojaHospitalizacion hoja,
  String que,
  Turno t,
  Map<Turno, Firma> Function(HojaHospitalizacion h) destino,
) async {
  final f = await pedirFirma(context, ref, titulo: 'Doble verificación: $que');
  if (f == null || !context.mounted) return;
  await editarHoja(context, ref, hoja, 'Doble verificación $que ${t.abreviatura}', (h) => destino(h)[t] = f);
}

// ───────────────────────────── Medicamentos ─────────────────────────────

class _Medicamentos extends ConsumerWidget {
  const _Medicamentos({required this.hoja});
  final HojaHospitalizacion hoja;

  Future<void> _editar(BuildContext context, WidgetRef ref, {int? indice}) async {
    final existente = indice == null ? null : hoja.terapeutica.medicamentos[indice];
    final m = await Navigator.of(context).push<Medicamento>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PantallaMedicamento(existente: existente),
    ));
    if (m == null || !context.mounted) return;
    await editarHoja(context, ref, hoja, 'Medicamento ${m.nombreGenerico}', (h) {
      final lista = h.terapeutica.medicamentos;
      if (indice == null) {
        lista.add(m);
      } else {
        // Conserva lo ya ministrado y firmado en las horas que siguen igual.
        m.ministradas.addAll(existente!.ministradas.where(m.horario.contains));
        m.dobleVerificacion.addAll(existente.dobleVerificacion);
        lista[indice] = m;
      }
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meds = hoja.terapeutica.medicamentos;
    return ListView(padding: const EdgeInsets.all(12), children: [
      const TituloRubro('Toque una hora para marcarla como ministrada', rubros: '65-70'),
      if (meds.isEmpty) const Vacio('Sin medicamentos'),
      for (final (i, m) in meds.indexed)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(m.nombreGenerico,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                ),
                IconButton(onPressed: () => _editar(context, ref, indice: i), icon: const Icon(Icons.edit)),
              ]),
              Text('${m.dosis} · ${m.via} · ${m.frecuencia}'),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final hora in m.horario)
                  _ChipHora(
                    hora: hora,
                    ministrada: m.ministradas.contains(hora),
                    alTocar: () async {
                      if (m.ministradas.contains(hora)) return;
                      final ok = await confirmar(
                          context, 'Ministrar', '¿Se ministró ${m.nombreGenerico} ${m.dosis} de las $hora h?',
                          si: 'Ministrado');
                      if (ok && context.mounted) {
                        await editarHoja(context, ref, hoja, 'Ministración ${m.nombreGenerico} $hora h',
                            (h) => h.terapeutica.medicamentos[i].ministrar(hora));
                      }
                    },
                  ),
              ]),
              _FilaVerificacion(
                firmas: m.dobleVerificacion,
                turnos: Turno.values.where((t) => m.horario.any((x) => horario.turnoDeColumna(x) == t)),
                alFirmar: (t) => _firmarVerificacion(
                    context, ref, hoja, m.nombreGenerico, t, (h) => h.terapeutica.medicamentos[i].dobleVerificacion),
              ),
            ]),
          ),
        ),
      OutlinedButton.icon(
        onPressed: () => _editar(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Agregar medicamento'),
      ),
      const SizedBox(height: 32),
    ]);
  }
}

/// Hora programada: con círculo del color del turno cuando ya se ministró
/// (rubro 69).
class _ChipHora extends StatelessWidget {
  const _ChipHora({required this.hora, required this.ministrada, required this.alTocar});
  final int hora;
  final bool ministrada;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final color = colorDe(horario.turnoDeColumna(hora).tinta);
    return InkWell(
      onTap: alTocar,
      customBorder: const CircleBorder(),
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: ministrada ? color : Colors.transparent, width: 3),
          color: ministrada ? color.withValues(alpha: 0.12) : null,
        ),
        child: Text('$hora', style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
      ),
    );
  }
}

class _PantallaMedicamento extends StatefulWidget {
  const _PantallaMedicamento({this.existente});
  final Medicamento? existente;

  @override
  State<_PantallaMedicamento> createState() => _PantallaMedicamentoState();
}

class _PantallaMedicamentoState extends State<_PantallaMedicamento> {
  late final _nombre = TextEditingController(text: widget.existente?.nombreGenerico);
  late final _dosis = TextEditingController(text: widget.existente?.dosis);
  late final _via = TextEditingController(text: widget.existente?.via);
  late final _frecuencia = TextEditingController(text: widget.existente?.frecuencia);
  late final Set<int> _horas = {...?widget.existente?.horario};
  int _cada = 8;
  int _primera = 8;

  @override
  void dispose() {
    for (final c in [_nombre, _dosis, _via, _frecuencia]) {
      c.dispose();
    }
    super.dispose();
  }

  void _calcular() => setState(() {
        _horas
          ..clear()
          ..addAll(Medicamento.horarioCada(primera: _primera, cadaHoras: _cada));
        _frecuencia.text = 'c/$_cada hrs';
      });

  Future<void> _guardar() async {
    // Ordena las horas como en la jornada (8 … 24, 1 … 7).
    final horas = [for (final c in horario.columnas) if (_horas.contains(c)) c];
    final m = Medicamento(
      nombreGenerico: _nombre.text.trim(),
      dosis: _dosis.text.trim(),
      via: _via.text.trim(),
      frecuencia: _frecuencia.text.trim(),
      horario: horas,
    );
    final h = m.validar(const {}, horario).where((x) => x.rubro != 70).toList();
    if (!await revisarAntesDeGuardar(context, h)) return;
    if (mounted) Navigator.pop(context, m);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Medicamento'),
          actions: [TextButton(onPressed: _guardar, child: const Text('GUARDAR'))],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          CampoTexto(controlador: _nombre, etiqueta: '65 · Nombre genérico'),
          espacio,
          CampoTexto(controlador: _dosis, etiqueta: '66 · Dosis', ayuda: 'Ej. 1 g, 500 mg, 10 UI'),
          espacio,
          CampoTexto(controlador: _via, etiqueta: '67 · Vía'),
          Wrap(spacing: 6, children: [
            for (final e in viasEstandar.entries)
              Tooltip(
                message: e.value,
                child: ActionChip(label: Text(e.key), onPressed: () => setState(() => _via.text = e.key)),
              ),
          ]),
          const Text('Si la vía no está en la lista, escríbala completa (ótico, vaginal, tópica...).',
              style: TextStyle(fontSize: 12)),
          const TituloRubro('Frecuencia y horario', rubros: '68-69'),
          Row(children: [
            const Text('Cada '),
            DropdownButton<int>(
              value: _cada,
              items: [for (final c in const [1, 2, 4, 6, 8, 12, 24]) DropdownMenuItem(value: c, child: Text('$c h'))],
              onChanged: (v) => setState(() => _cada = v ?? _cada),
            ),
            const Text('  desde las '),
            DropdownButton<int>(
              value: _primera,
              items: [for (final c in horario.columnas) DropdownMenuItem(value: c, child: Text('$c'))],
              onChanged: (v) => setState(() => _primera = v ?? _primera),
            ),
            IconButton(onPressed: _calcular, icon: const Icon(Icons.auto_fix_high), tooltip: 'Calcular horario'),
          ]),
          CampoTexto(controlador: _frecuencia, etiqueta: '68 · Frecuencia', ayuda: 'Ej. c/8 hrs, c/15 min'),
          espacio,
          const Text('69 · Horas (toque para agregar o quitar):'),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final c in horario.columnas)
              FilterChip(
                label: Text('$c'),
                showCheckmark: false,
                selected: _horas.contains(c),
                onSelected: (si) => setState(() {
                  if (si) {
                    _horas.add(c);
                  } else {
                    _horas.remove(c);
                  }
                }),
              ),
          ]),
          espacio,
          Text('Se imprimirá: ${Formato.horario([for (final c in horario.columnas) if (_horas.contains(c)) c])}'),
        ]),
      );
}

// ───────────────────────────── Soluciones ─────────────────────────────

class _Soluciones extends ConsumerWidget {
  const _Soluciones({required this.hoja});
  final HojaHospitalizacion hoja;

  Future<void> _agregar(BuildContext context, WidgetRef ref) async {
    final s = await Navigator.of(context).push<SolucionParenteral>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const _PantallaSolucion(),
    ));
    if (s == null || !context.mounted) return;
    await editarHoja(context, ref, hoja, 'Solución ${s.tipo}', (h) => h.terapeutica.soluciones.add(s));
  }

  Future<void> _fxp(BuildContext context, WidgetRef ref, int i, Turno t) async {
    final s = hoja.terapeutica.soluciones[i];
    final calculado = s.fxpCalculado(t, hoja.jornada, horario);
    final v = await pedirNumero(context, 'FXP ${t.abreviatura} (faltante por pasar)',
        sufijo: 'ml', inicial: s.faltantePorPasar[t] ?? calculado.roundToDouble(),
        ayuda: 'Calculado por velocidad: ${num2(calculado)} ml');
    if (v == null || !context.mounted) return;
    await editarHoja(context, ref, hoja, 'FXP ${s.tipo} ${t.abreviatura}',
        (h) => h.terapeutica.soluciones[i].faltantePorPasar[t] = v);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = hoja.terapeutica.soluciones;
    return ListView(padding: const EdgeInsets.all(12), children: [
      const TituloRubro('Soluciones parenterales (incluye alto riesgo)', rubros: '94-104'),
      if (lista.isEmpty) const Vacio('Sin soluciones'),
      for (final (i, s) in lista.indexed)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.tipo, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Text('${num2(s.cantidadMl)} ml en ${num2(s.tiempoInfusionH)} h = ${num2(s.mlHora)} ml/h'),
              if (s.medicamentoDosis.isNotEmpty) Text('Medicamento: ${s.medicamentoDosis}'),
              Text('Inicio ${Formato.hora(s.inicio)} · término ${Formato.hora(s.termino)}'),
              const SizedBox(height: 6),
              Wrap(spacing: 6, children: [
                for (final t in Turno.values)
                  ActionChip(
                    avatar: Icon(Icons.water_drop, size: 16, color: colorDe(t.tinta)),
                    label: Text('FXP ${t.abreviatura}: ${s.faltantePorPasar[t] == null ? '-' : '${num2(s.faltantePorPasar[t])} ml'}'),
                    onPressed: () => _fxp(context, ref, i, t),
                  ),
              ]),
              _FilaVerificacion(
                firmas: s.dobleVerificacion,
                turnos: Turno.values,
                alFirmar: (t) => _firmarVerificacion(
                    context, ref, hoja, s.tipo, t, (h) => h.terapeutica.soluciones[i].dobleVerificacion),
              ),
            ]),
          ),
        ),
      OutlinedButton.icon(onPressed: () => _agregar(context, ref), icon: const Icon(Icons.add), label: const Text('Agregar solución')),
      const SizedBox(height: 32),
    ]);
  }
}

class _PantallaSolucion extends StatefulWidget {
  const _PantallaSolucion();

  @override
  State<_PantallaSolucion> createState() => _PantallaSolucionState();
}

class _PantallaSolucionState extends State<_PantallaSolucion> {
  final _tipo = TextEditingController();
  final _ml = TextEditingController();
  final _horas = TextEditingController();
  final _med = TextEditingController();
  DateTime _inicio = DateTime.now();

  @override
  void dispose() {
    for (final c in [_tipo, _ml, _horas, _med]) {
      c.dispose();
    }
    super.dispose();
  }

  void _guardar() {
    final ml = leerDecimal(_ml.text), h = leerDecimal(_horas.text);
    if (_tipo.text.trim().isEmpty || ml == null || h == null || h <= 0) {
      avisar(context, 'Tipo, cantidad y tiempo de infusión son obligatorios');
      return;
    }
    Navigator.pop(
        context,
        SolucionParenteral(
            tipo: _tipo.text.trim(),
            cantidadMl: ml,
            tiempoInfusionH: h,
            inicio: _inicio,
            medicamentoDosis: _med.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final ml = leerDecimal(_ml.text), h = leerDecimal(_horas.text);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Solución parenteral'),
        actions: [TextButton(onPressed: _guardar, child: const Text('GUARDAR'))],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        CampoTexto(controlador: _tipo, etiqueta: '94 · Tipo de solución'),
        Sugerencias(
            opciones: const ['Solución salina 0.9%', 'Hartmann', 'Glucosada 5%', 'Mixta'], controlador: _tipo),
        espacio,
        CampoNumero(controlador: _ml, etiqueta: '95 · Cantidad', sufijo: 'ml', decimal: true, alCambiar: (_) => setState(() {})),
        espacio,
        CampoTexto(controlador: _med, etiqueta: '96 · Medicamento y dosis (si lleva)'),
        espacio,
        CampoNumero(
            controlador: _horas, etiqueta: '97 · Tiempo de infusión', sufijo: 'h', decimal: true,
            alCambiar: (_) => setState(() {})),
        espacio,
        Text('98 · Velocidad: ${ml != null && h != null && h > 0 ? '${num2(ml / h)} ml/h' : '-'}'),
        espacio,
        OutlinedButton.icon(
          icon: const Icon(Icons.schedule),
          label: Text('99 · Inicio: ${Formato.fecha(_inicio)} ${Formato.hora(_inicio)}'),
          onPressed: () async {
            final d = await elegirFechaHora(context, inicial: _inicio);
            if (d != null) setState(() => _inicio = d);
          },
        ),
      ]),
    );
  }
}

/// Diálogo para capturar un número. `null` = canceló; campo vacío = 0.
Future<double?> pedirNumero(BuildContext context, String titulo,
    {String? sufijo, double? inicial, String? ayuda}) async {
  final c = TextEditingController(text: inicial == null ? '' : num2(inicial));
  final r = await showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: CampoNumero(controlador: c, etiqueta: titulo, sufijo: sufijo, decimal: true, ayuda: ayuda),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, leerDecimal(c.text) ?? 0), child: const Text('Guardar')),
      ],
    ),
  );
  return r;
}

/// Cierre de turno: recibida, ministrada y entregada (rubros 77-79, 90-92).
Future<CierreTurno?> _pedirCierre(BuildContext context, Turno t, double recibidaSugerida) async {
  final rec = TextEditingController(text: num2(recibidaSugerida));
  final min = TextEditingController();
  final r = await showDialog<CierreTurno>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      final a = leerDecimal(rec.text), b = leerDecimal(min.text);
      return AlertDialog(
        title: Text('Cierre del turno ${t.abreviatura}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          CampoNumero(controlador: rec, etiqueta: 'Cantidad recibida', sufijo: 'ml', decimal: true, alCambiar: (_) => setState(() {})),
          espacio,
          CampoNumero(controlador: min, etiqueta: 'Cantidad ministrada', sufijo: 'ml', decimal: true, alCambiar: (_) => setState(() {})),
          espacio,
          Text('Cantidad entregada: ${a != null && b != null ? '${num2(a - b)} ml' : '-'}'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: a == null || b == null
                ? null
                : () => Navigator.pop(ctx, CierreTurno(recibida: a, ministrada: b, entregada: a - b)),
            child: const Text('Guardar'),
          ),
        ],
      );
    }),
  );
  return r;
}

/// Lo que recibe un turno: lo entregado por el anterior o la cantidad total.
double _recibidaSugerida(Map<Turno, CierreTurno> cierres, Turno t, double total) {
  if (t.index == 0) return total;
  return cierres[Turno.values[t.index - 1]]?.entregada ?? total;
}

Widget _filaCierres(BuildContext context, Map<Turno, CierreTurno> cierres, ValueChanged<Turno> alCerrar) =>
    Wrap(spacing: 6, runSpacing: 6, children: [
      for (final t in Turno.values)
        ActionChip(
          avatar: Icon(Icons.swap_horiz, size: 16, color: colorDe(t.tinta)),
          label: Text(cierres[t] == null
              ? 'Cerrar ${t.abreviatura}'
              : '${t.abreviatura}: rec ${num2(cierres[t]!.recibida)} · min ${num2(cierres[t]!.ministrada)} · ent ${num2(cierres[t]!.entregada)}'),
          onPressed: () => alCerrar(t),
        ),
    ]);

// ───────────────────────────── NPT ─────────────────────────────

class _Nutricion extends ConsumerWidget {
  const _Nutricion({required this.hoja});
  final HojaHospitalizacion hoja;

  Future<void> _agregar(BuildContext context, WidgetRef ref) async {
    final comp = TextEditingController(), ml = TextEditingController(), horas = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('NPT / NPP / aminoácidos'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CampoTexto(controlador: comp, etiqueta: '71 · Componentes', lineas: 2),
            espacio,
            CampoNumero(controlador: ml, etiqueta: '72 · Cantidad', sufijo: 'ml', decimal: true),
            espacio,
            CampoNumero(controlador: horas, etiqueta: '73 · Tiempo de infusión', sufijo: 'h', decimal: true),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    final c = leerDecimal(ml.text), h = leerDecimal(horas.text), texto = comp.text.trim();
    if (ok != true || !context.mounted) return;
    if (c == null || h == null || h <= 0 || texto.isEmpty) {
      avisar(context, 'Componentes, cantidad y tiempo son obligatorios');
      return;
    }
    await editarHoja(context, ref, hoja, 'NPT', (x) => x.terapeutica.nutricion.add(NutricionParenteral(
          componentes: texto, cantidadMl: c, tiempoInfusionH: h, inicio: DateTime.now())));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = hoja.terapeutica.nutricion;
    return ListView(padding: const EdgeInsets.all(12), children: [
      const TituloRubro('Nutrición parenteral', rubros: '71-80'),
      if (lista.isEmpty) const Vacio('Sin nutrición parenteral'),
      for (final (i, n) in lista.indexed)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n.componentes, style: Theme.of(context).textTheme.titleMedium),
              Text('${num2(n.cantidadMl)} ml en ${num2(n.tiempoInfusionH)} h = ${num2(n.mlHora)} ml/h · '
                  'inicio ${Formato.hora(n.inicio)} · término ${Formato.hora(n.termino)}'),
              const SizedBox(height: 6),
              _filaCierres(context, n.cierres, (t) async {
                final c = await _pedirCierre(context, t, _recibidaSugerida(n.cierres, t, n.cantidadMl));
                if (c != null && context.mounted) {
                  await editarHoja(context, ref, hoja, 'Cierre NPT ${t.abreviatura}',
                      (h) => h.terapeutica.nutricion[i].cierres[t] = c);
                }
              }),
              _FilaVerificacion(
                firmas: n.dobleVerificacion,
                turnos: Turno.values,
                alFirmar: (t) =>
                    _firmarVerificacion(context, ref, hoja, 'NPT', t, (h) => h.terapeutica.nutricion[i].dobleVerificacion),
              ),
            ]),
          ),
        ),
      OutlinedButton.icon(onPressed: () => _agregar(context, ref), icon: const Icon(Icons.add), label: const Text('Agregar NPT')),
      const SizedBox(height: 32),
    ]);
  }
}

// ───────────────────────────── Transfusiones ─────────────────────────────

class _Transfusiones extends ConsumerWidget {
  const _Transfusiones({required this.hoja});
  final HojaHospitalizacion hoja;

  Future<void> _agregar(BuildContext context, WidgetRef ref) async {
    final t = await Navigator.of(context).push<Transfusion>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PantallaTransfusion(ficha: hoja.ficha),
    ));
    if (t == null || !context.mounted) return;
    await editarHoja(context, ref, hoja, 'Transfusión unidad ${t.numeroUnidad}', (h) => h.terapeutica.transfusiones.add(t));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = hoja.terapeutica.transfusiones;
    final f = hoja.ficha;
    return ListView(padding: const EdgeInsets.all(12), children: [
      TituloRubro('Paciente: grupo ${f.grupo?.texto ?? '-'} Rh ${f.rh?.texto ?? '-'}', rubros: '81-93'),
      if (lista.isEmpty) const Vacio('Sin transfusiones'),
      for (final (i, t) in lista.indexed)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t.tipo.nombre} · unidad ${t.numeroUnidad}', style: Theme.of(context).textTheme.titleMedium),
              Text('Grupo ${t.grupoComponente.texto} ${t.rhComponente.texto} · ${num2(t.cantidadMl)} ml en '
                  '${num2(t.tiempoInfusionH)} h = ${num2(t.mlHora)} ml/h'),
              Text('Inicio ${Formato.hora(t.inicio)} · término ${Formato.hora(t.termino)}'),
              const SizedBox(height: 6),
              _filaCierres(context, t.cierres, (turno) async {
                final c = await _pedirCierre(context, turno, _recibidaSugerida(t.cierres, turno, t.cantidadMl));
                if (c != null && context.mounted) {
                  await editarHoja(context, ref, hoja, 'Cierre transfusión ${turno.abreviatura}',
                      (h) => h.terapeutica.transfusiones[i].cierres[turno] = c);
                }
              }),
              _Reacciones(
                key: ValueKey('reac-$i'),
                valor: t.reacciones,
                alGuardar: (x) => editarHoja(
                    context, ref, hoja, 'Reacciones transfusión', (h) => h.terapeutica.transfusiones[i].reacciones = x),
              ),
            ]),
          ),
        ),
      OutlinedButton.icon(onPressed: () => _agregar(context, ref), icon: const Icon(Icons.add), label: const Text('Registrar transfusión')),
      const SizedBox(height: 32),
    ]);
  }
}

class _Reacciones extends StatefulWidget {
  const _Reacciones({super.key, required this.valor, required this.alGuardar});
  final String valor;
  final ValueChanged<String> alGuardar;

  @override
  State<_Reacciones> createState() => _ReaccionesState();
}

class _ReaccionesState extends State<_Reacciones> {
  late final _c = TextEditingController(text: widget.valor);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: CampoTexto(controlador: _c, etiqueta: '93 · Reacciones durante la transfusión')),
        IconButton(onPressed: () => widget.alGuardar(_c.text.trim()), icon: const Icon(Icons.save)),
      ]);
}

class _PantallaTransfusion extends StatefulWidget {
  const _PantallaTransfusion({required this.ficha});
  final FichaIdentificacion ficha;

  @override
  State<_PantallaTransfusion> createState() => _PantallaTransfusionState();
}

class _PantallaTransfusionState extends State<_PantallaTransfusion> {
  TipoHemocomponente _tipo = TipoHemocomponente.concentradoEritrocitario;
  GrupoSanguineo? _grupo;
  FactorRh? _rh;
  final _unidad = TextEditingController();
  final _ml = TextEditingController();
  final _horas = TextEditingController();
  DateTime _inicio = DateTime.now();

  @override
  void dispose() {
    for (final c in [_unidad, _ml, _horas]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final ml = leerDecimal(_ml.text), h = leerDecimal(_horas.text);
    if (_grupo == null || _rh == null || ml == null || h == null || h <= 0) {
      avisar(context, 'Grupo, Rh, cantidad y tiempo son obligatorios');
      return;
    }
    final t = Transfusion(
      tipo: _tipo,
      numeroUnidad: _unidad.text.trim(),
      grupoComponente: _grupo!,
      rhComponente: _rh!,
      cantidadMl: ml,
      tiempoInfusionH: h,
      inicio: _inicio,
    );
    // Segunda barrera: compatibilidad ABO/Rh antes de guardar.
    if (!await revisarAntesDeGuardar(context, t.validar(widget.ficha))) return;
    if (mounted) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Transfusión'),
          actions: [TextButton(onPressed: _guardar, child: const Text('GUARDAR'))],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text('81 · Paciente: ${widget.ficha.grupo?.texto ?? '-'} ${widget.ficha.rh?.texto ?? '-'}',
              style: Theme.of(context).textTheme.titleMedium),
          espacio,
          const Text('82 · Tipo de hemocomponente'),
          Wrap(spacing: 6, children: [
            for (final t in TipoHemocomponente.values)
              ChoiceChip(label: Text(t.nombre), selected: _tipo == t, onSelected: (_) => setState(() => _tipo = t)),
          ]),
          espacio,
          CampoTexto(controlador: _unidad, etiqueta: '84 · Número de unidad'),
          espacio,
          const Text('85 · Grupo y Rh del hemocomponente'),
          Wrap(spacing: 6, children: [
            for (final g in GrupoSanguineo.values)
              ChoiceChip(label: Text(g.texto), selected: _grupo == g, onSelected: (_) => setState(() => _grupo = g)),
            const SizedBox(width: 12),
            for (final r in FactorRh.values)
              ChoiceChip(label: Text(r.texto), selected: _rh == r, onSelected: (_) => setState(() => _rh = r)),
          ]),
          espacio,
          CampoNumero(controlador: _ml, etiqueta: '83 · Cantidad', sufijo: 'ml', decimal: true),
          espacio,
          CampoNumero(controlador: _horas, etiqueta: '86 · Tiempo de infusión', sufijo: 'h', decimal: true),
          espacio,
          OutlinedButton.icon(
            icon: const Icon(Icons.schedule),
            label: Text('88 · Inicio: ${Formato.fecha(_inicio)} ${Formato.hora(_inicio)}'),
            onPressed: () async {
              final d = await elegirFechaHora(context, inicial: _inicio);
              if (d != null) setState(() => _inicio = d);
            },
          ),
        ]),
      );
}
