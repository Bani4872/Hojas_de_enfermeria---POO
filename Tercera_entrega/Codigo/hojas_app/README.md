# Hojas de Enfermería Digitales

```
hojas_app/
├── app/                  ← frontend Flutter (ver app/README.md para correrlo)
└── packages/hojas_core/  ← backend: modelos, cálculos y reglas de la guía
```

---

# Núcleo (backend)

Backend de la app para la **Hoja de Registros Clínicos de Enfermería
Hospitalización (DM-5-9 1/1/1)** de la **Guía Operativa 39 del ISSSTE**
(apartado 7.1.1, rubros 1 a 130).

Es Dart puro, sin Flutter: se prueba en segundos y la app solo dibuja y
llama a estas clases.

```bash
cd packages/hojas_core
dart pub get
dart test        # 63 pruebas
```

## Estructura

```
packages/hojas_core/lib/src/
├── comun/            turnos, horario 8…7, tinta, formatos de impresión, JSON
├── calculos/         IMC, edad "6/12", días de estancia, días catéter, ml/h, PI
├── escalas/          Glasgow, EVA, Downton, Braden, Maddox, Bristol (de la guía)
├── hospitalizacion/  la hoja DM-5-9 por secciones (ver tabla)
├── repositorio/      interfaz de almacenamiento + borrado automático (RF-19)
└── transferencia/    lotes de 1-10 hojas → QR comprimidos y verificados
```

## Rubro de la guía → clase

| Rubros | Sección del formato | Clase |
|---|---|---|
| 1-18 | Ficha de identificación y somatometría | `FichaIdentificacion` |
| 19-27 | Gráfica y renglones de signos vitales | `SignosVitales`, `TomaSignosVitales`, `EscalaGrafica` |
| 28 | Estado de conciencia | `SignosVitales.conciencia` |
| 29 | Glasgow | `Valoraciones.glasgow` |
| 30-32 | Dolor EVA (inicial, localización, final) | `ValoracionDolor` |
| 33 | Riesgo de caídas Downton ("2 M") | `Valoraciones.downton` |
| 34-43 | Accesos venosos + Maddox | `AccesoVenoso` |
| 44-49 | Sondas y drenajes | `SondaDrenaje` |
| 50-52 | Piel / daño tisular / cuidados | `PielYCuidados` (`MarcaDanoTisular`) |
| 53 | Oxígeno | `RegistroOxigeno` |
| 54-56 | Evacuación (Bristol) | `Evacuacion` |
| 57-58 | Ostomías | `PielYCuidados.ostomias` |
| 59 | Medidas higiénicas | `PielYCuidados.higiene` |
| 60-61 | Braden, medidas UPP, cambios posturales | `PielYCuidados.braden` / `medidasUpp` |
| 62 | Medidas preventivas de caídas | `PielYCuidados.medidasCaidas` |
| 63 | Tiempo fuera | `TiempoFuera` |
| 64 | Dieta | `Dieta`, `ConsumoAlimento` |
| 65-70 | Medicamentos + doble verificación | `Medicamento` |
| 71-80 | NPT / NPP / aminoácidos | `NutricionParenteral` |
| 81-93 | Transfusión de hemocomponentes | `Transfusion` |
| 94-104 | Soluciones parenterales + FXP | `SolucionParenteral` |
| 105-122 | Control de líquidos y balance | `ControlLiquidos` |
| 123-130 | Plan de cuidados, educación, alta, firmas | `PlanCuidados` |
| todo | La hoja completa | `HojaHospitalizacion` |
| RF-09 | Aviso antes de imprimir (con número de rubro) | `ValidadorImpresion` |

## Reglas de la guía que ya hace el código

- **Tinta** (RF-17): ficha en azul, alergias en rojo, TA en azul y
  temperatura en rojo en la gráfica, todo lo demás con el color del turno
  (TM azul, TV verde, TN rojo). Ver `HojaHospitalizacion.tintaDeRubro`.
- **Casillas vacías con guion** (instrucción 3): `Formato.celda`.
- **Edad** en años o `meses/12`; **días de estancia** con la regla de las
  7:00; **días catéter** con el ejemplo de la guía (10/11 → 13/11 = 3).
- **Gráfica**: posición de cada marca según la escala impresa de TA
  (240-30) y temperatura (41-35, que no es lineal), con flecha hacia abajo
  para la sistólica, hacia arriba para la diastólica y punto para la
  temperatura.
- **Vías** (rubro 67): solo las abreviaturas de la guía; para las demás se
  pide la palabra completa.
- **Horario de medicamentos** (`8 – 16 – 24`), horas ministradas y doble
  verificación por turno.
- **NPT y hemocomponentes**: recibida − ministrada = entregada, y lo que
  entrega un turno es lo que recibe el siguiente.
- **Transfusión**: compatibilidad ABO/Rh como segunda barrera.
- **Soluciones**: ml/h, hora de término y FXP calculados.
- **Balance** con signo (`+250` / `-120`), por turno y de 24 h.
- **Rastreabilidad** (NOM-004): todo cambio pasa por `editar()`, que
  registra autor y hora en la bitácora; una hoja impresa ya no se modifica.

## Diferencias entre el `.md` y el PDF oficial

El `.md` "Guía completa de llenado" **no coincide** con el PDF. Se siguió
el PDF:

| Tema | `.md` | PDF oficial (lo que usa el código) |
|---|---|---|
| Género | M / F | **H / M / O** |
| Expediente | RFC + homoclave | **4 letras + 6 dígitos + /tipo** (RIJP650928/2) |
| Edad < 1 año | meses o días | **`6/12`** |
| Sin alergias | "Negadas" / "Se desconoce" | **"Ninguno" / "Desconoce"** |
| Talla | cm | **metros** (1.60 m) |
| Gráfica | temperatura azul, FC roja | **TA con flechas azules, temperatura punto rojo**; la FC va en número |
| Downton | bajo 0-2, alto ≥ 3 | **bajo 0, medio 1-2 (M, amarillo), alto > 2** |
| Braden | alto ≤ 12, moderado 13-14, bajo 15-18 | **alto < 13, moderado 13-18, bajo > 19** |
| Días de estancia | días acumulados | **regla de las 7:00** (día 1 o día 0) |
| Contenido | no menciona llenado capilar, estado de conciencia, tiempo fuera, NPT, FXP… | todos incluidos |

## Pendiente de confirmar con enfermería

1. **Braden 19 exacto**: la guía dice "bajo > 19" y deja el 19 sin
   clasificar; se tomó como bajo.
2. **Límites de turno**: se usaron 7-14, 14-21 y 21-7 (configurables en
   `HorarioJornada`).
3. **Tinta de comida y cena**: se asignaron al vespertino.
4. **PVC**: el formato dice "mmH2O" pero el instructivo dice "centímetros de
   agua"; se usó cmH2O.
5. **Rangos de signos vitales**: la guía no los da; son de referencia
   general (`RangosSignosVitales`).
6. **Glasgow y Bristol**: la guía da la tabla pero no la interpretación; se
   usó la habitual.

## Siguiente paso: la app Flutter

1. `flutter create app` y agregar `hojas_core` como dependencia por ruta.
2. `RepositorioHojas` con drift + SQLCipher (RNF-07) y `Cifrador` con
   AES-GCM del paquete `cryptography` (RNF-04).
3. Pantallas por sección (las clases ya están separadas igual que el formato).
4. PDF con el paquete `pdf`: dibujar el formato y llenar cada casilla con
   `Formato.celda` y la tinta de `tintaDeRubro`; la gráfica con
   `EscalaGrafica.marcas`.
