import 'package:flutter/material.dart';

import '../../services/auth_error_messages.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../widgets/entrance_animations.dart';
import 'auth_text_field.dart';
import 'auth_validators.dart';

/// Pantalla de "olvidé mi contraseña": pide el email y llama a
/// `AuthService.resetPasswordForEmail`.
///
/// El enlace que llega al correo usa el mismo deep link
/// `io.supabase.flutter://login-callback/` que la confirmación de registro.
/// La app distingue cuál de los dos flujos es escuchando
/// `AuthService.authStateChanges`: un evento `AuthChangeEvent.passwordRecovery`
/// dispara `ResetPasswordScreen` (ver main.dart), no hace falta parsear la
/// URL a mano. Ver reset_password_screen.dart para la pantalla de "nueva
/// contraseña" que se abre en ese momento.
///
/// Por seguridad/privacidad, el mensaje tras enviar es siempre el mismo,
/// exista o no una cuenta con ese correo (así lo maneja Supabase también:
/// `resetPasswordForEmail` no distingue el caso en su respuesta).
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.authService});

  /// Inyectable para tests; en la app real usa el `AuthService()` por defecto.
  final AuthService? authService;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  late final AuthService _authService = widget.authService ?? AuthService();

  bool _loading = false;
  bool _sent = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      await _authService.resetPasswordForEmail(_emailController.text.trim());
      if (!mounted) return;
      setState(() {
        _loading = false;
        _sent = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // No se usa para revelar si la cuenta existe: solo cubre fallas
        // reales (red, rate limit), que sí son seguras de mostrar.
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
                    Expanded(
                      child: Text(
                        'Recuperar contraseña',
                        style: PcgText.heading(size: 22),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                PopIn(
                  child: _sent ? _buildSent(context) : _buildForm(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 12),
        Text('📬', style: PcgText.heading(size: 40)),
        const SizedBox(height: 16),
        Text(
          'Revisa tu correo',
          textAlign: TextAlign.center,
          style: PcgText.heading(size: 20),
        ),
        const SizedBox(height: 12),
        Text(
          // Genérico a propósito: no confirma ni niega si la cuenta existe.
          'Si existe una cuenta con ese correo, te enviamos un enlace para '
          'restablecer tu contraseña. Ábrelo desde tu dispositivo.',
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
          Text(
            'Ingresa tu correo y te mandamos un enlace para restablecer tu '
            'contraseña.',
            style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 20),
          const FieldLabel('Correo'),
          const SizedBox(height: 8),
          AuthTextField(
            controller: _emailController,
            hintText: 'tu@correo.com',
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            validator: validateEmail,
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
            key: const Key('forgotPasswordSubmitButton'),
            label: _loading ? 'Enviando...' : 'Enviar enlace de recuperación',
            onPressed: _loading ? null : _submit,
          ),
          const SizedBox(height: 20),
          Center(
            child: TextButton(
              onPressed: _loading ? null : () => Navigator.of(context).pop(),
              child: Text(
                'Volver a iniciar sesión',
                style: PcgText.body(size: 13, weight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
