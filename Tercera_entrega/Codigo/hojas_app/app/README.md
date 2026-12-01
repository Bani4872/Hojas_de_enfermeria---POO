# App Flutter – Hojas de Enfermería (DM-5-9)

Interfaz de la app. Toda la lógica clínica está en `../packages/hojas_core`.

## Primera vez (en su computadora)

Requisitos: Flutter 3.27 o superior (`flutter --version`). Para iPhone hace
falta una Mac con Xcode.

```bash
cd app

# 1. Generar las carpetas android/ e ios/ (no toca lib/)
flutter create . --platforms=android,ios --org mx.uady.hojas --project-name hojas_enfermeria

# 2. Descargar paquetes
flutter pub get

# 3. Correr en un celular conectado o emulador
flutter run
```

### Ajustes de plataforma (una sola vez)

**Android**: en `android/app/build.gradle.kts` (o `build.gradle`), dentro de
`defaultConfig`, poner:

```kotlin
minSdk = 23   // lo piden flutter_secure_storage y SQLCipher
```

**iOS**: en `ios/Runner/Info.plist`, dentro de `<dict>`, agregar el permiso
de cámara (para escanear los QR):

```xml
<key>NSCameraUsageDescription</key>
<string>Se usa la cámara para recibir las hojas del turno anterior por código QR.</string>
```

Si `pod install` se queja de la versión de iOS, en `ios/Podfile` poner
`platform :ios, '15.5'`.

### Si algo no compila

El código se escribió sin poder compilar Flutter en el entorno donde se
hizo. Si `flutter pub get` o `flutter run` marcan errores:

1. Prueben `flutter pub upgrade --major-versions`.
2. Copien el error completo y pásenlo para corregirlo.

## Pruebas

```bash
flutter test                                  # pruebas de la app
cd ../packages/hojas_core && dart test        # 63 pruebas del backend
```
