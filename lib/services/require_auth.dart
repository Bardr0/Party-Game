import 'package:flutter/material.dart';

import '../screens/auth/login_screen.dart';
import 'auth_service.dart';

/// Permite inyectar una verificación de sesión falsa en los tests, sin tener
/// que construir un `SupabaseClient` real/mockeado.
typedef SessionChecker = bool Function();

bool _defaultHasActiveSession() => AuthService().currentSession != null;

/// Gating de acciones que requieren sesión activa (publicar/descargar/
/// calificar/reportar una colección del marketplace, comprar premium).
///
/// El resto de la app (jugadores, colecciones de fábrica, partida local)
/// sigue funcionando sin login: esta función solo se llama desde los puntos
/// puntuales que sí lo exigen (se conecta en la Fase 5, todavía no está
/// enganchada a ninguna pantalla).
///
/// Si ya hay sesión activa, ejecuta [onAuthenticated] de inmediato. Si no,
/// navega a [LoginScreen]; si el login resulta exitoso (`pop(true)`),
/// ejecuta [onAuthenticated]; si el usuario cancela (`pop(false)` o back,
/// que hace `pop(null)`), no hace nada.
Future<void> requireAuth(
  BuildContext context,
  VoidCallback onAuthenticated, {
  SessionChecker? hasActiveSession,
}) async {
  final checkSession = hasActiveSession ?? _defaultHasActiveSession;

  if (checkSession()) {
    onAuthenticated();
    return;
  }

  final loggedIn = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
  );

  if (!context.mounted) return;
  if (loggedIn == true) {
    onAuthenticated();
  }
}
