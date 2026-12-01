import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../datos/almacenamiento.dart';
import '../../datos/perfil.dart';
import '../../estado/proveedores.dart';
import '../comun/campos.dart';
import '../comun/firma.dart';
import '../comun/utilidades.dart';

/// Datos del enfermero y su firma (RF-10). Se capturan una vez; después
/// basta un toque para firmar (RF-11).
class PantallaPerfil extends ConsumerStatefulWidget {
  const PantallaPerfil({super.key});

  @override
  ConsumerState<PantallaPerfil> createState() => _PantallaPerfilState();
}

class _PantallaPerfilState extends ConsumerState<PantallaPerfil> {
  late final Perfil? _actual = ref.read(perfilProvider);
  late final _nombre = TextEditingController(text: _actual?.nombre);
  late final _cedula = TextEditingController(text: _actual?.cedula);
  late final _categoria = TextEditingController(text: _actual?.categoria);
  TrazosFirma? _nueva;

  @override
  void dispose() {
    _nombre.dispose();
    _cedula.dispose();
    _categoria.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_nombre.text.trim().isEmpty || _cedula.text.trim().isEmpty) {
      avisar(context, 'Nombre y cédula profesional son obligatorios (rubro 130)');
      return;
    }
    if (_nueva == null && _actual == null) {
      avisar(context, 'Firme en el recuadro');
      return;
    }
    var firmaId = _actual?.firmaId;
    if (_nueva != null) {
      firmaId = 'perfil-${idAleatorio()}';
      await ref.read(firmasProvider).guardarFirma(firmaId, _nueva!.aJson());
    }
    await ref.read(perfilProvider.notifier).guardar(Perfil(
          nombre: _nombre.text.trim(),
          cedula: _cedula.text.trim(),
          categoria: _categoria.text.trim(),
          firmaId: firmaId!,
        ));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mi perfil y firma')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          CampoTexto(controlador: _nombre, etiqueta: 'Nombre completo'),
          espacio,
          CampoTexto(controlador: _cedula, etiqueta: 'Cédula profesional'),
          espacio,
          CampoTexto(controlador: _categoria, etiqueta: 'Categoría (ej. Enfermera General)'),
          const TituloRubro('Firma', rubros: '130'),
          if (_actual != null) ...[
            const Text('Firma actual:'),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: VerFirmaPorId(_actual!.firmaId),
            ),
            const Text('Para cambiarla, firme de nuevo:'),
            espacio,
          ],
          PanelFirma(alCambiar: (t) => _nueva = t),
          espacio,
          FilledButton(onPressed: _guardar, child: const Text('Guardar')),
          espacio,
          const Text(
            'La firma se guarda cifrada en este teléfono. En la hoja impresa se dibuja '
            'con el color de tinta del turno.',
            style: TextStyle(fontSize: 12),
          ),
        ]),
      );
}

/// Muestra una firma guardada a partir de su id.
class VerFirmaPorId extends ConsumerWidget {
  const VerFirmaPorId(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<String?>(
        future: ref.read(firmasProvider).firma(id),
        builder: (_, s) => s.data == null
            ? const Text('-')
            : Align(alignment: Alignment.centerLeft, child: DibujoFirma(TrazosFirma.desdeJson(s.data!), alto: 70)),
      );
}
