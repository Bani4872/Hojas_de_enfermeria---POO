# Progreso del desarrollo

> Se actualiza después de cada paso. Si una sesión se corta, aquí está lo
> hecho y por dónde seguir.

## Sesión 2 (26 nov 2026): backend fiel a la Guía Operativa 39 (DM-5-9) ✅

Fuente: PDF oficial, 7.1.1 Instructivo de llenado de la Hoja de Registros
Clínicos de Enfermería Hospitalización (rubros 1 a 130).

- [x] Turnos, horario 8…7, tinta por rubro, formatos de impresión
- [x] Fórmulas con reglas de la guía (edad 6/12, días de estancia, días catéter)
- [x] Escalas con textos y puntos de corte de la guía
- [x] Modelo completo de la hoja por secciones (rubros 1-130)
- [x] Gráfica de signos vitales (posición de cada marca)
- [x] Validador antes de imprimir con número de rubro (RF-09)
- [x] Bitácora y bloqueo tras imprimir (RNF-06), borrado automático (RF-19)
- [x] Repositorio y transferencia por QR adaptados
- Pruebas: **62 pasando**, `dart analyze` sin problemas

## Siguiente sesión: app Flutter (Sprint 1)

1. `flutter create app` + dependencia por ruta a `hojas_core`
2. Repositorio drift + SQLCipher, cifrador AES-GCM
3. Pantallas por sección y pestañas por paciente (RF-02)
4. PDF con el formato DM-5-9 + impresión (RF-07, RF-08)

## Pendiente de confirmar con enfermería

Ver la sección "Pendiente de confirmar" en README.md.

## Sesión 1 (25 nov 2026)

Núcleo genérico inicial. Reemplazado en la sesión 2 por el modelo de la guía.

## Sesión 3 (27 nov 2026): frontend Flutter (en curso)

- [x] Backend: firmas viajan en PaqueteTransferencia (transferencia.dart) — 63 pruebas
- [x] app/: pubspec, tema por turno, rutas, estado Riverpod, BD SQLCipher, perfil, firmas por trazos
- [x] Pantallas: inicio (pestañas), hoja (menú secciones), ficha, perfil
- [x] Secciones: signos (+gráfica), valoraciones, dispositivos, piel, dieta, terapéutica, líquidos, plan
- [x] Revisión RF-09 + PDF DM-5-9 + impresión (una y en lote) + verificación en 2 pasos
- [x] Transferencia QR (enviar / recibir) con AES-GCM y firmas
- [ ] Primer `flutter run` en su computadora (aquí no se puede compilar Flutter)
- [ ] Documento guía
