import 'package:supabase_flutter/supabase_flutter.dart';

/// Capa fina sobre Supabase Auth. Todavía no está conectada a ninguna
/// pantalla ni a `GameShell` — solo expone las operaciones de autenticación
/// para que las use el flujo de UI que se construya después.
class AuthService {
  AuthService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Usuario autenticado actual, o `null` si no hay sesión.
  User? get currentUser => _client.auth.currentUser;

  /// Sesión actual (incluye tokens), o `null` si no hay sesión.
  Session? get currentSession => _client.auth.currentSession;

  /// Emite cada cambio de estado de autenticación: inicio de sesión, cierre
  /// de sesión, refresco de token, recuperación de contraseña, etc.
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// [data] se guarda como metadata del usuario (`auth.users.raw_user_meta_data`)
  /// y está disponible dentro del trigger `handle_new_user` de Postgres — se
  /// usa para pasar el `username` elegido al registrarse (ver RegisterScreen).
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? data,
  }) {
    return _client.auth.signUp(email: email, password: password, data: data);
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() {
    return _client.auth.signOut();
  }

  Future<void> resetPasswordForEmail(String email) {
    return _client.auth.resetPasswordForEmail(email);
  }
}
