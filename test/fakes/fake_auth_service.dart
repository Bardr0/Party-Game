import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:party_card_game/services/auth_service.dart';

/// Falso `AuthService` compartido entre tests. Usa `implements` (no
/// `extends`) para no invocar el constructor real de `AuthService`, que
/// intentaría tocar `Supabase.instance.client` (no inicializado en tests).
class FakeAuthService implements AuthService {
  FakeAuthService({
    this.signInSucceeds = true,
    Stream<AuthState>? authStateChanges,
    Session? session,
  })  : authStateChanges = authStateChanges ?? const Stream.empty(),
        _session = session;

  final bool signInSucceeds;
  final Session? _session;

  @override
  final Stream<AuthState> authStateChanges;

  @override
  Future<AuthResponse> signIn({required String email, required String password}) async {
    if (signInSucceeds) return AuthResponse();
    throw const AuthException('Invalid login credentials', code: 'invalid_credentials');
  }

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? data,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> signOut() => throw UnimplementedError();

  @override
  Future<void> deleteAccount() => throw UnimplementedError();

  @override
  Future<void> resetPasswordForEmail(String email) => throw UnimplementedError();

  @override
  Future<UserResponse> updatePassword(String newPassword) => throw UnimplementedError();

  @override
  User? get currentUser => null;

  @override
  Session? get currentSession => _session;
}
