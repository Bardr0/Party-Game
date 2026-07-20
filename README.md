# party_card_game

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## CI/CD

Este repositorio usa GitHub Actions con dos workflows, ambos fijados a **Flutter 3.32.8 (canal stable)** — no usan `latest`, para que las builds sean reproducibles y no se rompan por un cambio de versión ajeno al proyecto.

### `ci.yml` — Integración continua

- **Se dispara:** en cada Pull Request cuyo destino sea `develop` o `main`. No corre en push directo a una rama ni en otros PRs.
- **Qué corre:** `flutter pub get` → `flutter analyze` → `flutter test`.
- **Qué significa que falle:**
  - Falla en `flutter pub get` → hay un problema de dependencias en `pubspec.yaml`/`pubspec.lock` (versión inexistente, conflicto de constraints). El PR no se puede evaluar hasta resolverlo.
  - Falla en `flutter analyze` → hay errores o warnings del analizador estático (lints de `analysis_options.yaml`, errores de tipos, imports rotos). Hay que corregir el código señalado antes de mergear.
  - Falla en `flutter test` → algún test (por ahora, `test/widget_test.dart`) no pasa; el cambio propuesto rompe un comportamiento esperado.
  - En cualquiera de los tres casos, GitHub marca el check del PR en rojo y **no se debe mergear** hasta que quede en verde — es la señal de que la rama `develop`/`main` se mantiene siempre en estado compilable y verificado.

### `release.yml` — Build de release

- **Se dispara:** solo al hacer push de un tag con formato `v*.*.*` (ej. `v1.0.0`, `v1.2.3`), acorde al versionado descrito en [VERSIONING.md](VERSIONING.md). No corre en PRs ni en pushes normales a ramas.
  ```
  git tag v1.0.0
  git push origin v1.0.0
  ```
- **Qué corre:** `flutter pub get` y `flutter build appbundle --release`, y sube el `.aab` resultante como *build artifact* de GitHub Actions (pestaña "Actions" → la ejecución del workflow → "Artifacts"), descargable por 30 días.
- **Qué significa que falle:** el código en ese tag no compila en modo release para Android (falta de dependencias nativas, error de Gradle, etc.). El tag ya quedó creado en git, pero **no genera un artefacto usable** — hay que corregir el problema y publicar un tag nuevo (no se debe reescribir un tag ya empujado).
- **Importante:** este workflow **todavía no publica en Play Store** y el `.aab` generado está firmado con las claves de debug (no hay `signingConfig` de producción configurado en `android/app/build.gradle.kts` todavía), así que **no es apto para subir a la store tal cual** — solo confirma que la build de release compila. La firma real y la publicación se resolverán en una fase posterior.
