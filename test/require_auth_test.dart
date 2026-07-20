import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:party_card_game/screens/auth/login_screen.dart';
import 'package:party_card_game/services/auth_service.dart';
import 'package:party_card_game/services/require_auth.dart';

/// Falso `AuthService` para no depender de `Supabase.instance` (no
/// inicializado en tests). Usa `implements` (no `extends`) para no invocar el
/// constructor real, que intentaría tocar `Supabase.instance.client`.
class _FakeAuthService implements AuthService {
  _FakeAuthService({this.signInSucceeds = true});

  final bool signInSucceeds;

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
  Future<void> resetPasswordForEmail(String email) => throw UnimplementedError();

  @override
  User? get currentUser => null;

  @override
  Session? get currentSession => null;

  @override
  Stream<AuthState> get authStateChanges => const Stream.empty();
}

void main() {
  Widget buildHarness({
    required SessionChecker hasActiveSession,
    required VoidCallback onAuthenticated,
    AuthService? authService,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => requireAuth(
              context,
              onAuthenticated,
              hasActiveSession: hasActiveSession,
            ),
            child: const Text('Acción protegida'),
          ),
        ),
      ),
    );
  }

  testWidgets('con sesión activa, ejecuta el callback sin pasar por LoginScreen', (tester) async {
    var called = false;
    await tester.pumpWidget(buildHarness(
      hasActiveSession: () => true,
      onAuthenticated: () => called = true,
    ));

    await tester.tap(find.text('Acción protegida'));
    await tester.pumpAndSettle();

    expect(called, isTrue);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('sin sesión, navega a LoginScreen y no ejecuta el callback todavía', (tester) async {
    var called = false;
    await tester.pumpWidget(buildHarness(
      hasActiveSession: () => false,
      onAuthenticated: () => called = true,
    ));

    await tester.tap(find.text('Acción protegida'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(called, isFalse);
  });

  testWidgets('si el usuario cancela (botón atrás), no ejecuta el callback', (tester) async {
    var called = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => requireAuth(
              context,
              () => called = true,
              hasActiveSession: () => false,
            ),
            child: const Text('Acción protegida'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Acción protegida'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    // Botón "←" (RoundIconButton) de LoginScreen: cancelar -> pop(false).
    await tester.tap(find.text('←'));
    await tester.pumpAndSettle();

    expect(called, isFalse);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('si el login es exitoso, ejecuta el callback', (tester) async {
    var called = false;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => LoginScreen(authService: _FakeAuthService(signInSucceeds: true)),
              ),
            ).then((loggedIn) {
              if (loggedIn == true) called = true;
            }),
            child: const Text('Abrir login'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Abrir login'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'user@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'password123');
    await tester.tap(find.byKey(const Key('loginSubmitButton')));
    await tester.pumpAndSettle();

    expect(called, isTrue);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('si el login falla, muestra un mensaje amigable y no ejecuta el callback', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: LoginScreen(authService: _FakeAuthService(signInSucceeds: false)),
    ));

    await tester.enterText(find.byType(TextFormField).first, 'user@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'wrong-password');
    await tester.tap(find.byKey(const Key('loginSubmitButton')));
    await tester.pumpAndSettle();

    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
