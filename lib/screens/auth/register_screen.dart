import 'package:flutter/material.dart';

import '../../services/auth_error_messages.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../widgets/entrance_animations.dart';

final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _usernameRegex = RegExp(r'^[A-Za-z0-9_]{3,20}$');

/// Mínimo de caracteres que exige Supabase por defecto (Authentication >
/// Providers > Email > Minimum password length). Si se cambia esa
/// configuración en el dashboard, actualizar este valor también.
const int _minPasswordLength = 6;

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

  String? _validateUsername(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Elige un nombre de usuario.';
    if (!_usernameRegex.hasMatch(trimmed)) {
      return 'Solo letras, números y guion bajo, sin espacios (3-20 caracteres).';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Ingresa tu correo.';
    if (!_emailRegex.hasMatch(trimmed)) return 'Ingresa un correo válido.';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Ingresa una contraseña.';
    if (value.length < _minPasswordLength) {
      return 'La contraseña debe tener al menos $_minPasswordLength caracteres.';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) return 'Confirma tu contraseña.';
    if (value != _passwordController.text) return 'Las contraseñas no coinciden.';
    return null;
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
          _FieldLabel('Nombre de usuario'),
          const SizedBox(height: 8),
          _AuthTextField(
            controller: _usernameController,
            hintText: 'sin_espacios123',
            textInputAction: TextInputAction.next,
            validator: _validateUsername,
          ),
          const SizedBox(height: 16),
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
            hintText: 'Mínimo $_minPasswordLength caracteres',
            obscureText: true,
            textInputAction: TextInputAction.next,
            validator: _validatePassword,
          ),
          const SizedBox(height: 16),
          _FieldLabel('Confirmar contraseña'),
          const SizedBox(height: 8),
          _AuthTextField(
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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: PcgText.body(size: 13, weight: FontWeight.w600));
  }
}

/// Mismo input con borde sólido de 3px usado en login_screen.dart /
/// new_card_screen.dart / new_pack_screen.dart.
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
