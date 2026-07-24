import 'package:supabase_flutter/supabase_flutter.dart';

/// Deep link configurado en AndroidManifest.xml (intent-filter) e
/// Info.plist (CFBundleURLTypes) para recibir de vuelta a la app tanto la
/// confirmación de registro como el reset de contraseña.
const String supabaseAuthRedirectUrl = 'io.supabase.flutter://login-callback/';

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

  /// Borra la cuenta actual de forma permanente, vía la función
  /// `delete_own_account` (SECURITY DEFINER, ver migración): un usuario
  /// normal no puede hacer DELETE directo sobre `auth.users`. Cascadea a
  /// `profiles` y desde ahí a colecciones publicadas, descargas,
  /// calificaciones, compras y bloqueos — ver el comentario de esa
  /// migración para el detalle completo de qué se borra.
  ///
  /// No cierra la sesión local por su cuenta: el llamador debe hacerlo
  /// después (el JWT ya emitido sigue siendo válido criptográficamente
  /// hasta que expira, aunque el usuario ya no exista en la base).
  Future<void> deleteAccount() {
    return _client.rpc('delete_own_account');
  }

  /// Envía el correo de recuperación. Por diseño de Supabase, esto no revela
  /// si la cuenta existe o no (siempre "éxito" desde la perspectiva del
  /// llamador) — la UI no debe agregar ninguna distinción propia sobre eso.
  Future<void> resetPasswordForEmail(String email) {
    return _client.auth.resetPasswordForEmail(email, redirectTo: supabaseAuthRedirectUrl);
  }

  /// Actualiza la contraseña del usuario actualmente autenticado. Se usa
  /// tras procesar el deep link de recuperación (evento
  /// `AuthChangeEvent.passwordRecovery`), momento en el que Supabase ya deja
  /// una sesión temporal activa para poder llamar esto.
  Future<UserResponse> updatePassword(String newPassword) {
    return _client.auth.updateUser(UserAttributes(password: newPassword));
  }
}
