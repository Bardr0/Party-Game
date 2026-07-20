import 'package:flutter/material.dart';

import '../../theme.dart';

/// Placeholder de la pantalla de recuperación de contraseña. Se construye en
/// un próximo prompt; por ahora solo cumple el rol de destino de navegación
/// desde [LoginScreen] ("¿Olvidaste tu contraseña?").
class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PhoneFrame(
      child: Scaffold(
        backgroundColor: PcgColors.cream,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    RoundIconButton(icon: '←', onPressed: () => Navigator.of(context).pop()),
                    const SizedBox(width: 12),
                    Text('Recuperar contraseña', style: PcgText.heading(size: 20)),
                  ],
                ),
                const Spacer(),
                Center(
                  child: Text(
                    'Pantalla de recuperación de contraseña pendiente de construir.',
                    textAlign: TextAlign.center,
                    style: PcgText.body(size: 14, color: PcgColors.ink.withValues(alpha: 0.6)),
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
