# Estrategia de ramas y commits

Este documento resume cómo se organiza el trabajo en este repositorio: qué rama usar para cada tipo de cambio y cómo escribir los mensajes de commit.

## Ramas

- **`main`** — Rama de producción. Siempre debe reflejar el estado estable y desplegable de la app. Nunca se commitea directamente aquí: solo se actualiza fusionando `release/*` (o `hotfix/*` si hay que corregir algo urgente ya en producción).
- **`develop`** — Rama de integración. Es donde confluyen todas las `feature/*` terminadas antes de agruparlas en una versión. Debe compilar y pasar los tests en todo momento, pero puede contener funcionalidad todavía no publicada (por ejemplo, el refactor a backend Supabase mientras esté en marcha).
- **`feature/*`** — Una rama por funcionalidad nueva o cambio significativo, creada desde `develop`. Al terminar, se fusiona de vuelta en `develop` mediante Pull Request.
  Ejemplos de nombre: `feature/supabase-auth`, `feature/sync-colecciones-remoto`, `feature/modo-break-configurable`.
- **`release/*`** — Rama de preparación de una versión concreta, creada desde `develop` cuando el contenido está congelado y solo quedan ajustes finales (versión de `pubspec.yaml`, textos, bugfixes menores, QA). Al cerrarse, se fusiona en `main` **y** en `develop` (para que los fixes de última hora no se pierdan).
  Ejemplo de nombre: `release/1.1.0`.
- **`hotfix/*`** (si hace falta) — Corrección urgente creada directamente desde `main` cuando hay un bug crítico en producción que no puede esperar al siguiente ciclo de `develop`. Se fusiona en `main` y en `develop`.

Flujo típico de una funcionalidad:

```
develop --(feature/xxx)--> feature/xxx --PR--> develop --(cuando se congela versión)--> release/x.y.z --> main
```

## Commits convencionales

Se usa el formato [Conventional Commits](https://www.conventionalcommits.org/):

```
<tipo>: <descripción breve en imperativo>

[cuerpo opcional con más contexto]
```

Tipos usados en este proyecto:

| Tipo | Cuándo usarlo |
|---|---|
| `feat:` | Nueva funcionalidad visible para el usuario o nueva capacidad del sistema. |
| `fix:` | Corrección de un bug. |
| `chore:` | Tareas de mantenimiento que no cambian comportamiento (dependencias, configuración, control de versiones, limpieza). |
| `docs:` | Cambios solo en documentación (README, CONTRIBUTING, comentarios de alto nivel). |
| `refactor:` | Reestructuración de código sin cambiar comportamiento externo (ej. dividir `GameShell` en servicios más pequeños). |

### Ejemplos concretos para este proyecto

- `feat: agregar autenticación de usuario con Supabase Auth`
  (cuando se implemente el login real como parte del refactor a backend).
- `fix: evitar que la carta de anulación de una regla se pierda al borrarla manualmente desde PackDetailScreen`
  (bug real de la mecánica de reglas en `game_shell.dart`, rama `_pullNextCard`).
- `chore: configurar repositorio git y estrategia de ramas main/develop`
  (este mismo tipo de tarea de setup de control de versiones).
- `docs: documentar el algoritmo de sorteo ponderado de _buildDeck en el README`
- `refactor: extraer la lógica de persistencia de GameShell a un GameRepository`
  (para preparar la migración de `shared_preferences` a Supabase sin tocar la UI).

## Reglas prácticas

1. No se commitea directamente en `main` ni `develop`; todo cambio entra por `feature/*` (o `release/*`/`hotfix/*` según corresponda) vía Pull Request.
2. Cada commit debe ser autocontenido y describir *qué* cambia y, si no es obvio, *por qué*.
3. El mensaje va en español (idioma del resto del proyecto) y en modo imperativo ("agregar", "corregir", "extraer"), no en pasado ("agregado", "corregido").
