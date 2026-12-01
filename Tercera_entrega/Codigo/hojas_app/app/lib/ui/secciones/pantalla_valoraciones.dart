import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../estado/acciones.dart';
import '../../estado/proveedores.dart';
import '../comun/campos.dart';
import '../comun/capturar_escala.dart';
import '../comun/selector_turno.dart';
import '../comun/utilidades.dart';
import '../hoja/secciones.dart';
import 'esqueleto.dart';

/// Glasgow (29), dolor EVA (30-32) y riesgo de caídas Downton (33).
class PantallaValoraciones extends ConsumerStatefulWidget {
  const PantallaValoraciones({super.key, required this.hojaId});
  final String hojaId;

  @override
  ConsumerState<PantallaValoraciones> createState() => _PantallaValoracionesState();
}

class _PantallaValoracionesState extends ConsumerState<PantallaValoraciones> {
  Turno _turno = turnoActual();

  Future<void> _escala(HojaHospitalizacion hoja, DefinicionEscala def, {RegistroEscala? existente}) async {
    final r = await capturarEscala(context, def, _turno, existente: existente);
    if (r == null || !mounted) return;
    await editarHoja(context, ref, hoja, '${def.nombre} ${_turno.abreviatura}', (h) {
      final lista = def.id == 'glasgow' ? h.valoraciones.glasgow : h.valoraciones.downton;
      if (existente != null) lista.remove(existente);
      if (def.id == 'glasgow') {
        h.valoraciones.agregarGlasgow(r);
      } else {
        h.valoraciones.agregarDownton(r);
      }
    });
  }

  @override
  Widget build(BuildContext context) => EsqueletoSeccion(
        hojaId: widget.hojaId,
        seccion: Seccion.valoraciones,
        cuerpo: (hoja) {
          final v = hoja.valoraciones;
          final glasgow = v.glasgow.where((g) => g.turno == _turno);
          final downton = v.downton.where((g) => g.turno == _turno);
          return ListView(padding: const EdgeInsets.all(12), children: [
            Center(child: SelectorTurno(turno: _turno, alCambiar: (t) => setState(() => _turno = t))),
            const TituloRubro('Escala de Glasgow (al inicio del turno y las necesarias)', rubros: '29'),
            for (final g in glasgow) ResumenEscala(g, alTocar: () => _escala(hoja, CatalogoEscalas.glasgow, existente: g)),
            OutlinedButton.icon(
              onPressed: () => _escala(hoja, CatalogoEscalas.glasgow),
              icon: const Icon(Icons.add),
              label: const Text('Valorar Glasgow'),
            ),
            const TituloRubro('Escala del dolor EVA', rubros: '30-32'),
            _Dolor(
              key: ValueKey('dolor-$_turno'),
              valor: v.dolor[_turno],
              alGuardar: (d) => editarHoja(context, ref, hoja, 'EVA ${_turno.abreviatura}', (h) => h.valoraciones.dolor[_turno] = d),
            ),
            const TituloRubro('Riesgo de caídas (J.H. Downton)', rubros: '33'),
            for (final d in downton)
              ResumenEscala(d,
                  texto: '${Valoraciones.textoDownton(d)} · ${d.interpretacion?.texto ?? ''}',
                  alTocar: () => _escala(hoja, CatalogoEscalas.downton, existente: d)),
            OutlinedButton.icon(
              onPressed: () => _escala(hoja, CatalogoEscalas.downton),
              icon: const Icon(Icons.add),
              label: const Text('Valorar riesgo de caídas'),
            ),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Bajo: 0 · Medio (M, tarjeta amarilla): 1-2 · Alto: más de 2',
                  style: TextStyle(fontSize: 12)),
            ),
            const SizedBox(height: 32),
          ]);
        },
      );
}

/// Valoración inicial (30), localización (31) y valoración final (32).
class _Dolor extends StatefulWidget {
  const _Dolor({super.key, required this.valor, required this.alGuardar});
  final ValoracionDolor? valor;
  final ValueChanged<ValoracionDolor> alGuardar;

  @override
  State<_Dolor> createState() => _DolorState();
}

class _DolorState extends State<_Dolor> {
  late int? _inicial = widget.valor?.inicial;
  late int? _final = widget.valor?.valoracionFinal;
  late final _localizacion = TextEditingController(text: widget.valor?.localizacion);

  @override
  void dispose() {
    _localizacion.dispose();
    super.dispose();
  }

  Widget _escala(String titulo, int? valor, ValueChanged<int> alElegir) {
    final tramo = valor == null ? null : CatalogoEscalas.eva.interpretar(valor);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$titulo: ${valor ?? '-'}${tramo == null ? '' : ' · ${tramo.texto}'}'),
      Wrap(spacing: 4, runSpacing: 4, children: [
        for (var i = 0; i <= 10; i++)
          ChoiceChip(label: Text('$i'), selected: valor == i, onSelected: (_) => alElegir(i), showCheckmark: false),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _escala('30 · Valoración inicial', _inicial, (i) => setState(() => _inicial = i)),
            espacio,
            CampoTexto(controlador: _localizacion, etiqueta: '31 · Localización', ayuda: 'Ej. miembro superior izquierdo'),
            espacio,
            _escala('32 · Valoración final', _final, (i) => setState(() => _final = i)),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => widget.alGuardar(ValoracionDolor(
                  inicial: _inicial,
                  localizacion: _localizacion.text.trim(),
                  valoracionFinal: _final,
                )),
                child: const Text('Guardar dolor'),
              ),
            ),
          ]),
        ),
      );
}
