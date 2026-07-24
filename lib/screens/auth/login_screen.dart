import 'package:flutter/material.dart';

import '../../services/auth_error_messages.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../widgets/entrance_animations.dart';
import 'auth_text_field.dart';
import 'auth_validators.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Pantalla de login: email + password contra `AuthService.signIn`.
///
/// Se usa tanto desde `requireAuth` (services/require_auth.dart) como push
/// directo. Al loguear exitosamente hace `pop(true)`; si el usuario cancela
/// (botón atrás), hace `pop(false)` — es el contrato que espera `requireAuth`
/// para decidir si ejecuta su `onAuthenticated`.
///
/// Todavía no está conectada a ninguna pantalla real (marketplace, etc.).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.authService});

  /// Inyectable para tests; en la app real usa el `AuthService()` por defecto.
  final AuthService? authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late final AuthService _authService = widget.authService ?? AuthService();

  bool _loading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateLoginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Ingresa tu contraseña.';
    return null;
  }

  Future<void> _submit() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      await _authService.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      // Cuando se llega acá vía requireAuth (empujada sobre otra pantalla),
      // este pop() completa ese flujo. Cuando esta pantalla es la raíz de la
      // app (AuthGate, login obligatorio), no hay nada que popear: AuthGate
      // ya detecta la sesión nueva solo, vía su propio listener de
      // authStateChanges, y cambia a GameShell.
      if (Navigator.of(context).canPop()) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = friendlyAuthError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: PcgColors.cream,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Sin nada a qué volver cuando esta pantalla es la raíz
                    // de la app (login obligatorio vía AuthGate) — solo se
                    // muestra cuando sí se llegó acá empujada (requireAuth).
                    if (Navigator.of(context).canPop()) ...[
                      RoundIconButton(
                        icon: '←',
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Text('Iniciar sesión', style: PcgText.heading(size: 24)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Inicia sesión para publicar colecciones, descargar del '
                  'marketplace o activar premium.',
                  style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
                ),
                const SizedBox(height: 24),
                PopIn(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Correo'),
                        const SizedBox(height: 8),
                        AuthTextField(
                          controller: _emailController,
                          hintText: 'tu@correo.com',
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: validateEmail,
                        ),
                        const SizedBox(height: 16),
                        const FieldLabel('Contraseña'),
                        const SizedBox(height: 8),
                        AuthTextField(
                          controller: _passwordController,
                          hintText: 'Tu contraseña',
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          validator: _validateLoginPassword,
                          onSubmitted: (_) => _submit(),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _errorMessage!,
                            style: PcgText.body(size: 13, color: PcgColors.primary, weight: FontWeight.w600),
                          ),
                        ],
                        const SizedBox(height: 20),
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: PcgColors.ink),
                              ),
                            ),
                          ),
                        PillButton(
                          key: const Key('loginSubmitButton'),
                          label: _loading ? 'Iniciando sesión...' : 'Iniciar sesión',
                          onPressed: _loading ? null : _submit,
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: TextButton(
                            onPressed: _loading
                                ? null
                                : () => Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                                    ),
                            child: Text(
                              '¿No tienes cuenta? Regístrate',
                              style: PcgText.body(size: 13, weight: FontWeight.w600),
                            ),
                          ),
                        ),
                        Center(
                          child: TextButton(
                            onPressed: _loading
                                ? null
                                : () => Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                                    ),
                            child: Text(
                              '¿Olvidaste tu contraseña?',
                              style: PcgText.body(size: 13, color: PcgColors.ink.withValues(alpha: 0.6)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
