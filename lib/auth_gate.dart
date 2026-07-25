import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'game_shell.dart';
import 'screens/auth/login_screen.dart';
import 'services/auth_service.dart';

/// Puerta de entrada de la app: sin sesión activa muestra [LoginScreen]
/// (con acceso a "Regístrate" y "¿Olvidaste tu contraseña?" desde ahí);
/// con sesión, muestra [GameShell]. No se puede usar la app sin cuenta.
///
/// Reacciona en vivo a `authStateChanges`: cerrar sesión desde
/// `ProfileScreen` dispara un evento con `session == null`, así que esta
/// pantalla vuelve sola a [LoginScreen] sin necesitar que nadie navegue
/// manualmente hasta acá.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.authService});

  /// Inyectable para tests/para compartir la misma instancia que
  /// `PartyCardGameApp` ya usa para su propio listener de deep links; en la
  /// app real usa el `AuthService()` por defecto.
  final AuthService? authService;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final AuthService _authService = widget.authService ?? AuthService();
  late final StreamSubscription<AuthState> _subscription;
  late bool _hasSession;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _hasSession = _authService.currentSession != null;
    // `currentSession?.user.id`, no `currentUser?.id`: deben ser
    // equivalentes en el SDK real, pero solo el primero refleja
    // consistentemente la sesión inyectada en los fakes de test.
    _userId = _authService.currentSession?.user.id;
    debugPrint('[AuthGate] estado inicial: hasSession=$_hasSession userId=$_userId');
    _subscription = _authService.authStateChanges.listen((data) {
      final hasSession = data.session != null;
      final userId = data.session?.user.id;
      debugPrint(
        '[AuthGate] evento=${data.event} hasSession=$hasSession userId=$userId '
        '(antes: hasSession=$_hasSession userId=$_userId)',
      );
      if (hasSession != _hasSession || userId != _userId) {
        setState(() {
          _hasSession = hasSession;
          _userId = userId;
        });
      }
    });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;
    if (!_hasSession || userId == null) return const LoginScreen();
    // `ValueKey(userId)` fuerza a Flutter a destruir y reconstruir GameShell
    // por completo si el usuario cambia (cerrar sesión + entrar con otra
    // cuenta sin pasar por un frame intermedio sin sesión, caso raro pero
    // posible) — sin esto, GameShell podría reusar su State ya cargado con
    // los datos locales (jugadores, colecciones) de la cuenta anterior.
    return GameShell(key: ValueKey(userId), userId: userId);
  }
}
