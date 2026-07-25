import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:party_card_game/main.dart';

import 'fakes/fake_auth_service.dart';

Session _sessionFor(String userId) {
  return Session(
    accessToken: 'fake-access-token-$userId',
    tokenType: 'bearer',
    user: User(
      id: userId,
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: DateTime.now().toIso8601String(),
    ),
  );
}

void main() {
  testWidgets('cambiar de cuenta no comparte jugadores entre cuentas', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(const {});

    final authEvents = StreamController<AuthState>.broadcast();
    addTearDown(authEvents.close);

    final fakeAuth = FakeAuthService(authStateChanges: authEvents.stream);

    await tester.pumpWidget(PartyCardGameApp(authService: fakeAuth));
    await tester.pumpAndSettle();

    // Sin sesión: LoginScreen, no la pantalla de jugadores.
    expect(find.text('¿Quién juega?'), findsNothing);

    // Cuenta A inicia sesión.
    authEvents.add(AuthState(AuthChangeEvent.signedIn, _sessionFor('user-a')));
    await tester.pumpAndSettle();
    expect(find.text('¿Quién juega?'), findsOneWidget);

    // Agrega un jugador como cuenta A.
    await tester.enterText(find.byType(TextField).first, 'Ana');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);

    // Cuenta A cierra sesión, cuenta B inicia sesión.
    authEvents.add(const AuthState(AuthChangeEvent.signedOut, null));
    await tester.pumpAndSettle();
    authEvents.add(AuthState(AuthChangeEvent.signedIn, _sessionFor('user-b')));
    await tester.pumpAndSettle();

    // La cuenta B arranca en su propia pantalla de jugadores, SIN el
    // jugador que agregó la cuenta A: cada cuenta tiene su propio estado.
    expect(find.text('¿Quién juega?'), findsOneWidget);
    expect(find.text('Ana'), findsNothing);
  });
}
