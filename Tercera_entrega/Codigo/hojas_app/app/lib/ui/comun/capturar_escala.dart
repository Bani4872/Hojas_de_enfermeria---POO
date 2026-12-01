import 'package:flutter/material.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';

/// Pantalla genérica para cualquier escala del catálogo (Glasgow, Downton,
/// Braden...). Cada opción es un botón con su puntaje (RF-04: sin texto
/// libre). El total y su interpretación se ven en vivo.
Future<RegistroEscala?> capturarEscala(
  BuildContext context,
  DefinicionEscala escala,
  Turno turno, {
  RegistroEscala? existente,
}) =>
    Navigator.of(context).push<RegistroEscala>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PantallaEscala(escala: escala, turno: turno, existente: existente),
    ));

class _PantallaEscala extends StatefulWidget {
  const _PantallaEscala({required this.escala, required this.turno, this.existente});
  final DefinicionEscala escala;
  final Turno turno;
  final RegistroEscala? existente;

  @override
  State<_PantallaEscala> createState() => _PantallaEscalaState();
}

class _PantallaEscalaState extends State<_PantallaEscala> {
  // Se trabaja sobre una copia: si el usuario cancela, no cambia nada.
  late final RegistroEscala _r = RegistroEscala(
    escala: widget.escala,
    hora: widget.existente?.hora ?? DateTime.now(),
    turno: widget.turno,
    selecciones: {
      for (final e in (widget.existente?.selecciones ?? const <String, List<int>>{}).entries)
        e.key: [...e.value]
    },
  );

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final tramo = _r.interpretacion;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.escala.nombre),
        actions: [
          TextButton(
            onPressed: _r.completa ? () => Navigator.pop(context, _r) : null,
            child: const Text('GUARDAR'),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
        for (final item in widget.escala.items) ...[
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              item.multiple ? '${item.titulo} (puede marcar varias)' : item.titulo,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, o) in item.opciones.indexed)
              FilterChip(
                label: Text('${o.texto}  ·  ${o.puntos}'),
                selected: _r.selecciones[item.id]?.contains(i) ?? false,
                showCheckmark: item.multiple,
                onSelected: (_) => setState(() => _r.seleccionar(item.id, i)),
              ),
          ]),
        ],
      ]),
      bottomSheet: Material(
        elevation: 8,
        color: tramo == null ? esquema.surfaceContainerHighest : colorSemaforo(tramo.semaforo, esquema),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Text('${_r.puntaje}',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: tramo?.semaforo == null ? null : Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  tramo == null
                      ? 'Faltan: ${_r.pendientes.map((i) => i.titulo).join(', ')}'
                      : '${tramo.texto}${tramo.letra == null ? '' : ' (${tramo.letra})'}',
                  style: TextStyle(color: tramo?.semaforo == null ? null : Colors.white, fontSize: 16),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta pequeña que resume un registro de escala.
class ResumenEscala extends StatelessWidget {
  const ResumenEscala(this.registro, {super.key, this.alTocar, this.texto});
  final RegistroEscala registro;
  final VoidCallback? alTocar;

  /// Texto a mostrar en lugar del puntaje (ej. Downton "2 M").
  final String? texto;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final t = registro.interpretacion;
    final h = registro.hora;
    return Card(
      child: ListTile(
        onTap: alTocar,
        leading: CircleAvatar(
          backgroundColor: colorSemaforo(t?.semaforo, esquema),
          foregroundColor: Colors.white,
          child: Text('${registro.puntaje}'),
        ),
        title: Text(texto ?? t?.texto ?? 'Sin terminar'),
        subtitle: Text('${registro.turno.abreviatura} · ${Formato.hora(h)}'),
        trailing: alTocar == null ? null : const Icon(Icons.edit),
      ),
    );
  }
}
