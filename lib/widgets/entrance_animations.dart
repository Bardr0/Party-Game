import 'package:flutter/material.dart';

/// Replica `@keyframes pcgPop` (scale 0.9→1 + fade), usado en filas de
/// jugadores y en la carta actual de la pantalla de juego.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.duration = const Duration(milliseconds: 220)});

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.scale(scale: 0.9 + (0.1 * value), child: child),
        );
      },
      child: child,
    );
  }
}

/// Replica `@keyframes pcgSlide` (translateY 10px→0 + fade), usado en las
/// tarjetas de colección.
class SlideIn extends StatelessWidget {
  const SlideIn({super.key, required this.child, this.duration = const Duration(milliseconds: 200)});

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(offset: Offset(0, 10 * (1 - value)), child: child),
        );
      },
      child: child,
    );
  }
}
