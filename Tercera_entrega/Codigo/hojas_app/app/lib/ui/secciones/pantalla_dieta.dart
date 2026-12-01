import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';
import '../../estado/acciones.dart';
import '../comun/campos.dart';
import '../comun/hallazgos.dart';
import '../comun/utilidades.dart';
import '../hoja/secciones.dart';
import 'esqueleto.dart';

/// Tiempo fuera (63) y dieta (64).
class PantallaDieta extends ConsumerWidget {
  const PantallaDieta({super.key, required this.hojaId});
  final String hojaId;

  Future<void> _tiempoFuera(BuildContext context, WidgetRef ref, HojaHospitalizacion hoja, {int? indice}) async {
    final t = await Navigator.of(context).push<TiempoFuera>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PantallaTiempoFuera(existente: indice == null ? null : hoja.tiemposFuera[indice]),
    ));
    if (t == null || !context.mounted) return;
    await editarHoja(context, ref, hoja, 'Tiempo fuera: ${t.procedimiento}', (h) {
      if (indice == null) {
        h.tiemposFuera.add(t);
      } else {
        h.tiemposFuera[indice] = t;
      }
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => EsqueletoSeccion(
        hojaId: hojaId,
        seccion: Seccion.dieta,
        cuerpo: (hoja) => ListView(padding: const EdgeInsets.all(12), children: [
          const TituloRubro('Tiempo fuera (antes de cada procedimiento)', rubros: '63'),
          if (hoja.tiemposFuera.isEmpty) const Vacio('Sin procedimientos registrados'),
          for (final (i, t) in hoja.tiemposFuera.indexed)
            Card(
              child: ListTile(
                leading: Icon(t.validar().isEmpty ? Icons.verified : Icons.report_problem),
                title: Text(t.procedimiento),
                subtitle: Text(t.incidentes == true ? 'Incidente: ${t.observaciones}' : 'Sin incidentes'),
                onTap: () => _tiempoFuera(context, ref, hoja, indice: i),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => _tiempoFuera(context, ref, hoja),
            icon: const Icon(Icons.add),
            label: const Text('Registrar tiempo fuera'),
          ),
          const TituloRubro('Dieta', rubros: '64'),
          _Dieta(
            key: ValueKey(hoja.dieta.toJson().toString()),
            dieta: hoja.dieta,
            alGuardar: (d) => editarHoja(context, ref, hoja, 'Dieta', (h) => h.dieta = d),
          ),
          const SizedBox(height: 32),
        ]),
      );
}

class _Dieta extends StatefulWidget {
  const _Dieta({super.key, required this.dieta, required this.alGuardar});
  final Dieta dieta;
  final ValueChanged<Dieta> alGuardar;

  @override
  State<_Dieta> createState() => _DietaState();
}

class _DietaState extends State<_Dieta> {
  late final _indicacion = TextEditingController(text: widget.dieta.indicacion);
  late bool _colaciones = widget.dieta.conColaciones;
  late final Map<TiempoComida, TextEditingController> _alimentos = {
    for (final t in TiempoComida.values) t: TextEditingController(text: widget.dieta.consumo[t]?.alimentos),
  };
  late final Map<TiempoComida, int?> _porcentaje = {
    for (final t in TiempoComida.values) t: widget.dieta.consumo[t]?.porcentaje,
  };
  late final Map<TiempoComida, bool> _ayuno = {
    for (final t in TiempoComida.values) t: widget.dieta.consumo[t]?.ayuno ?? false,
  };

  @override
  void dispose() {
    _indicacion.dispose();
    for (final c in _alimentos.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _guardar() {
    final d = Dieta(indicacion: _indicacion.text.trim(), conColaciones: _colaciones);
    for (final t in TiempoComida.values) {
      if (t.esColacion && !_colaciones) continue;
      final c = ConsumoAlimento(
        alimentos: _alimentos[t]!.text.trim(),
        porcentaje: _porcentaje[t],
        ayuno: _ayuno[t]!,
      );
      if (c.texto.isNotEmpty) d.consumo[t] = c;
    }
    widget.alGuardar(d);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CampoTexto(
          controlador: _indicacion,
          etiqueta: 'Dieta indicada por el médico',
          ayuda: 'Ej. blanda de 1500 kcal, 2000 ml de líquidos en 24 h, en quintos, previo residuo gástrico',
          lineas: 2,
        ),
        SwitchListTile(
          title: const Text('Tiene colaciones indicadas'),
          subtitle: const Text('Si no, esas casillas se cierran con guion'),
          value: _colaciones,
          onChanged: (v) => setState(() => _colaciones = v),
        ),
        for (final t in TiempoComida.values)
          if (!t.esColacion || _colaciones)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.circle, size: 12, color: colorDe(t.turno.tinta)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(t.nombre, style: Theme.of(context).textTheme.titleSmall)),
                    const Text('Ayuno'),
                    Switch(value: _ayuno[t]!, onChanged: (v) => setState(() => _ayuno[t] = v)),
                  ]),
                  if (!_ayuno[t]!) ...[
                    CampoTexto(controlador: _alimentos[t]!, etiqueta: 'Alimentos'),
                    Wrap(spacing: 4, children: [
                      for (final p in const [0, 25, 50, 75, 100])
                        ChoiceChip(
                          label: Text('$p%'),
                          selected: _porcentaje[t] == p,
                          onSelected: (_) => setState(() => _porcentaje[t] = p),
                        ),
                    ]),
                  ] else
                    const Text('Se imprimirá "AYUNO"'),
                ]),
              ),
            ),
        Align(alignment: Alignment.centerRight, child: FilledButton(onPressed: _guardar, child: const Text('Guardar dieta'))),
      ]);
}

class _PantallaTiempoFuera extends StatefulWidget {
  const _PantallaTiempoFuera({this.existente});
  final TiempoFuera? existente;

  @override
  State<_PantallaTiempoFuera> createState() => _PantallaTiempoFueraState();
}

class _PantallaTiempoFueraState extends State<_PantallaTiempoFuera> {
  late final _procedimiento = TextEditingController(text: widget.existente?.procedimiento);
  late final _obs = TextEditingController(text: widget.existente?.observaciones);
  late final Map<String, bool?> _v = {
    'Paciente correcto': widget.existente?.pacienteCorrecto,
    'Procedimiento correcto': widget.existente?.procedimientoCorrecto,
    'Material y equipo completo': widget.existente?.materialCompleto,
    'Fecha de esterilización de insumos vigente': widget.existente?.esterilizacionVigente,
    'Incidentes durante el procedimiento': widget.existente?.incidentes,
  };

  @override
  void dispose() {
    _procedimiento.dispose();
    _obs.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_procedimiento.text.trim().isEmpty) {
      avisar(context, 'Escriba el nombre del procedimiento');
      return;
    }
    final v = _v.values.toList();
    final t = TiempoFuera(
      procedimiento: _procedimiento.text.trim(),
      pacienteCorrecto: v[0],
      procedimientoCorrecto: v[1],
      materialCompleto: v[2],
      esterilizacionVigente: v[3],
      incidentes: v[4],
      observaciones: _obs.text.trim(),
    );
    if (!await revisarAntesDeGuardar(context, t.validar())) return;
    if (mounted) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Tiempo fuera'),
          actions: [TextButton(onPressed: _guardar, child: const Text('GUARDAR'))],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          CampoTexto(controlador: _procedimiento, etiqueta: 'Nombre del procedimiento'),
          espacio,
          for (final k in _v.keys)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(k)),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Sí')),
                    ButtonSegment(value: false, label: Text('No')),
                  ],
                  selected: {if (_v[k] != null) _v[k]!},
                  emptySelectionAllowed: true,
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _v[k] = s.firstOrNull),
                ),
              ]),
            ),
          espacio,
          CampoTexto(controlador: _obs, etiqueta: 'Observaciones (incidente ocurrido)', lineas: 2),
        ]),
      );
}
