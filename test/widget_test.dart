import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:party_card_game/main.dart';

import 'fakes/fake_auth_service.dart';

/// Sesión falsa mínima (ver `gotrue`'s `Session`/`User`) para simular "hay
/// sesión activa" en los tests, sin tocar Supabase real.
Session _fakeSession() {
  return Session(
    accessToken: 'fake-access-token',
    tokenType: 'bearer',
    user: User(
      id: 'fake-user-id',
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: DateTime.now().toIso8601String(),
    ),
  );
}

void main() {
  testWidgets('sin sesión, exige iniciar sesión antes de jugar', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(const {});
    // AuthService falso: este test no llama a main() (que inicializa
    // Supabase), así que PartyCardGameApp no puede construir un AuthService()
    // real en su listener de authStateChanges.
    await tester.pumpWidget(PartyCardGameApp(authService: FakeAuthService()));
    await tester.pumpAndSettle();

    // Login obligatorio (AuthGate): sin sesión, la app no debe mostrar la
    // pantalla de jugadores todavía. "Iniciar sesión" aparece dos veces
    // (encabezado + botón), así que se usa un texto único de LoginScreen.
    expect(find.text('¿No tienes cuenta? Regístrate'), findsOneWidget);
    expect(find.text('¿Quién juega?'), findsNothing);
  });

  testWidgets('con sesión activa, carga la pantalla de jugadores', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(const {});
    await tester.pumpWidget(
      PartyCardGameApp(authService: FakeAuthService(session: _fakeSession())),
    );
    await tester.pumpAndSettle();

    expect(find.text('¿Quién juega?'), findsOneWidget);
    expect(find.text('Agrega los nombres de los jugadores'), findsOneWidget);
  });
}
