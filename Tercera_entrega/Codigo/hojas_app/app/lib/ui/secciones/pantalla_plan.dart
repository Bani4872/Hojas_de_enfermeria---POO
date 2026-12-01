import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';
import '../../estado/acciones.dart';
import '../../estado/proveedores.dart';
import '../comun/campos.dart';
import '../comun/firma.dart';
import '../comun/selector_turno.dart';
import '../comun/utilidades.dart';
import '../hoja/secciones.dart';
import 'esqueleto.dart';

/// Plan de cuidados, educación, alta y firmas (rubros 123-130).
class PantallaPlan extends ConsumerStatefulWidget {
  const PantallaPlan({super.key, required this.hojaId});
  final String hojaId;

  @override
  ConsumerState<PantallaPlan> createState() => _PantallaPlanState();
}

class _PantallaPlanState extends ConsumerState<PantallaPlan> {
  Turno _turno = turnoActual();

  /// RF-11: con perfil, un toque; sin perfil, se pide la firma.
  Future<void> _firmarTurno(HojaHospitalizacion hoja, Turno t) async {
    final perfil = ref.read(perfilProvider);
    final firma = perfil != null
        ? perfil.firmar(DateTime.now())
        : await pedirFirma(context, ref, titulo: 'Firma del turno ${t.abreviatura}');
    if (firma == null || !mounted) return;
    if (perfil != null &&
        !await confirmar(context, 'Firmar turno ${t.abreviatura}',
            'Se insertará la firma de ${perfil.nombre} (cédula ${perfil.cedula}).',
            si: 'Firmar')) {
      return;
    }
    if (!mounted) return;
    await editarHoja(context, ref, hoja, 'Firma ${t.abreviatura}', (h) => h.plan.responsables[t] = firma);
  }

  @override
  Widget build(BuildContext context) => EsqueletoSeccion(
        hojaId: widget.hojaId,
        seccion: Seccion.plan,
        cuerpo: (hoja) {
          final p = hoja.plan;
          final t = _turno;
          return ListView(padding: const EdgeInsets.all(12), children: [
            Center(child: SelectorTurno(turno: t, alCambiar: (x) => setState(() => _turno = x))),
            _PlanTurno(
              key: ValueKey('plan-$t'),
              turno: t,
              valor: p.porTurno[t],
              alGuardar: (v) => editarHoja(context, ref, hoja, 'Plan de cuidados ${t.abreviatura}', (h) => h.plan.porTurno[t] = v),
            ),
            const TituloRubro('Observaciones', rubros: '126'),
            _TextoLargo(
              key: const ValueKey('obs'),
              valor: p.observaciones,
              etiqueta: 'Situaciones importantes no contempladas en el formato',
              alGuardar: (v) => editarHoja(context, ref, hoja, 'Observaciones', (h) => h.plan.observaciones = v),
            ),
            const TituloRubro('Educación para la salud (paciente y/o familiar)', rubros: '127'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in TemaEducacion.values)
                FilterChip(
                  label: Text(e.texto),
                  selected: p.educacion.contains(e),
                  onSelected: (si) => editarHoja(context, ref, hoja, 'Educación: ${e.texto}', (h) {
                    if (si) {
                      h.plan.educacion.add(e);
                    } else {
                      h.plan.educacion.remove(e);
                    }
                  }),
                ),
            ]),
            _TextoLargo(
              key: const ValueKey('edu'),
              valor: p.educacionOtros,
              etiqueta: 'Otros temas',
              alGuardar: (v) => editarHoja(context, ref, hoja, 'Educación: otros', (h) => h.plan.educacionOtros = v),
            ),
            const TituloRubro('Plan de alta', rubros: '128'),
            _TextoLargo(
              key: const ValueKey('alta'),
              valor: p.planAlta,
              etiqueta: 'Cuidados en el domicilio según su padecimiento',
              alGuardar: (v) => editarHoja(context, ref, hoja, 'Plan de alta', (h) => h.plan.planAlta = v),
            ),
            const TituloRubro('Paciente o familiar que recibe las instrucciones', rubros: '129'),
            if (p.firmaPacienteFamiliar case final f?)
              ListTile(title: Text(f.nombre), subtitle: VerFirma(f))
            else
              OutlinedButton.icon(
                onPressed: () async {
                  final f = await pedirFirma(context, ref,
                      titulo: 'Firma del paciente o familiar', permitirPerfil: false, pedirCedula: false);
                  if (f != null && context.mounted) {
                    await editarHoja(context, ref, hoja, 'Firma paciente/familiar', (h) => h.plan.firmaPacienteFamiliar = f);
                  }
                },
                icon: const Icon(Icons.draw),
                label: const Text('Firma del paciente o familiar'),
              ),
            const TituloRubro('Nombre, cédula y firma del responsable por turno', rubros: '130'),
            for (final tt in Turno.values)
              Card(
                child: ListTile(
                  leading: EtiquetaTurno(tt),
                  title: Text(p.responsables[tt]?.nombre ?? 'Sin firmar'),
                  subtitle: p.responsables[tt] == null
                      ? null
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Cédula ${p.responsables[tt]!.cedula}'),
                          VerFirma(p.responsables[tt]!, color: colorDe(tt.tinta)),
                        ]),
                  trailing: p.responsables[tt] == null
                      ? FilledButton(onPressed: () => _firmarTurno(hoja, tt), child: const Text('Firmar'))
                      : const Icon(Icons.verified),
                ),
              ),
            const SizedBox(height: 32),
          ]);
        },
      );
}

class _PlanTurno extends StatefulWidget {
  const _PlanTurno({super.key, required this.turno, required this.valor, required this.alGuardar});
  final Turno turno;
  final PlanTurno? valor;
  final ValueChanged<PlanTurno> alGuardar;

  @override
  State<_PlanTurno> createState() => _PlanTurnoState();
}

class _PlanTurnoState extends State<_PlanTurno> {
  late final _dx = TextEditingController(text: widget.valor?.diagnostico);
  late final _int = TextEditingController(text: widget.valor?.intervenciones);
  late final _res = TextEditingController(text: widget.valor?.resultado);

  @override
  void dispose() {
    _dx.dispose();
    _int.dispose();
    _res.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TituloRubro('Plan de cuidados ${widget.turno.nombre.toLowerCase()}', rubros: '123-125'),
        CampoTexto(
          controlador: _dx,
          etiqueta: '123 · Diagnóstico de enfermería (NANDA)',
          ayuda: 'Etiqueta, definición, características definitorias y factores relacionados (R/C, M/P)',
          lineas: 3,
        ),
        espacio,
        CampoTexto(controlador: _int, etiqueta: '124 · Intervenciones de enfermería', lineas: 3),
        espacio,
        CampoTexto(controlador: _res, etiqueta: '125 · Resultado o evolución (NOC)', lineas: 3),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () => widget.alGuardar(PlanTurno(
              diagnostico: _dx.text.trim(),
              intervenciones: _int.text.trim(),
              resultado: _res.text.trim(),
            )),
            child: const Text('Guardar plan'),
          ),
        ),
      ]);
}

class _TextoLargo extends StatefulWidget {
  const _TextoLargo({super.key, required this.valor, required this.etiqueta, required this.alGuardar});
  final String valor;
  final String etiqueta;
  final ValueChanged<String> alGuardar;

  @override
  State<_TextoLargo> createState() => _TextoLargoState();
}

class _TextoLargoState extends State<_TextoLargo> {
  late final _c = TextEditingController(text: widget.valor);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: CampoTexto(controlador: _c, etiqueta: widget.etiqueta, lineas: 2)),
          IconButton(onPressed: () => widget.alGuardar(_c.text.trim()), icon: const Icon(Icons.save)),
        ]),
      );
}
