# Versionado

El campo `version` en [`pubspec.yaml`](pubspec.yaml) es la **única fuente de verdad** de la versión de la app. Formato:

```
MAJOR.MINOR.PATCH+BUILD
```

Ejemplo actual: `1.0.0+1` → versión `1.0.0`, build `1`.

Este documento define el criterio para subir cada parte. **No se automatiza**: cada release, quien publica decide y edita `pubspec.yaml` a mano según estas reglas.

## MAJOR (`1.x.x` → `2.x.x`)

Sube cuando hay un cambio grande e incompatible con lo anterior desde la perspectiva del usuario o del sistema: rediseño mayor de la experiencia, cambio de arquitectura que invalida datos guardados de versiones previas sin migración, o un salto que el equipo quiere marcar como "nueva era" del producto.

Ejemplos en este proyecto:
- La migración completa de persistencia local (`shared_preferences`) a backend con Supabase, si cambia de forma incompatible cómo se guardan/leen colecciones y partidas.
- Un cambio de modelo de datos que ya no puede migrarse automáticamente desde el estado guardado en `shared_preferences` (a diferencia de las migraciones silenciosas que hoy maneja `_bootstrap()` en `game_shell.dart`).

## MINOR (`1.0.x` → `1.1.x`)

Sube cuando se agrega funcionalidad nueva, compatible con lo anterior (el usuario no pierde nada, solo gana capacidades). Se resetea `PATCH` a `0`.

Ejemplos en este proyecto:
- Agregar sincronización de colecciones entre dispositivos vía Supabase.
- Implementar la vista de colecciones "Instaladas" (hoy placeholder en `collections_screen.dart`).
- Agregar un nuevo modo de juego además de normal/break.

## PATCH (`1.0.0` → `1.0.1`)

Sube para bugfixes o ajustes menores que no agregan funcionalidad ni la quitan. Compatible siempre.

Ejemplos en este proyecto:
- Corregir que la carta de anulación de una regla se pierda al borrarla manualmente.
- Ajustar el umbral de long-press en `collections_screen.dart` porque se siente muy lento/rápido.
- Corrección de texto o de un color de la paleta en `theme.dart`.

## BUILD (`+N`)

Es un contador **independiente de MAJOR.MINOR.PATCH**, y su regla es la más importante de recordar:

> **El número de BUILD debe subir en TODO release que se publique (Play Store / App Store / distribución interna), aunque MAJOR.MINOR.PATCH no cambie.**

Por qué: Android (`versionCode`) y iOS (`CFBundleVersion`) exigen que cada subida a la store tenga un número de build **estrictamente mayor** al anterior — la store rechaza un binario con el mismo build number aunque el `version name` visible sea idéntico. Esto ocurre típicamente cuando se sube una build de prueba, un fix urgente de firma/config, o una re-subida sin cambios de producto.

Ejemplo: si `1.2.0+7` se rechaza en revisión y hay que volver a subir sin cambios de código, la siguiente subida es `1.2.0+8`, no `1.2.0+7` otra vez.

## Resumen rápido

| Cambio | Qué sube | Ejemplo |
|---|---|---|
| Breaking / rediseño mayor / incompatibilidad de datos | MAJOR (resetea MINOR y PATCH a 0) | `1.4.2` → `2.0.0` |
| Nueva funcionalidad compatible | MINOR (resetea PATCH a 0) | `1.4.2` → `1.5.0` |
| Bugfix / ajuste menor | PATCH | `1.4.2` → `1.4.3` |
| Cualquier subida a una store, tenga o no cambios de MAJOR.MINOR.PATCH | BUILD, siempre | `1.4.2+15` → `1.4.2+16` |

## Cómo se propaga (no requiere sincronizar nada a mano)

Flutter deriva automáticamente la versión nativa desde `pubspec.yaml` en cada build, así que **no hay que tocar Android/iOS por separado**:

- **Android** (`android/app/build.gradle.kts`): `versionName = flutter.versionName` (← MAJOR.MINOR.PATCH), `versionCode = flutter.versionCode` (← BUILD).
- **iOS** (`ios/Runner.xcodeproj/project.pbxproj`, target `Runner`): `CURRENT_PROJECT_VERSION = "$(FLUTTER_BUILD_NUMBER)"` (← BUILD); `MARKETING_VERSION` se resuelve igual vía `FLUTTER_BUILD_NAME` (← MAJOR.MINOR.PATCH).

Nota aparte (no requiere acción): el target `RunnerTests` en `project.pbxproj` tiene `MARKETING_VERSION = 1.0` y `CURRENT_PROJECT_VERSION = 1` **hardcodeados**, pero es el bundle de tests unitarios de Xcode, no la app — no se muestra al usuario ni se publica, así que no necesita mantenerse sincronizado con `pubspec.yaml`.

## Referencias hardcodeadas a la versión en la UI

Se revisó todo `lib/` (pantallas, widgets, modelos) buscando algo tipo pantalla "Acerca de", texto `v1.0.0`, o uso de `package_info_plus`/similares. **No existe ninguna pantalla de "Acerca de" ni texto que muestre la versión de la app en la UI actual** — no hay nada que sincronizar hoy.

Si en el futuro se agrega una pantalla así, debe leer la versión dinámicamente (por ejemplo con el paquete `package_info_plus`, que expone `packageInfo.version` y `packageInfo.buildNumber` en tiempo de ejecución) en lugar de escribir el número a mano, para que nunca se desincronice de `pubspec.yaml`.
