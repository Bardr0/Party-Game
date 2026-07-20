import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Persiste la sesión de Supabase en el almacenamiento seguro del sistema
/// (Keystore en Android, Keychain en iOS) en vez de `shared_preferences`
/// (que es texto plano). Se conecta en `Supabase.initialize` vía
/// `FlutterAuthClientOptions(localStorage: SupabaseSecureStorage())`.
class SupabaseSecureStorage extends LocalStorage {
  SupabaseSecureStorage({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _sessionKey = 'supabase.auth.session';

  final FlutterSecureStorage _secureStorage;

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() {
    return _secureStorage.read(key: _sessionKey);
  }

  @override
  Future<bool> hasAccessToken() {
    return _secureStorage.containsKey(key: _sessionKey);
  }

  @override
  Future<void> persistSession(String persistSessionString) {
    return _secureStorage.write(key: _sessionKey, value: persistSessionString);
  }

  @override
  Future<void> removePersistedSession() {
    return _secureStorage.delete(key: _sessionKey);
  }
}
