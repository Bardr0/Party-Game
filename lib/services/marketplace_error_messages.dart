import 'package:supabase_flutter/supabase_flutter.dart';

/// Traduce errores de operaciones del marketplace (Postgrest/Storage) a
/// mensajes legibles en español, sin exponer el texto técnico crudo.
/// Compartido entre PackDetailScreen (publicar) y MarketplaceDetailScreen
/// (descargar).
String friendlyMarketplaceError(Object error) {
  if (error is StateError) {
    // Mensajes que ya redactamos nosotros mismos (sin sesión, sin cartas
    // activas, etc.): son seguros de mostrar tal cual.
    return error.message;
  }
  if (error is StorageException) {
    return 'No se pudo subir/descargar la portada. Revisa tu conexión e intenta de nuevo.';
  }
  if (error is PostgrestException) {
    final message = error.message.toLowerCase();
    if (error.code == '42501' || message.contains('row-level security')) {
      return 'No tienes permiso para hacer esto. Verifica tu sesión e intenta de nuevo.';
    }
    if (error.code == 'PGRST116') {
      // .single() no encontró ninguna fila (o encontró más de una).
      return 'La colección ya no está disponible.';
    }
    return 'No se pudo completar la operación. Intenta de nuevo.';
  }
  return 'No se pudo completar la operación. Revisa tu conexión e intenta de nuevo.';
}
