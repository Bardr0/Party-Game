# Legacy

Esta carpeta contiene el **prototipo original de diseño** de Party Card Game, previo a la implementación en Flutter. No forma parte del build de la app: no se compila, no se sirve, no se importa desde `lib/` ni desde ningún proyecto de plataforma (`android/`, `ios/`, `web/`).

Se conserva únicamente como **referencia histórica** de cómo se diseñó originalmente la interfaz y el comportamiento que luego se portó a Dart/Flutter (ver los comentarios en `lib/*.dart` que dicen "calcado de..." o "equivalente a...").

## Contenido

- **`Party Card Game.dc.html`** — Mockup/prototipo de la interfaz (un documento de componente `<x-dc>`), usado como referencia visual y de comportamiento durante el desarrollo de la app Flutter.
- **`support.js`** — Runtime JS generado (`dc-runtime`) que ese prototipo `.html` necesitaba para ejecutarse fuera de este repo. Archivo generado, no editado a mano; no tiene sentido reconstruirlo aquí.
- **`Colección.docx (1).md`** — Copia idéntica del contenido de [`assets/coleccion.md`](../assets/coleccion.md) (mismo contenido, verificado por checksum). Se movió aquí para eliminar la duplicación en el árbol activo del proyecto: **la fuente de verdad del contenido de las colecciones por defecto es `assets/coleccion.md`**, no este archivo.

## ¿Se puede borrar?

Sí, en cualquier momento sin afectar el funcionamiento de la app. Se mantiene por ahora solo como registro de dónde vino el diseño original.
