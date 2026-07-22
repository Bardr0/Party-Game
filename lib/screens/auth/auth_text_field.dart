import 'package:flutter/material.dart';

import '../../theme.dart';

/// Etiqueta pequeña sobre un campo de formulario, compartida entre las
/// pantallas de auth.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: PcgText.body(size: 13, weight: FontWeight.w600));
  }
}

/// Input con el mismo borde sólido de 3px + radio 16 usado en
/// new_card_screen.dart / new_pack_screen.dart, envuelto en un
/// [TextFormField] para poder validar con [Form]. Compartido entre las
/// pantallas de login, registro y recuperar/resetear contraseña.
class AuthTextField extends StatelessWidget {
  const AuthTextField({
    super.key,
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
