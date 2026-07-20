import 'package:flutter/material.dart';

import '../../services/auth_error_messages.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../widgets/entrance_animations.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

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

  String? _validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Ingresa tu correo.';
    if (!_emailRegex.hasMatch(trimmed)) return 'Ingresa un correo válido.';
    return null;
  }

  String? _validatePassword(String? value) {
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
      Navigator.of(context).pop(true);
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
                    RoundIconButton(
                      icon: '←',
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                    const SizedBox(width: 12),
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
                        _FieldLabel('Correo'),
                        const SizedBox(height: 8),
                        _AuthTextField(
                          controller: _emailController,
                          hintText: 'tu@correo.com',
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: _validateEmail,
                        ),
                        const SizedBox(height: 16),
                        _FieldLabel('Contraseña'),
                        const SizedBox(height: 8),
                        _AuthTextField(
                          controller: _passwordController,
                          hintText: 'Tu contraseña',
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          validator: _validatePassword,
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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: PcgText.body(size: 13, weight: FontWeight.w600));
  }
}

/// Input con el mismo borde sólido de 3px + radio 16 usado en
/// new_card_screen.dart / new_pack_screen.dart, envuelto en un
/// [TextFormField] para poder validar con [Form].
class _AuthTextField extends StatelessWidget {
  const _AuthTextField({
    required this.controller,
    required this.hintText,
    required this.validator,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hintText;
  final String? Function(String?) validator;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: PcgColors.white,
        border: Border.all(color: PcgColors.ink, width: pcgBorderW),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        validator: validator,
        onFieldSubmitted: onSubmitted,
        style: PcgText.body(size: 15),
        decoration: InputDecoration(
          border: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          hintText: hintText,
          hintStyle: PcgText.body(size: 15, color: PcgColors.ink.withValues(alpha: 0.4)),
        ),
      ),
    );
  }
}
