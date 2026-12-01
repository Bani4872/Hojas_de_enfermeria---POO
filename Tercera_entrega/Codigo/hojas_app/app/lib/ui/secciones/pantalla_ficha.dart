import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';
import '../../datos/almacenamiento.dart';
import '../../estado/acciones.dart';
import '../../estado/proveedores.dart';
import '../comun/campos.dart';
import '../comun/hallazgos.dart';
import '../comun/utilidades.dart';

/// Ficha de identificación y somatometría (rubros 1-18). Sirve para
/// registrar un paciente nuevo (`hojaId == null`) o corregir la ficha.
class PantallaFicha extends ConsumerStatefulWidget {
  const PantallaFicha({super.key, required this.hojaId});
  final String? hojaId;

  @override
  ConsumerState<PantallaFicha> createState() => _PantallaFichaState();
}

class _PantallaFichaState extends ConsumerState<PantallaFicha> {
  late final HojaHospitalizacion? _hoja =
      widget.hojaId == null ? null : verHojaUnaVez(ref, widget.hojaId!);
  late final FichaIdentificacion? _f = _hoja?.ficha;

  late final _nombre = TextEditingController(text: _f?.nombre);
  late final _cama = TextEditingController(text: _f?.cama);
  late final _expediente = TextEditingController(text: _f?.numExpediente);
  late final _servicio = TextEditingController(text: _f?.servicio);
  late final _diagnostico = TextEditingController(text: _f?.diagnosticoMedico);
  late final _alergias = TextEditingController(text: _f?.alergias);
  late final _peso = TextEditingController(text: _f?.pesoKg == null ? '' : num2(_f!.pesoKg, decimales: 3));
  late final _talla = TextEditingController(text: _f?.tallaM == null ? '' : num2(_f!.tallaM, decimales: 2));
  late final _pc = TextEditingController(text: _f?.perimetroCefalicoCm == null ? '' : num2(_f!.perimetroCefalicoCm));
  late final _pa = TextEditingController(text: _f?.perimetroAbdominalCm == null ? '' : num2(_f!.perimetroAbdominalCm));
  late DateTime? _nacimiento = _f?.fechaNacimiento;
  late DateTime _ingreso = _f?.fechaIngreso ?? DateTime.now();
  late Genero? _genero = _f?.genero;
  late GrupoSanguineo? _grupo = _f?.grupo;
  late FactorRh? _rh = _f?.rh;

  @override
  void dispose() {
    for (final c in [_nombre, _cama, _expediente, _servicio, _diagnostico, _alergias, _peso, _talla, _pc, _pa]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Ficha armada con lo que hay en pantalla (para cálculos en vivo).
  FichaIdentificacion _armar() => FichaIdentificacion(
        nombre: _nombre.text.trim(),
        fechaIngreso: _ingreso,
        fechaNacimiento: _nacimiento,
        cama: _cama.text.trim(),
        genero: _genero,
        numExpediente: _expediente.text.trim().toUpperCase(),
        grupo: _grupo,
        rh: _rh,
        servicio: _servicio.text.trim(),
        diagnosticoMedico: _diagnostico.text.trim(),
        alergias: _alergias.text.trim(),
        pesoKg: leerDecimal(_peso.text),
        tallaM: leerDecimal(_talla.text),
        perimetroCefalicoCm: leerDecimal(_pc.text),
        perimetroAbdominalCm: leerDecimal(_pa.text),
      );

  Future<void> _guardar() async {
    final ficha = _armar();
    if (!await revisarAntesDeGuardar(context, ficha.validar(DateTime.now()))) return;
    if (!mounted) return;
    final hoja = _hoja;
    if (hoja == null) {
      final ahora = DateTime.now();
      final nueva = HojaHospitalizacion(id: idAleatorio(), jornada: horario.jornadaDe(ahora), ficha: ficha);
      nueva.editar(ref.read(perfilProvider)?.nombre ?? 'Sin perfil', 'Creación de la hoja', (_) {});
      await ref.read(hojasProvider.notifier).guardar(nueva);
      if (mounted) context.pop();
      return;
    }
    final ok = await editarHoja(context, ref, hoja, 'Ficha de identificación', (h) {
      final f = h.ficha;
      f
        ..nombre = ficha.nombre
        ..fechaIngreso = ficha.fechaIngreso
        ..fechaNacimiento = ficha.fechaNacimiento
        ..cama = ficha.cama
        ..genero = ficha.genero
        ..numExpediente = ficha.numExpediente
        ..grupo = ficha.grupo
        ..rh = ficha.rh
        ..servicio = ficha.servicio
        ..diagnosticoMedico = ficha.diagnosticoMedico
        ..alergias = ficha.alergias
        ..pesoKg = ficha.pesoKg
        ..tallaM = ficha.tallaM
        ..perimetroCefalicoCm = ficha.perimetroCefalicoCm
        ..perimetroAbdominalCm = ficha.perimetroAbdominalCm;
    });
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final f = _armar();
    final ahora = DateTime.now();
    // Mientras se escribe puede haber datos a medias (talla en cm, fecha
    // futura): los cálculos no deben tumbar la pantalla.
    double? imc;
    String? edad;
    try {
      imc = f.imc;
    } on ArgumentError {
      imc = null;
    }
    try {
      edad = f.edad(ahora);
    } on ArgumentError {
      edad = null;
    }
    final rojo = colorDe(Tinta.rojo);

    return Scaffold(
      appBar: AppBar(title: Text(_hoja == null ? 'Nuevo paciente' : 'Ficha de identificación')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        CampoTexto(controlador: _nombre, etiqueta: '1 · Nombre (nombre y apellidos)'),
        espacio,
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.cake),
              label: Text('3 · Nacimiento: ${Formato.fecha(_nacimiento)}'),
              onPressed: () async {
                final d = await elegirFecha(context, inicial: _nacimiento ?? DateTime(1980));
                if (d != null) setState(() => _nacimiento = d);
              },
            ),
          ),
          const SizedBox(width: 12),
          Text('4 · Edad: ${edad ?? '-'}'),
        ]),
        espacio,
        Row(children: [
          Expanded(child: CampoTexto(controlador: _cama, etiqueta: '5 · Cama')),
          const SizedBox(width: 12),
          const Text('6 · Género '),
          SegmentedButton<Genero>(
            segments: [for (final g in Genero.values) ButtonSegment(value: g, label: Text(g.letra))],
            selected: {if (_genero != null) _genero!},
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _genero = s.firstOrNull),
          ),
        ]),
        espacio,
        CampoTexto(
          controlador: _expediente,
          etiqueta: '7 · Número de expediente',
          ayuda: 'Ej. RIJP650928/2',
          mayusculas: true,
        ),
        espacio,
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
          const Text('8 · Grupo '),
          DropdownButton<GrupoSanguineo>(
            value: _grupo,
            hint: const Text('-'),
            items: [for (final g in GrupoSanguineo.values) DropdownMenuItem(value: g, child: Text(g.texto))],
            onChanged: (g) => setState(() => _grupo = g),
          ),
          const Text('9 · Rh '),
          SegmentedButton<FactorRh>(
            segments: const [
              ButtonSegment(value: FactorRh.positivo, label: Text('POS')),
              ButtonSegment(value: FactorRh.negativo, label: Text('NEG')),
            ],
            selected: {if (_rh != null) _rh!},
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _rh = s.firstOrNull),
          ),
        ]),
        espacio,
        CampoTexto(controlador: _servicio, etiqueta: '10 · Servicio'),
        espacio,
        CampoTexto(controlador: _diagnostico, etiqueta: '11 · Diagnóstico médico', lineas: 2),
        espacio,
        TextField(
          controller: _alergias,
          style: TextStyle(color: rojo, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            labelText: '12 · Alergias (se imprimen en rojo)',
            labelStyle: TextStyle(color: rojo),
          ),
        ),
        Wrap(spacing: 8, children: [
          for (final v in [FichaIdentificacion.sinAlergias, FichaIdentificacion.alergiasDesconocidas])
            ActionChip(label: Text(v), onPressed: () => setState(() => _alergias.text = v)),
        ]),
        const TituloRubro('Somatometría', rubros: '13-17'),
        Row(children: [
          Expanded(
            child: CampoNumero(
                controlador: _peso, etiqueta: '13 · Peso', sufijo: 'kg', decimal: true,
                alCambiar: (_) => setState(() {})),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: CampoNumero(
                controlador: _talla, etiqueta: '14 · Talla', sufijo: 'm', decimal: true,
                ayuda: 'En metros: 1.60', alCambiar: (_) => setState(() {})),
          ),
        ]),
        espacio,
        Text('15 · IMC: ${imc == null ? '-' : '${num2(imc)} (${Formulas.clasificarImc(imc)})'}',
            style: Theme.of(context).textTheme.titleMedium),
        espacio,
        Row(children: [
          Expanded(child: CampoNumero(controlador: _pc, etiqueta: '16 · Perímetro cefálico', sufijo: 'cm', decimal: true)),
          const SizedBox(width: 12),
          Expanded(child: CampoNumero(controlador: _pa, etiqueta: '17 · Perímetro abdominal', sufijo: 'cm', decimal: true)),
        ]),
        const TituloRubro('Estancia', rubros: '18'),
        OutlinedButton.icon(
          icon: const Icon(Icons.login),
          label: Text('Ingreso: ${Formato.fecha(_ingreso)} ${Formato.hora(_ingreso)}'),
          onPressed: () async {
            final d = await elegirFechaHora(context, inicial: _ingreso);
            if (d != null) setState(() => _ingreso = d);
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('18 · Días de estancia: ${f.diasEstancia(ahora)} '
              '(si ingresó entre 0:01 y 6:59 cuenta como día 0)'),
        ),
        espacio,
        FilledButton(onPressed: _guardar, child: Text(_hoja == null ? 'Registrar paciente' : 'Guardar')),
        const SizedBox(height: 32),
      ]),
    );
  }
}
