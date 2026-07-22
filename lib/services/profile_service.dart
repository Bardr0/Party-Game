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
  });

  final String id;
  final String username;
  final bool isPremium;
  final String? avatarUrl;
  final DateTime? premiumExpiresAt;

  factory Profile.fromMap(Map<String, dynamic> map) {
    final rawExpiresAt = map['premium_expires_at'] as String?;
    return Profile(
      id: map['id'] as String,
      username: map['username'] as String? ?? '',
      isPremium: map['is_premium'] as bool? ?? false,
      avatarUrl: map['avatar_url'] as String?,
      premiumExpiresAt: rawExpiresAt != null ? DateTime.tryParse(rawExpiresAt) : null,
    );
  }
}

/// Acceso de solo lectura (por ahora) a `public.profiles`. Todavía no está
/// conectado a ninguna pantalla más allá de ProfileScreen.
class ProfileService {
  ProfileService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Trae la fila de `public.profiles` del usuario actualmente autenticado.
  /// La RLS de esa tabla ya restringe el acceso a la propia fila
  /// (`auth.uid() = id`); no se puede (ni hace falta) pedir la de otro
  /// usuario — Postgrest simplemente no la devolvería.
  Future<Profile> fetchCurrentProfile() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No hay sesión activa: no se puede leer el perfil.');
    }
    final row = await _client.from('profiles').select().eq('id', userId).single();
    return Profile.fromMap(row);
  }
}
