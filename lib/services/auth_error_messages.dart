import 'package:supabase_flutter/supabase_flutter.dart';

/// Traduce errores de Supabase Auth (sign in y sign up) a mensajes legibles
/// en español, sin exponer el texto técnico crudo. Usa `error.code` cuando
/// está disponible (más estable que `message`, que puede cambiar de
/// redacción), con un fallback por texto de mensaje y un mensaje genérico al
/// final. Compartido entre LoginScreen y RegisterScreen.
String friendlyAuthError(Object error) {
  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return 'Correo o contraseña incorrectos.';
      case 'email_not_confirmed':
        return 'Debes confirmar tu correo antes de iniciar sesión. Revisa tu bandeja de entrada.';
      case 'user_not_found':
        return 'No encontramos una cuenta con ese correo.';
      case 'user_already_exists':
      case 'email_exists':
        return 'Ya existe una cuenta con ese correo. Intenta iniciar sesión.';
      case 'weak_password':
        return 'La contraseña es muy débil o muy corta. Usa al menos 6 caracteres.';
      case 'validation_failed':
        return 'Ese correo no tiene un formato válido. Revísalo e intenta de nuevo.';
      case 'too_many_requests':
      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return 'Demasiados intentos. Espera un momento y vuelve a intentar.';
    }

    // Sin `code` mapeado (o ausente): último intento por el texto del mensaje.
    final message = error.message.toLowerCase();
    if (message.contains('invalid login credentials')) {
      return 'Correo o contraseña incorrectos.';
    }
    if (message.contains('email not confirmed')) {
      return 'Debes confirmar tu correo antes de iniciar sesión. Revisa tu bandeja de entrada.';
    }
    if (message.contains('already registered') || message.contains('already exists')) {
      return 'Ya existe una cuenta con ese correo. Intenta iniciar sesión.';
    }
    if (message.contains('password') && (message.contains('least') || message.contains('short'))) {
      return 'La contraseña es muy débil o muy corta. Usa al menos 6 caracteres.';
    }
    if (message.contains('unable to validate email') || message.contains('invalid format')) {
      return 'Ese correo no tiene un formato válido. Revísalo e intenta de nuevo.';
    }
    return 'No se pudo completar la operación. Intenta de nuevo.';
  }

  return 'No se pudo conectar. Revisa tu conexión e intenta de nuevo.';
}
