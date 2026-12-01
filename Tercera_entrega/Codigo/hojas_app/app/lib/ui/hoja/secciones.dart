import 'package:flutter/material.dart';
import 'package:hojas_core/hojas_core.dart';

import '../secciones/pantalla_dieta.dart';
import '../secciones/pantalla_dispositivos.dart';
import '../secciones/pantalla_ficha.dart';
import '../secciones/pantalla_liquidos.dart';
import '../secciones/pantalla_piel.dart';
import '../secciones/pantalla_plan.dart';
import '../secciones/pantalla_signos.dart';
import '../secciones/pantalla_terapeutica.dart';
import '../secciones/pantalla_valoraciones.dart';

/// Las secciones de la hoja DM-5-9, en el orden del formato, con los rubros
/// de la Guía 39 que cubre cada una.
enum Seccion {
  ficha('Ficha de identificación', 'Datos del paciente y somatometría', 1, 18, Icons.badge),
  signos('Signos vitales', 'Gráfica, TA, FC, FR, PVC, SpO2, glucemia, conciencia', 19, 28,
      Icons.monitor_heart),
  valoraciones('Glasgow, dolor y caídas', 'Glasgow, EVA y Downton', 29, 33, Icons.psychology),
  dispositivos('Accesos venosos y sondas', 'Catéteres, Maddox, sondas y drenajes', 34, 49,
      Icons.vaccines),
  piel('Piel y cuidados', 'Daño tisular, oxígeno, evacuación, ostomías, higiene, Braden, prevención',
      50, 62, Icons.healing),
  dieta('Tiempo fuera y dieta', 'Lista de verificación y alimentación', 63, 64, Icons.restaurant),
  terapeutica('Medicamentos y soluciones', 'Medicamentos, NPT, transfusiones y soluciones', 65, 104,
      Icons.medication),
  liquidos('Control de líquidos', 'Ingresos, egresos y balance', 105, 122, Icons.water_drop),
  plan('Plan de cuidados y firmas', 'NANDA, intervenciones, educación, alta y firmas', 123, 130,
      Icons.assignment_turned_in);

  const Seccion(this.titulo, this.descripcion, this.primerRubro, this.ultimoRubro, this.icono);
  final String titulo;
  final String descripcion;
  final int primerRubro;
  final int ultimoRubro;
  final IconData icono;

  String get rubros => '$primerRubro-$ultimoRubro';

  bool contiene(int? rubro) => rubro != null && rubro >= primerRubro && rubro <= ultimoRubro;

  List<Hallazgo> de(List<Hallazgo> todos) => [for (final h in todos) if (contiene(h.rubro)) h];
}

/// Pantalla de cada sección.
Widget pantallaDeSeccion(Seccion s, String hojaId) => switch (s) {
      Seccion.ficha => PantallaFicha(hojaId: hojaId),
      Seccion.signos => PantallaSignos(hojaId: hojaId),
      Seccion.valoraciones => PantallaValoraciones(hojaId: hojaId),
      Seccion.dispositivos => PantallaDispositivos(hojaId: hojaId),
      Seccion.piel => PantallaPiel(hojaId: hojaId),
      Seccion.dieta => PantallaDieta(hojaId: hojaId),
      Seccion.terapeutica => PantallaTerapeutica(hojaId: hojaId),
      Seccion.liquidos => PantallaLiquidos(hojaId: hojaId),
      Seccion.plan => PantallaPlan(hojaId: hojaId),
    };
