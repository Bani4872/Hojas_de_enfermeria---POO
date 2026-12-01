import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';
import '../../estado/acciones.dart';
import '../../estado/proveedores.dart';
import '../comun/campos.dart';
import '../comun/capturar_escala.dart';
import '../comun/selector_turno.dart';
import '../comun/utilidades.dart';
import '../hoja/secciones.dart';
import 'esqueleto.dart';

const _nombresHigiene = {
  MedidaHigienica.banoRegadera: 'Baño en regadera',
  MedidaHigienica.aseoParcial: 'Aseo parcial',
  MedidaHigienica.banoEsponja: 'Baño de esponja',
  MedidaHigienica.lavadoManos: 'Lavado de manos',
  MedidaHigienica.aseoBucal: 'Aseo bucal',
};
const _nombresUpp = {
  MedidaUpp.higienePiel: 'Higiene de la piel',
  MedidaUpp.liberadoresPresion: 'Liberadores de presión',
  MedidaUpp.colchonPresionAlterna: 'Colchón de presión alterna',
  MedidaUpp.almohadillas: 'Almohadillas',
  MedidaUpp.cambioPanal: 'Cambio de pañal',
  MedidaUpp.lubricacionPiel: 'Lubricación de la piel',
};
const _nombresCaidas = {
  MedidaCaidas.barandalesEnAlto: 'Barandales en alto',
  MedidaCaidas.contencionMecanica: 'Contención mecánica',
  MedidaCaidas.nivelBajoCama: 'Nivel bajo de cama',
  MedidaCaidas.familiarPermanente: 'Familiar permanente',
  MedidaCaidas.educacionFamiliares: 'Educación a familiares',
  MedidaCaidas.vigilanciaContinua: 'Vigilancia continua',
};
const _nombresEvacuacion = {
  CaracteristicaEvacuacion.melena: 'Melena',
  CaracteristicaEvacuacion.acolia: 'Acolia',
  CaracteristicaEvacuacion.conMoco: 'C/ moco',
  CaracteristicaEvacuacion.conSangre: 'C/ sangre',
  CaracteristicaEvacuacion.conParasitos: 'C/ parásitos',
};
const _nombresOstomia = {
  TipoOstomia.colostomia: 'Colostomía',
  TipoOstomia.ileostomia: 'Ileostomía',
  TipoOstomia.urostomia: 'Urostomía',
  TipoOstomia.traqueostomia: 'Traqueostomía',
};
const _nombresOxigeno = {
  DispositivoOxigeno.puntasNasales: 'Puntas nasales',
  DispositivoOxigeno.mascarilla: 'Mascarilla',
  DispositivoOxigeno.nebulizador: 'Nebulizador',
  DispositivoOxigeno.ventilacionMecanica: 'Ventilación mecánica',
  DispositivoOxigeno.cpap: 'CPAP',
  DispositivoOxigeno.otro: 'Otro',
};

/// Piel y cuidados (rubros 50-62).
class PantallaPiel extends ConsumerStatefulWidget {
  const PantallaPiel({super.key, required this.hojaId});
  final String hojaId;

  @override
  ConsumerState<PantallaPiel> createState() => _PantallaPielState();
}

class _PantallaPielState extends ConsumerState<PantallaPiel> {
  Turno _turno = turnoActual();

  Future<bool> _editar(HojaHospitalizacion hoja, String accion, void Function(PielYCuidados p) cambio) =>
      editarHoja(context, ref, hoja, accion, (h) => cambio(h.piel));

  /// Chips de selección múltiple que se guardan al tocar.
  Widget _chips<T extends Enum>(HojaHospitalizacion hoja, String accion, Map<T, String> nombres,
      Map<Turno, Set<T>> mapa) {
    final actual = mapa[_turno] ?? <T>{};
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final e in nombres.entries)
        FilterChip(
          label: Text(e.value),
          selected: actual.contains(e.key),
          onSelected: (si) => _editar(hoja, '$accion ${_turno.abreviatura}', (p) {
            final s = {...actual};
            if (si) {
              s.add(e.key);
            } else {
              s.remove(e.key);
            }
            mapa[_turno] = s;
          }),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => EsqueletoSeccion(
        hojaId: widget.hojaId,
        seccion: Seccion.piel,
        cuerpo: (hoja) {
          final p = hoja.piel;
          final t = _turno;
          return ListView(padding: const EdgeInsets.all(12), children: [
            Center(child: SelectorTurno(turno: t, alCambiar: (x) => setState(() => _turno = x))),
            const TituloRubro('Daño tisular: toque la figura para marcar con X', rubros: '50'),
            _DiagramaCuerpo(
              marcas: p.danoTisular,
              alMarcar: (m) => _editar(hoja, 'Marca de daño tisular', (p) => p.danoTisular.add(m)),
            ),
            if (p.danoTisular.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _editar(hoja, 'Quitar marca de daño tisular', (p) => p.danoTisular.removeLast()),
                  icon: const Icon(Icons.undo),
                  label: const Text('Quitar última marca'),
                ),
              ),
            _Texto(
              key: const ValueKey('descripcion'),
              valor: p.descripcionDano,
              etiqueta: '51 · Descripción (cortadura, abrasión, quemadura, UPP...)',
              alGuardar: (x) => _editar(hoja, 'Descripción del daño tisular', (p) => p.descripcionDano = x),
            ),
            _Texto(
              key: ValueKey('cuidados-$t'),
              valor: p.cuidadosPiel[t] ?? '',
              etiqueta: '52 · Cuidados ${t.abreviatura}',
              alGuardar: (x) => _editar(hoja, 'Cuidados de piel ${t.abreviatura}', (p) => p.cuidadosPiel[t] = x),
            ),
            const TituloRubro('Oxígeno', rubros: '53'),
            _Oxigeno(
              key: ValueKey('oxigeno-$t'),
              valor: p.oxigeno[t],
              alGuardar: (o) => _editar(hoja, 'Oxígeno ${t.abreviatura}', (p) {
                if (o == null) {
                  p.oxigeno.remove(t);
                } else {
                  p.oxigeno[t] = o;
                }
              }),
            ),
            const TituloRubro('Evacuación', rubros: '54-56'),
            _Evacuacion(
              key: ValueKey('evacuacion-$t'),
              valor: p.evacuacion[t],
              alGuardar: (e) => _editar(hoja, 'Evacuación ${t.abreviatura}', (p) => p.evacuacion[t] = e),
            ),
            const TituloRubro('Ostomías', rubros: '57-58'),
            for (final o in TipoOstomia.values)
              _Ostomia(
                key: ValueKey('ostomia-$o'),
                nombre: _nombresOstomia[o]!,
                estadoPiel: p.ostomias[o],
                alGuardar: (estado) => _editar(hoja, 'Ostomía ${_nombresOstomia[o]}', (p) {
                  if (estado == null) {
                    p.ostomias.remove(o);
                  } else {
                    p.ostomias[o] = estado;
                  }
                }),
              ),
            const TituloRubro('Medidas higiénicas', rubros: '59'),
            _chips(hoja, 'Medidas higiénicas', _nombresHigiene, p.higiene),
            const TituloRubro('Escala de Braden', rubros: '60'),
            if (p.braden[t] case final b?)
              ResumenEscala(b, alTocar: () => _braden(hoja, b))
            else
              OutlinedButton.icon(
                onPressed: () => _braden(hoja, null),
                icon: const Icon(Icons.add),
                label: Text('Valorar Braden ${t.abreviatura}'),
              ),
            const TituloRubro('Medidas preventivas de UPP', rubros: '61'),
            _chips(hoja, 'Medidas UPP', _nombresUpp, p.medidasUpp),
            const Padding(
              padding: EdgeInsets.only(top: 12, bottom: 4),
              child: Text('Cambios posturales: toque la hora de movilización'),
            ),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (final c in horario.columnas)
                FilterChip(
                  label: Text('$c'),
                  showCheckmark: false,
                  selected: p.cambiosPosturales.contains(c),
                  selectedColor: colorDe(horario.turnoDeColumna(c).tinta).withValues(alpha: 0.35),
                  onSelected: (si) => _editar(hoja, 'Cambio postural $c', (p) {
                    if (si) {
                      p.registrarCambioPostural(c);
                    } else {
                      p.cambiosPosturales.remove(c);
                    }
                  }),
                ),
            ]),
            const TituloRubro('Medidas preventivas de caídas', rubros: '62'),
            _chips(hoja, 'Medidas de caídas', _nombresCaidas, p.medidasCaidas),
            const SizedBox(height: 32),
          ]);
        },
      );

  Future<void> _braden(HojaHospitalizacion hoja, RegistroEscala? existente) async {
    final r = await capturarEscala(context, CatalogoEscalas.braden, _turno, existente: existente);
    if (r == null || !mounted) return;
    await _editar(hoja, 'Braden ${_turno.abreviatura}', (p) => p.braden[_turno] = r);
  }
}

/// Texto con botón de guardar.
class _Texto extends StatefulWidget {
  const _Texto({super.key, required this.valor, required this.etiqueta, required this.alGuardar});
  final String valor;
  final String etiqueta;
  final ValueChanged<String> alGuardar;

  @override
  State<_Texto> createState() => _TextoState();
}

class _TextoState extends State<_Texto> {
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
          IconButton(onPressed: () => widget.alGuardar(_c.text.trim()), icon: const Icon(Icons.save), tooltip: 'Guardar'),
        ]),
      );
}

/// Diagrama del cuerpo (frente, espalda, perfil) para marcar el daño tisular.
class _DiagramaCuerpo extends StatelessWidget {
  const _DiagramaCuerpo({required this.marcas, required this.alMarcar});
  final List<MarcaDanoTisular> marcas;
  final ValueChanged<MarcaDanoTisular> alMarcar;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final v in VistaCuerpo.values)
          Expanded(
            child: Column(children: [
              AspectRatio(
                aspectRatio: 0.5,
                child: LayoutBuilder(
                  builder: (context, c) => GestureDetector(
                    onTapUp: (d) => alMarcar(MarcaDanoTisular(
                      v,
                      (d.localPosition.dx / c.maxWidth).clamp(0.0, 1.0),
                      (d.localPosition.dy / c.maxHeight).clamp(0.0, 1.0),
                    )),
                    child: CustomPaint(
                      painter: _PintorCuerpo(v, [for (final m in marcas) if (m.vista == v) m]),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
              Text(switch (v) {
                VistaCuerpo.frontal => 'Frente',
                VistaCuerpo.posterior => 'Espalda',
                VistaCuerpo.lateral => 'Perfil',
              }),
            ]),
          ),
      ]);
}

class _PintorCuerpo extends CustomPainter {
  _PintorCuerpo(this.vista, this.marcas);
  final VistaCuerpo vista;
  final List<MarcaDanoTisular> marcas;

  @override
  void paint(Canvas canvas, Size s) {
    final piel = Paint()..color = const Color(0xFFF3D3BD);
    final borde = Paint()
      ..color = const Color(0xFF9E7B65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final w = s.width, h = s.height;
    final lateral = vista == VistaCuerpo.lateral;
    final ancho = lateral ? 0.22 : 0.40;
    final partes = <RRect>[
      // Torso
      RRect.fromRectAndRadius(Rect.fromLTWH(w * (0.5 - ancho / 2), h * 0.15, w * ancho, h * 0.35), const Radius.circular(10)),
      // Piernas
      if (lateral)
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.40, h * 0.49, w * 0.20, h * 0.47), const Radius.circular(8))
      else ...[
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.31, h * 0.49, w * 0.17, h * 0.47), const Radius.circular(8)),
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.52, h * 0.49, w * 0.17, h * 0.47), const Radius.circular(8)),
      ],
      // Brazos
      if (lateral)
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.44, h * 0.17, w * 0.12, h * 0.33), const Radius.circular(8))
      else ...[
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.12, h * 0.16, w * 0.14, h * 0.34), const Radius.circular(8)),
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.74, h * 0.16, w * 0.14, h * 0.34), const Radius.circular(8)),
      ],
    ];
    for (final p in partes) {
      canvas.drawRRect(p, piel);
      canvas.drawRRect(p, borde);
    }
    final cabeza = Offset(w * 0.5, h * 0.08);
    canvas.drawCircle(cabeza, w * 0.13, piel);
    canvas.drawCircle(cabeza, w * 0.13, borde);
    if (vista == VistaCuerpo.frontal) {
      // Ojos para distinguir frente de espalda.
      canvas.drawCircle(Offset(w * 0.45, h * 0.07), 1.8, borde);
      canvas.drawCircle(Offset(w * 0.55, h * 0.07), 1.8, borde);
    }

    final x = Paint()
      ..color = const Color(0xFFC62828)
      ..strokeWidth = 2.5;
    for (final m in marcas) {
      final c = Offset(m.x * w, m.y * h);
      canvas.drawLine(c + const Offset(-6, -6), c + const Offset(6, 6), x);
      canvas.drawLine(c + const Offset(-6, 6), c + const Offset(6, -6), x);
    }
  }

  @override
  bool shouldRepaint(_PintorCuerpo old) => true;
}

/// Oxígeno de un turno (rubro 53).
class _Oxigeno extends StatefulWidget {
  const _Oxigeno({super.key, required this.valor, required this.alGuardar});
  final RegistroOxigeno? valor;
  final ValueChanged<RegistroOxigeno?> alGuardar;

  @override
  State<_Oxigeno> createState() => _OxigenoState();
}

class _OxigenoState extends State<_Oxigeno> {
  late DispositivoOxigeno? _disp = widget.valor?.dispositivo;
  late final _litros = TextEditingController(text: num2(widget.valor?.litrosMinuto).replaceAll('-', ''));
  late final _fio2 = TextEditingController(text: widget.valor?.fio2?.toString());
  late final _otro = TextEditingController(text: widget.valor?.descripcion);
  late bool _reservorio = widget.valor?.conReservorio ?? false;
  late bool _continuo = widget.valor?.continuo ?? true;

  @override
  void dispose() {
    _litros.dispose();
    _fio2.dispose();
    _otro.dispose();
    super.dispose();
  }

  void _guardar() {
    final l = leerDecimal(_litros.text), f = leerEntero(_fio2.text);
    final RegistroOxigeno? r;
    switch (_disp) {
      case null:
        r = null;
      case DispositivoOxigeno.puntasNasales:
        if (l == null) return avisar(context, 'Indique litros por minuto');
        r = RegistroOxigeno.puntasNasales(l);
      case DispositivoOxigeno.mascarilla:
        if (l == null) return avisar(context, 'Indique litros por minuto');
        r = RegistroOxigeno.mascarilla(l, conReservorio: _reservorio);
      case DispositivoOxigeno.nebulizador:
        if (f == null) return avisar(context, 'Indique la FiO2');
        r = RegistroOxigeno.nebulizador(f, continuo: _continuo);
      case DispositivoOxigeno.ventilacionMecanica:
        if (f == null) return avisar(context, 'Indique la FiO2');
        r = RegistroOxigeno.ventilacionMecanica(f);
      case DispositivoOxigeno.cpap:
        if (f == null) return avisar(context, 'Indique la FiO2');
        r = RegistroOxigeno.cpap(f);
      case DispositivoOxigeno.otro:
        if (_otro.text.trim().isEmpty) return avisar(context, 'Describa el dispositivo');
        r = RegistroOxigeno.otro(_otro.text.trim());
    }
    widget.alGuardar(r);
  }

  @override
  Widget build(BuildContext context) {
    final usaLitros = _disp == DispositivoOxigeno.puntasNasales || _disp == DispositivoOxigeno.mascarilla;
    final usaFio2 = _disp == DispositivoOxigeno.nebulizador ||
        _disp == DispositivoOxigeno.ventilacionMecanica ||
        _disp == DispositivoOxigeno.cpap;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        ChoiceChip(label: const Text('Sin oxígeno'), selected: _disp == null, onSelected: (_) => setState(() => _disp = null)),
        for (final e in _nombresOxigeno.entries)
          ChoiceChip(label: Text(e.value), selected: _disp == e.key, onSelected: (_) => setState(() => _disp = e.key)),
      ]),
      espacio,
      if (usaLitros) CampoNumero(controlador: _litros, etiqueta: 'Litros por minuto', sufijo: 'L/min', decimal: true),
      if (_disp == DispositivoOxigeno.mascarilla)
        SwitchListTile(
          title: Text(_reservorio ? 'Con reservorio (R)' : 'Simple (S)'),
          value: _reservorio,
          onChanged: (v) => setState(() => _reservorio = v),
        ),
      if (usaFio2) CampoNumero(controlador: _fio2, etiqueta: 'FiO2', sufijo: '%'),
      if (_disp == DispositivoOxigeno.nebulizador)
        SwitchListTile(
          title: Text(_continuo ? 'Continuo (C)' : 'Intermitente (I)'),
          value: _continuo,
          onChanged: (v) => setState(() => _continuo = v),
        ),
      if (_disp == DispositivoOxigeno.otro) CampoTexto(controlador: _otro, etiqueta: 'Dispositivo'),
      Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _guardar, child: const Text('Guardar oxígeno'))),
    ]);
  }
}

/// Evacuación de un turno (rubros 54-56).
class _Evacuacion extends StatefulWidget {
  const _Evacuacion({super.key, required this.valor, required this.alGuardar});
  final Evacuacion? valor;
  final ValueChanged<Evacuacion> alGuardar;

  @override
  State<_Evacuacion> createState() => _EvacuacionState();
}

class _EvacuacionState extends State<_Evacuacion> {
  late int? _bristol = widget.valor?.bristol;
  late int _frecuencia = widget.valor?.frecuencia ?? 0;
  late final Set<CaracteristicaEvacuacion> _car = {...?widget.valor?.caracteristicas};

  @override
  Widget build(BuildContext context) {
    final opciones = CatalogoEscalas.bristol.items.first.opciones;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Text('55 · Frecuencia en el turno: '),
        IconButton(
            onPressed: _frecuencia == 0 ? null : () => setState(() => _frecuencia--), icon: const Icon(Icons.remove_circle_outline)),
        Text('$_frecuencia', style: Theme.of(context).textTheme.titleLarge),
        IconButton(onPressed: () => setState(() => _frecuencia++), icon: const Icon(Icons.add_circle_outline)),
      ]),
      const Text('54 · Escala de Bristol'),
      Wrap(spacing: 4, runSpacing: 4, children: [
        for (final o in opciones)
          Tooltip(
            message: o.texto,
            child: ChoiceChip(
              label: Text('${o.puntos}'),
              selected: _bristol == o.puntos,
              onSelected: (_) => setState(() => _bristol = _bristol == o.puntos ? null : o.puntos),
            ),
          ),
      ]),
      if (_bristol != null) Text(opciones[_bristol! - 1].texto, style: const TextStyle(fontSize: 12)),
      espacio,
      const Text('56 · Características'),
      Wrap(spacing: 6, children: [
        for (final e in _nombresEvacuacion.entries)
          FilterChip(
            label: Text(e.value),
            selected: _car.contains(e.key),
            onSelected: (si) => setState(() => si ? _car.add(e.key) : _car.remove(e.key)),
          ),
      ]),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => widget.alGuardar(Evacuacion(bristol: _bristol, frecuencia: _frecuencia, caracteristicas: {..._car})),
          child: const Text('Guardar evacuación'),
        ),
      ),
    ]);
  }
}

/// Una ostomía (rubros 57-58): si el paciente la tiene y cómo está la piel.
class _Ostomia extends StatefulWidget {
  const _Ostomia({super.key, required this.nombre, required this.estadoPiel, required this.alGuardar});
  final String nombre;
  final String? estadoPiel;
  final ValueChanged<String?> alGuardar;

  @override
  State<_Ostomia> createState() => _OstomiaState();
}

class _OstomiaState extends State<_Ostomia> {
  late bool _tiene = widget.estadoPiel != null;
  late final _c = TextEditingController(text: widget.estadoPiel);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        CheckboxListTile(
          title: Text(widget.nombre),
          value: _tiene,
          onChanged: (v) {
            setState(() => _tiene = v ?? false);
            if (!_tiene) widget.alGuardar(null);
          },
        ),
        if (_tiene)
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Row(children: [
              Expanded(child: CampoTexto(controlador: _c, etiqueta: '58 · Estado de la piel periostomal')),
              IconButton(onPressed: () => widget.alGuardar(_c.text.trim()), icon: const Icon(Icons.save)),
            ]),
          ),
      ]);
}
