import 'package:flutter/material.dart';

import '../../services/auth_error_messages.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../widgets/entrance_animations.dart';
import 'auth_text_field.dart';
import 'auth_validators.dart';

/// Pantalla de registro: username + email + password + confirmar password
/// contra `AuthService.signUp`.
///
/// El `username` se manda como metadata del signUp (`data: {'username': ...}`),
/// disponible en Postgres como `new.raw_user_meta_data->>'username'` dentro
/// del trigger `handle_new_user` que crea la fila en `public.profiles`. El
/// trigger debe actualizarse en Supabase para leer ese valor (ver SQL en la
/// respuesta del chat donde se creó esta pantalla); mientras no se actualice,
/// sigue generando el username solo a partir del email, ignorando este dato.
///
/// Todavía no está conectada a ninguna pantalla real (marketplace, etc.).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.authService});

  /// Inyectable para tests; en la app real usa el `AuthService()` por defecto.
  final AuthService? authService;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late final AuthService _authService = widget.authService ?? AuthService();

  bool _loading = false;
  bool _signUpSucceeded = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Recalcula el estado del botón (contraseñas coinciden, etc.) en vivo,
    // sin esperar a que se presione "Crear cuenta".
    _passwordController.addListener(_onPasswordsChanged);
    _confirmPasswordController.addListener(_onPasswordsChanged);
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordsChanged);
    _confirmPasswordController.removeListener(_onPasswordsChanged);
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onPasswordsChanged() => setState(() {});

  bool get _passwordsMatch =>
      _passwordController.text.isNotEmpty && _passwordController.text == _confirmPasswordController.text;

  bool get _canSubmit => _passwordsMatch && !_loading;

  String? _validateConfirmPassword(String? value) {
    return validateConfirmPassword(value, _passwordController.text);
  }

  Future<void> _submit() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    if (!_canSubmit) return;

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      await _authService.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        data: {'username': _usernameController.text.trim()},
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _signUpSucceeded = true;
      });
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
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    Text('Crear cuenta', style: PcgText.heading(size: 24)),
                  ],
                ),
                const SizedBox(height: 20),
                PopIn(
                  child: _signUpSucceeded ? _buildSuccess(context) : _buildForm(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccess(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 12),
        Text('📬', style: PcgText.heading(size: 40)),
        const SizedBox(height: 16),
        Text(
          'Revisa tu correo para confirmar tu cuenta',
          textAlign: TextAlign.center,
          style: PcgText.heading(size: 20),
        ),
        const SizedBox(height: 12),
        Text(
          'Te enviamos un enlace de confirmación a ${_emailController.text.trim()}. '
          'Ábrelo desde tu dispositivo para activar tu cuenta y poder iniciar sesión.',
          textAlign: TextAlign.center,
          style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 24),
        PillButton(
          label: 'Volver a iniciar sesión',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Nombre de usuario'),
          const SizedBox(height: 8),
          AuthTextField(
            controller: _usernameController,
            hintText: 'sin_espacios123',
            textInputAction: TextInputAction.next,
            validator: validateUsername,
          ),
          const SizedBox(height: 16),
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
            hintText: 'Mínimo $minPasswordLength caracteres',
            obscureText: true,
            textInputAction: TextInputAction.next,
            validator: validatePassword,
          ),
          const SizedBox(height: 16),
          const FieldLabel('Confirmar contraseña'),
          const SizedBox(height: 8),
          AuthTextField(
            controller: _confirmPasswordController,
            hintText: 'Repite tu contraseña',
            obscureText: true,
            textInputAction: TextInputAction.done,
            validator: _validateConfirmPassword,
            onSubmitted: (_) => _submit(),
          ),
          if (_confirmPasswordController.text.isNotEmpty && !_passwordsMatch) ...[
            const SizedBox(height: 8),
            Text(
              'Las contraseñas no coinciden.',
              style: PcgText.body(size: 13, color: PcgColors.primary, weight: FontWeight.w600),
            ),
          ],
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
            key: const Key('registerSubmitButton'),
            label: _loading ? 'Creando cuenta...' : 'Crear cuenta',
            // Deshabilitado también cuando las contraseñas no coinciden
            // (validación en tiempo real), sin esperar a presionar el botón.
            onPressed: _canSubmit ? _submit : null,
            background: PcgColors.success,
          ),
          const SizedBox(height: 20),
          Center(
            child: TextButton(
              onPressed: _loading ? null : () => Navigator.of(context).pop(),
              child: Text(
                '¿Ya tienes cuenta? Inicia sesión',
                style: PcgText.body(size: 13, weight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
