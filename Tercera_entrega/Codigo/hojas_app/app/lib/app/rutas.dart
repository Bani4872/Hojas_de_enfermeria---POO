import 'package:go_router/go_router.dart';

import '../ui/hoja/pantalla_hoja.dart';
import '../ui/hoja/secciones.dart';
import '../ui/impresion/pantalla_revision.dart';
import '../ui/inicio/pantalla_inicio.dart';
import '../ui/perfil/pantalla_perfil.dart';
import '../ui/secciones/pantalla_ficha.dart';
import '../ui/transferencia/pantalla_enviar.dart';
import '../ui/transferencia/pantalla_recibir.dart';

/// Rutas de la app:
///
/// ```
/// /                         camas del enfermero (pestañas por paciente)
/// /perfil                   datos y firma del enfermero
/// /nueva                    registrar paciente (ficha de identificación)
/// /hoja/:id                 menú de secciones de la hoja
/// /hoja/:id/seccion/:nombre una sección del formato
/// /hoja/:id/revision        aviso de faltantes, vista previa e impresión
/// /enviar  /recibir         transferencia por QR al cambio de turno
/// ```
final rutas = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, __) => const PantallaInicio()),
    GoRoute(path: '/perfil', builder: (_, __) => const PantallaPerfil()),
    GoRoute(path: '/nueva', builder: (_, __) => const PantallaFicha(hojaId: null)),
    GoRoute(
      path: '/hoja/:id',
      builder: (_, s) => PantallaHoja(hojaId: s.pathParameters['id']!),
      routes: [
        GoRoute(
          path: 'seccion/:nombre',
          builder: (_, s) => pantallaDeSeccion(
            Seccion.values.byName(s.pathParameters['nombre']!),
            s.pathParameters['id']!,
          ),
        ),
        GoRoute(
          path: 'revision',
          builder: (_, s) => PantallaRevision(hojaId: s.pathParameters['id']!),
        ),
      ],
    ),
    GoRoute(path: '/enviar', builder: (_, __) => const PantallaEnviar()),
    GoRoute(path: '/recibir', builder: (_, __) => const PantallaRecibir()),
  ],
);
