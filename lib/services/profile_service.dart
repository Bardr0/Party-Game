import 'package:supabase_flutter/supabase_flutter.dart';

/// Fila de `public.profiles` del usuario actual (ver el trigger
/// `handle_new_user` en Supabase, que crea esta fila automáticamente al
/// registrarse).
class Profile {
  Profile({
    required this.id,
    required this.username,
    required this.isPremium,
    this.avatarUrl,
    this.premiumExpiresAt,
    this.createdAt,
  });

  final String id;
  final String username;
  final bool isPremium;
  final String? avatarUrl;
  final DateTime? premiumExpiresAt;

  /// Fecha de creación de la cuenta (`profiles.created_at`), para mostrar
  /// "Miembro desde" en ProfileScreen.
  final DateTime? createdAt;

  factory Profile.fromMap(Map<String, dynamic> map) {
    final rawExpiresAt = map['premium_expires_at'] as String?;
    final rawCreatedAt = map['created_at'] as String?;
    return Profile(
      id: map['id'] as String,
      username: map['username'] as String? ?? '',
      isPremium: map['is_premium'] as bool? ?? false,
      avatarUrl: map['avatar_url'] as String?,
      premiumExpiresAt: rawExpiresAt != null ? DateTime.tryParse(rawExpiresAt) : null,
      createdAt: rawCreatedAt != null ? DateTime.tryParse(rawCreatedAt) : null,
    );
  }
}

/// Código de error de Postgres para violación de restricción UNIQUE
/// (`profiles_username_key` en este caso) — se usa para distinguir "nombre
/// ya en uso" de cualquier otro error al actualizar.
const String _uniqueViolationCode = '23505';

/// Se lanza cuando [ProfileService.updateUsername] falla porque el nombre
/// elegido ya está en uso por otra cuenta (violación de la restricción
/// `UNIQUE (username)` de `profiles`).
class UsernameTakenException implements Exception {
  const UsernameTakenException();
}

/// Acceso a `public.profiles`: lectura y actualización del nombre de
/// usuario. La RLS de esa tabla ya restringe todo a la propia fila
/// (`auth.uid() = id`); no se puede (ni hace falta) leer/editar la de otro
/// usuario — Postgrest simplemente no la devolvería/aceptaría.
class ProfileService {
  ProfileService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Trae la fila de `public.profiles` del usuario actualmente autenticado.
  Future<Profile> fetchCurrentProfile() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se puede leer el perfil.');
    }
    final row = await _client.from('profiles').select().eq('id', userId).single();
    return Profile.fromMap(row);
  }

  /// Actualiza el nombre de usuario de la cuenta actual. Lanza
  /// [UsernameTakenException] si ya lo tiene otra cuenta (restricción
  /// `UNIQUE (username)`), en vez de dejar pasar el `PostgrestException`
  /// crudo — así el llamador puede mostrar un mensaje específico sin tener
  /// que conocer el código de error de Postgres.
  Future<void> updateUsername(String username) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se puede actualizar el perfil.');
    }
    try {
      await _client.from('profiles').update({'username': username}).eq('id', userId);
    } on PostgrestException catch (error) {
      if (error.code == _uniqueViolationCode) {
        throw const UsernameTakenException();
      }
      rethrow;
    }
  }
}
