import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Campo numérico con teclado numérico (menos errores de dedo).
class CampoNumero extends StatelessWidget {
  const CampoNumero({
    super.key,
    required this.controlador,
    required this.etiqueta,
    this.sufijo,
    this.decimal = false,
    this.ayuda,
    this.alCambiar,
  });

  final TextEditingController controlador;
  final String etiqueta;
  final String? sufijo;
  final bool decimal;
  final String? ayuda;
  final ValueChanged<String>? alCambiar;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controlador,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal, signed: false),
        inputFormatters: [
          FilteringTextInputFormatter.allow(decimal ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]')),
        ],
        decoration: InputDecoration(labelText: etiqueta, suffixText: sufijo, helperText: ayuda),
        onChanged: alCambiar,
      );
}

/// Campo de texto de una o varias líneas.
class CampoTexto extends StatelessWidget {
  const CampoTexto({
    super.key,
    required this.controlador,
    required this.etiqueta,
    this.lineas = 1,
    this.ayuda,
    this.mayusculas = false,
  });

  final TextEditingController controlador;
  final String etiqueta;
  final int lineas;
  final String? ayuda;
  final bool mayusculas;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controlador,
        minLines: lineas,
        maxLines: lineas == 1 ? 1 : lineas + 4,
        textCapitalization: mayusculas ? TextCapitalization.characters : TextCapitalization.sentences,
        decoration: InputDecoration(labelText: etiqueta, helperText: ayuda, alignLabelWithHint: lineas > 1),
      );
}

/// Separación vertical estándar entre campos.
const espacio = SizedBox(height: 12);
