import 'package:flutter/material.dart';

import '../../services/auth_error_messages.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../widgets/entrance_animations.dart';
import 'auth_text_field.dart';
import 'auth_validators.dart';

/// Pantalla de "nueva contraseña", que se abre automáticamente cuando la app
/// recibe el deep link de recuperación (`AuthChangeEvent.passwordRecovery`
/// en `authStateChanges`, ver el listener en main.dart). En ese momento
/// Supabase ya dejó una sesión temporal activa para ese usuario, suficiente
/// para llamar `AuthService.updatePassword` sin pedir la contraseña vieja.
///
/// No tiene botón "atrás" hacia login a propósito: se llega acá solo desde
/// el deep link, nunca por navegación normal dentro de la app.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.authService});

  /// Inyectable para tests; en la app real usa el `AuthService()` por defecto.
  final AuthService? authService;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late final AuthService _authService = widget.authService ?? AuthService();

  bool _loading = false;
  bool _updated = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_onPasswordsChanged);
    _confirmPasswordController.addListener(_onPasswordsChanged);
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordsChanged);
    _confirmPasswordController.removeListener(_onPasswordsChanged);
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
      await _authService.updatePassword(_passwordController.text);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _updated = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = friendlyAuthError(error);
      });
    }
  }

  void _finish(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
    // Si no se puede hacer pop (esta pantalla es la única en el stack porque
    // se abrió en frío desde el deep link), simplemente se queda cerrada:
    // el usuario ya tiene sesión activa y puede seguir usando la app normal.
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // No se puede "cancelar" con el botón atrás del sistema a medio
      // proceso de reset sin terminarlo: se llegó acá por un deep link, no
      // hay a dónde volver todavía.
      canPop: _updated,
      child: PhoneFrame(
        child: Scaffold(
          backgroundColor: PcgColors.cream,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nueva contraseña', style: PcgText.heading(size: 22)),
                  const SizedBox(height: 20),
                  PopIn(
                    child: _updated ? _buildSuccess(context) : _buildForm(context),
                  ),
                ],
              ),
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
        Text('✅', style: PcgText.heading(size: 40)),
        const SizedBox(height: 16),
        Text(
          'Contraseña actualizada',
          textAlign: TextAlign.center,
          style: PcgText.heading(size: 20),
        ),
        const SizedBox(height: 12),
        Text(
          'Ya puedes seguir usando la app con tu nueva contraseña.',
          textAlign: TextAlign.center,
          style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 24),
        PillButton(
          label: 'Continuar',
          onPressed: () => _finish(context),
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
          Text(
            'Elige una nueva contraseña para tu cuenta.',
            style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 20),
          const FieldLabel('Nueva contraseña'),
          const SizedBox(height: 8),
          AuthTextField(
            controller: _passwordController,
            hintText: 'Mínimo $minPasswordLength caracteres',
            obscureText: true,
            textInputAction: TextInputAction.next,
            validator: validatePassword,
          ),
          const SizedBox(height: 16),
          const FieldLabel('Confirmar nueva contraseña'),
          const SizedBox(height: 8),
          AuthTextField(
            controller: _confirmPasswordController,
            hintText: 'Repite tu nueva contraseña',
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
            key: const Key('resetPasswordSubmitButton'),
            label: _loading ? 'Actualizando...' : 'Actualizar contraseña',
            onPressed: _canSubmit ? _submit : null,
            background: PcgColors.success,
          ),
        ],
      ),
    );
  }
}
