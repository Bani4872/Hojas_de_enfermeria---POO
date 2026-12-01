import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../../app/tema.dart';
import '../../estado/acciones.dart';
import '../../estado/proveedores.dart';
import '../comun/selector_turno.dart';
import '../comun/utilidades.dart';
import '../hoja/secciones.dart';
import 'esqueleto.dart';
import 'pantalla_terapeutica.dart' show pedirNumero;

/// Control de líquidos (rubros 105-122): tabla por hora como en el formato.
class PantallaLiquidos extends ConsumerStatefulWidget {
  const PantallaLiquidos({super.key, required this.hojaId});
  final String hojaId;

  @override
  ConsumerState<PantallaLiquidos> createState() => _PantallaLiquidosState();
}

class _PantallaLiquidosState extends ConsumerState<PantallaLiquidos> {
  Turno _turno = turnoActual();

  Future<void> _celda(HojaHospitalizacion hoja, int col, ConceptoLiquido c) async {
    final actual = hoja.liquidos.celda(col, c);
    final v = await pedirNumero(context, '${c.nombre} · ${col}h', sufijo: 'ml', inicial: actual == 0 ? null : actual,
        ayuda: 'Deje vacío o 0 para borrar');
    if (v == null || !mounted) return;
    await editarHoja(context, ref, hoja, '${c.nombre} columna $col',
        (h) => h.liquidos.corregir(col, c, v == 0 ? null : v));
  }

  Future<void> _perdidas(HojaHospitalizacion hoja) async {
    final peso = hoja.ficha.pesoKg;
    if (peso == null) {
      avisar(context, 'Registre el peso en la ficha (rubro 13)');
      return;
    }
    final factor = await pedirNumero(context, 'Factor de pérdidas insensibles',
        sufijo: 'ml/kg/h', inicial: 0.5, ayuda: 'Adulto: 0.5 ml/kg/h (confirme el de su servicio)');
    if (factor == null || factor <= 0 || !mounted) return;
    final mlHora = Formulas.perdidasInsensiblesPorHora(pesoKg: peso, mlKgHora: factor);
    await editarHoja(context, ref, hoja, 'Pérdidas insensibles ${_turno.abreviatura}',
        (h) => h.liquidos.calcularPerdidasInsensibles(_turno, horario, mlHora));
  }

  @override
  Widget build(BuildContext context) => EsqueletoSeccion(
        hojaId: widget.hojaId,
        seccion: Seccion.liquidos,
        cuerpo: (hoja) {
          final l = hoja.liquidos;
          final columnas = horario.columnasDe(_turno);
          final totales = l.totalesPorConcepto(_turno, horario);
          final turno = l.turno(_turno, horario);
          final dia = l.total24h(horario);
          final color = colorDe(_turno.tinta);
          final estilo = Theme.of(context).textTheme;
          return ListView(padding: const EdgeInsets.all(12), children: [
            Center(child: SelectorTurno(turno: _turno, alCambiar: (t) => setState(() => _turno = t))),
            const TituloRubro('Toque una celda para capturar ml', rubros: '105-117'),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 14,
                headingRowHeight: 48,
                dataRowMinHeight: 40,
                dataRowMaxHeight: 44,
                columns: [
                  const DataColumn(label: Text('Hora')),
                  for (final c in ConceptoLiquido.values)
                    DataColumn(
                      numeric: true,
                      label: Text(c.nombre.replaceAll(' ', '\n'),
                          style: TextStyle(
                              fontSize: 11, color: c.esIngreso ? null : Theme.of(context).colorScheme.tertiary)),
                    ),
                ],
                rows: [
                  for (final col in columnas)
                    DataRow(cells: [
                      DataCell(Text('${col.toString().padLeft(2, '0')}:00')),
                      for (final c in ConceptoLiquido.values)
                        DataCell(
                          Text(l.celda(col, c) == 0 ? '' : num2(l.celda(col, c)), style: TextStyle(color: color)),
                          onTap: hoja.estado == EstadoHoja.abierta ? () => _celda(hoja, col, c) : null,
                        ),
                    ]),
                  DataRow(
                    color: WidgetStatePropertyAll(Theme.of(context).colorScheme.surfaceContainerHighest),
                    cells: [
                      const DataCell(Text('Total', style: TextStyle(fontWeight: FontWeight.bold))),
                      for (final c in ConceptoLiquido.values)
                        DataCell(Text(num2(totales[c]), style: TextStyle(color: color, fontWeight: FontWeight.bold))),
                    ],
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _perdidas(hoja),
                icon: const Icon(Icons.calculate),
                label: Text('Calcular pérdidas insensibles del ${_turno.abreviatura} (115)'),
              ),
            ),
            const TituloRubro('Totales del turno', rubros: '118-119'),
            Card(
              child: ListTile(
                title: Text('Ingresos ${num2(turno.ingresos)} ml · Egresos ${num2(turno.egresos)} ml'),
                trailing: Text(turno.textoBalance, style: estilo.titleLarge?.copyWith(color: color)),
              ),
            ),
            const TituloRubro('Balance de 24 horas (lo cierra el turno nocturno)', rubros: '120-122'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  for (final t in Turno.values)
                    Row(children: [
                      EtiquetaTurno(t),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Ing ${num2(l.turno(t, horario).ingresos)} · Egr ${num2(l.turno(t, horario).egresos)}'),
                      ),
                      Text(l.turno(t, horario).textoBalance),
                    ]),
                  const Divider(),
                  Row(children: [
                    Expanded(child: Text('Ingreso 24 h: ${num2(dia.ingresos)} ml\nEgreso 24 h: ${num2(dia.egresos)} ml')),
                    Text(dia.textoBalance,
                        style: estilo.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold, color: dia.balance >= 0 ? null : Theme.of(context).colorScheme.error)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 32),
          ]);
        },
      );
}
