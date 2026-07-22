/// Validadores compartidos entre las pantallas de auth (login, registro,
/// recuperar/resetear contraseña), para no repetir la misma regex y mensajes
/// en cada pantalla.
library;

final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _usernameRegex = RegExp(r'^[A-Za-z0-9_]{3,20}$');

/// Mínimo de caracteres que exige Supabase por defecto (Authentication >
/// Providers > Email > Minimum password length). Si se cambia esa
/// configuración en el dashboard, actualizar este valor también.
const int minPasswordLength = 6;

String? validateEmail(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return 'Ingresa tu correo.';
  if (!_emailRegex.hasMatch(trimmed)) return 'Ingresa un correo válido.';
  return null;
}

String? validateUsername(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return 'Elige un nombre de usuario.';
  if (!_usernameRegex.hasMatch(trimmed)) {
    return 'Solo letras, números y guion bajo, sin espacios (3-20 caracteres).';
  }
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Ingresa una contraseña.';
  if (value.length < minPasswordLength) {
    return 'La contraseña debe tener al menos $minPasswordLength caracteres.';
  }
  return null;
}

String? validateConfirmPassword(String? value, String originalPassword) {
  if (value == null || value.isEmpty) return 'Confirma tu contraseña.';
  if (value != originalPassword) return 'Las contraseñas no coinciden.';
  return null;
}
