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

  @override
  void initState() {
    super.initState();
    _hasSession = _authService.currentSession != null;
    _subscription = _authService.authStateChanges.listen((data) {
      final hasSession = data.session != null;
      if (hasSession != _hasSession) {
        setState(() => _hasSession = hasSession);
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
    return _hasSession ? const GameShell() : const LoginScreen();
  }
}
