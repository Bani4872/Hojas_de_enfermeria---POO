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

/// Accesos venosos (34-43) y sondas / drenajes (44-49).
class PantallaDispositivos extends ConsumerWidget {
  const PantallaDispositivos({super.key, required this.hojaId});
  final String hojaId;

  Future<void> _acceso(BuildContext context, WidgetRef ref, HojaHospitalizacion hoja, {int? indice}) async {
    final existente = indice == null ? null : hoja.dispositivos.accesos[indice];
    final a = await Navigator.of(context).push<AccesoVenoso>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PantallaAcceso(existente: existente, hoy: hoja.jornada),
    ));
    if (a == null || !context.mounted) return;
    await editarHoja(context, ref, hoja, 'Acceso venoso ${a.tipo.siglas}', (h) {
      if (indice == null) {
        h.dispositivos.accesos.add(a);
      } else {
        h.dispositivos.accesos[indice] = a;
      }
    });
  }

  Future<void> _sonda(BuildContext context, WidgetRef ref, HojaHospitalizacion hoja, {int? indice}) async {
    final existente = indice == null ? null : hoja.dispositivos.sondas[indice];
    final s = await Navigator.of(context).push<SondaDrenaje>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PantallaSonda(existente: existente),
    ));
    if (s == null || !context.mounted) return;
    await editarHoja(context, ref, hoja, 'Sonda/drenaje ${s.tipo}', (h) {
      if (indice == null) {
        h.dispositivos.sondas.add(s);
      } else {
        h.dispositivos.sondas[indice] = s;
      }
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => EsqueletoSeccion(
        hojaId: hojaId,
        seccion: Seccion.dispositivos,
        cuerpo: (hoja) {
          final d = hoja.dispositivos;
          final esquema = Theme.of(context).colorScheme;
          return ListView(padding: const EdgeInsets.all(12), children: [
            const TituloRubro('Accesos venosos periféricos / centrales', rubros: '34-42'),
            if (d.accesos.isEmpty) const Vacio('Sin accesos venosos'),
            for (final (i, a) in d.accesos.indexed)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colorSemaforo(a.interpretacionMaddox?.semaforo, esquema),
                    foregroundColor: Colors.white,
                    child: Text(a.maddox == null ? '-' : '${a.maddox}'),
                  ),
                  title: Text('${a.tipo.siglas} ${a.calibre} · ${a.sitioAnatomico}'),
                  subtitle: Text([
                    'Instalación ${Formato.fecha(a.fechaInstalacion)} · ${a.diasCateter(hoja.jornada)} días',
                    'Mantenimiento ${a.textoMantenimiento}',
                    if (a.fechaRetiro != null) 'Retiro ${Formato.fecha(a.fechaRetiro)}: ${a.motivoRetiro}',
                    if (a.interpretacionMaddox != null) 'Maddox: ${a.interpretacionMaddox!.texto}',
                  ].join('\n')),
                  isThreeLine: true,
                  onTap: () => _acceso(context, ref, hoja, indice: i),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => _acceso(context, ref, hoja),
              icon: const Icon(Icons.add),
              label: const Text('Agregar acceso venoso'),
            ),
            const TituloRubro('Observaciones de accesos', rubros: '43'),
            _TextoGuardable(
              valor: d.observacionesAccesos,
              etiqueta: 'Flebitis mecánica/química/infección, infiltración, oclusión, hematoma...',
              alGuardar: (t) => editarHoja(context, ref, hoja, 'Observaciones de accesos',
                  (h) => h.dispositivos.observacionesAccesos = t),
            ),
            const TituloRubro('Sondas y drenajes', rubros: '44-49'),
            if (d.sondas.isEmpty) const Vacio('Sin sondas ni drenajes'),
            for (final (i, s) in d.sondas.indexed)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.linear_scale),
                  title: Text(s.tipo),
                  subtitle: Text([
                    'Instalación ${Formato.fecha(s.fechaInstalacion)} · mantenimiento ${Formato.fecha(s.fechaMantenimiento)}',
                    if (s.fechaRetiro != null) 'Retiro ${Formato.fecha(s.fechaRetiro)}: ${s.motivoRetiro}',
                    if (s.observaciones.isNotEmpty) 'Aspecto: ${s.observaciones}',
                  ].join('\n')),
                  onTap: () => _sonda(context, ref, hoja, indice: i),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => _sonda(context, ref, hoja),
              icon: const Icon(Icons.add),
              label: const Text('Agregar sonda o drenaje'),
            ),
            const SizedBox(height: 32),
          ]);
        },
      );
}

/// Campo de texto con botón de guardar (para observaciones largas).
class _TextoGuardable extends StatefulWidget {
  const _TextoGuardable({required this.valor, required this.etiqueta, required this.alGuardar});
  final String valor;
  final String etiqueta;
  final ValueChanged<String> alGuardar;

  @override
  State<_TextoGuardable> createState() => _TextoGuardableState();
}

class _TextoGuardableState extends State<_TextoGuardable> {
  late final _c = TextEditingController(text: widget.valor);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        CampoTexto(controlador: _c, etiqueta: widget.etiqueta, lineas: 2),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: () => widget.alGuardar(_c.text.trim()), child: const Text('Guardar')),
        ),
      ]);
}

/// Botón que muestra una fecha y abre el calendario.
class BotonFecha extends StatelessWidget {
  const BotonFecha({super.key, required this.etiqueta, required this.fecha, required this.alCambiar, this.borrable = false});
  final String etiqueta;
  final DateTime? fecha;
  final ValueChanged<DateTime?> alCambiar;
  final bool borrable;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () async {
              final d = await elegirFecha(context, inicial: fecha);
              if (d != null) alCambiar(d);
            },
            child: Align(alignment: Alignment.centerLeft, child: Text('$etiqueta: ${Formato.fecha(fecha)}')),
          ),
        ),
        if (borrable && fecha != null)
          IconButton(onPressed: () => alCambiar(null), icon: const Icon(Icons.clear), tooltip: 'Quitar'),
      ]);
}

/// Chips de sugerencias que escriben en un campo.
class Sugerencias extends StatelessWidget {
  const Sugerencias({super.key, required this.opciones, required this.controlador});
  final List<String> opciones;
  final TextEditingController controlador;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, children: [
        for (final o in opciones) ActionChip(label: Text(o), onPressed: () => controlador.text = o),
      ]);
}

class _PantallaAcceso extends StatefulWidget {
  const _PantallaAcceso({this.existente, required this.hoy});
  final AccesoVenoso? existente;
  final DateTime hoy;

  @override
  State<_PantallaAcceso> createState() => _PantallaAccesoState();
}

class _PantallaAccesoState extends State<_PantallaAcceso> {
  late TipoAccesoVenoso _tipo = widget.existente?.tipo ?? TipoAccesoVenoso.cvpc;
  late final _calibre = TextEditingController(text: widget.existente?.calibre);
  late final _sitio = TextEditingController(text: widget.existente?.sitioAnatomico);
  late final _motivo = TextEditingController(text: widget.existente?.motivoRetiro);
  late DateTime _instalacion = widget.existente?.fechaInstalacion ?? DateTime.now();
  late DateTime? _mantenimiento = widget.existente?.fechaMantenimiento;
  late DateTime? _retiro = widget.existente?.fechaRetiro;
  late int? _maddox = widget.existente?.maddox;

  @override
  void dispose() {
    _calibre.dispose();
    _sitio.dispose();
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final a = AccesoVenoso(
      tipo: _tipo,
      calibre: _calibre.text.trim(),
      sitioAnatomico: _sitio.text.trim(),
      fechaInstalacion: _instalacion,
      fechaMantenimiento: _tipo.llevaMantenimiento ? _mantenimiento : null,
      fechaRetiro: _retiro,
      motivoRetiro: _motivo.text.trim(),
      maddox: _maddox,
    );
    if (!await revisarAntesDeGuardar(context, a.validar(widget.hoy))) return;
    if (mounted) Navigator.pop(context, a);
  }

  @override
  Widget build(BuildContext context) {
    final tramo = _maddox == null ? null : CatalogoEscalas.maddox.interpretar(_maddox!);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Acceso venoso'),
        actions: [TextButton(onPressed: _guardar, child: const Text('GUARDAR'))],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('34 · Tipo'),
        SegmentedButton<TipoAccesoVenoso>(
          segments: [
            for (final t in TipoAccesoVenoso.values)
              ButtonSegment(value: t, label: Text(t.siglas), tooltip: t.descripcion),
          ],
          selected: {_tipo},
          onSelectionChanged: (s) => setState(() => _tipo = s.first),
        ),
        Text(_tipo.descripcion, style: const TextStyle(fontSize: 12)),
        espacio,
        CampoNumero(controlador: _calibre, etiqueta: '35 · Calibre', sufijo: 'G'),
        espacio,
        CampoTexto(controlador: _sitio, etiqueta: '36 · Sitio anatómico'),
        Sugerencias(
            opciones: const ['Basílica', 'Cefálica', 'Radial', 'Subclavia', 'Yugular', 'Femoral'],
            controlador: _sitio),
        espacio,
        BotonFecha(etiqueta: '37 · Instalación', fecha: _instalacion, alCambiar: (d) => setState(() => _instalacion = d!)),
        espacio,
        if (_tipo.llevaMantenimiento)
          BotonFecha(
              etiqueta: '38 · Mantenimiento',
              fecha: _mantenimiento,
              borrable: true,
              alCambiar: (d) => setState(() => _mantenimiento = d))
        else
          const Text('38 · Mantenimiento: N/A (catéter periférico corto)'),
        espacio,
        Text('39 · Días catéter: ${Formulas.diasEntre(_instalacion, _retiro ?? widget.hoy)}'),
        const TituloRubro('Escala de flebitis Maddox', rubros: '42'),
        Wrap(spacing: 6, children: [
          for (var g = 0; g <= 5; g++)
            ChoiceChip(
              label: Text('$g'),
              selected: _maddox == g,
              onSelected: (_) => setState(() => _maddox = _maddox == g ? null : g),
            ),
        ]),
        if (tramo != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(tramo.texto,
                style: TextStyle(color: colorSemaforo(tramo.semaforo, Theme.of(context).colorScheme), fontWeight: FontWeight.bold)),
          ),
        if (_maddox != null)
          Text(CatalogoEscalas.maddox.items.first.opciones[_maddox!].texto, style: const TextStyle(fontSize: 12)),
        const TituloRubro('Retiro', rubros: '40-41'),
        BotonFecha(etiqueta: '40 · Fecha de retiro', fecha: _retiro, borrable: true, alCambiar: (d) => setState(() => _retiro = d)),
        if (_retiro != null) ...[
          espacio,
          CampoTexto(controlador: _motivo, etiqueta: '41 · Motivo de retiro'),
          Sugerencias(
              opciones: const ['Flebitis', 'Extravasación', 'Cambio de sitio anatómico', 'Tiempo de inserción', 'Alta'],
              controlador: _motivo),
        ],
      ]),
    );
  }
}

class _PantallaSonda extends StatefulWidget {
  const _PantallaSonda({this.existente});
  final SondaDrenaje? existente;

  @override
  State<_PantallaSonda> createState() => _PantallaSondaState();
}

class _PantallaSondaState extends State<_PantallaSonda> {
  late final _tipo = TextEditingController(text: widget.existente?.tipo);
  late final _motivo = TextEditingController(text: widget.existente?.motivoRetiro);
  late final _obs = TextEditingController(text: widget.existente?.observaciones);
  late DateTime _instalacion = widget.existente?.fechaInstalacion ?? DateTime.now();
  late DateTime? _mantenimiento = widget.existente?.fechaMantenimiento;
  late DateTime? _retiro = widget.existente?.fechaRetiro;

  @override
  void dispose() {
    _tipo.dispose();
    _motivo.dispose();
    _obs.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final s = SondaDrenaje(
      tipo: _tipo.text.trim(),
      fechaInstalacion: _instalacion,
      fechaMantenimiento: _mantenimiento,
      fechaRetiro: _retiro,
      motivoRetiro: _motivo.text.trim(),
      observaciones: _obs.text.trim(),
    );
    if (!await revisarAntesDeGuardar(context, s.validar())) return;
    if (mounted) Navigator.pop(context, s);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Sonda o drenaje'),
          actions: [TextButton(onPressed: _guardar, child: const Text('GUARDAR'))],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          CampoTexto(controlador: _tipo, etiqueta: '44 · Tipo de dispositivo'),
          Sugerencias(
              opciones: const ['Orogástrica', 'Nasogástrica', 'Vesical', 'Pleural', 'Penrose', 'Saratoga'],
              controlador: _tipo),
          espacio,
          BotonFecha(etiqueta: '45 · Instalación', fecha: _instalacion, alCambiar: (d) => setState(() => _instalacion = d!)),
          espacio,
          BotonFecha(
              etiqueta: '46 · Mantenimiento',
              fecha: _mantenimiento,
              borrable: true,
              alCambiar: (d) => setState(() => _mantenimiento = d)),
          espacio,
          BotonFecha(etiqueta: '47 · Retiro', fecha: _retiro, borrable: true, alCambiar: (d) => setState(() => _retiro = d)),
          if (_retiro != null) ...[
            espacio,
            CampoTexto(controlador: _motivo, etiqueta: '48 · Motivo del retiro'),
            Sugerencias(
                opciones: const ['Innecesario', 'Infección local', 'Disfuncional', 'Incidental'], controlador: _motivo),
          ],
          espacio,
          CampoTexto(controlador: _obs, etiqueta: '49 · Observaciones (aspecto del líquido)'),
          Sugerencias(
              opciones: const ['Hemático', 'Purulento', 'Seroso', 'Turbio', 'Hematuria'], controlador: _obs),
        ]),
      );
}
