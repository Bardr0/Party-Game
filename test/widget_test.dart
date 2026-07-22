import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:party_card_game/main.dart';

import 'fakes/fake_auth_service.dart';

void main() {
  testWidgets('loads the players screen first', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(const {});
    // AuthService falso: este test no llama a main() (que inicializa
    // Supabase), así que PartyCardGameApp no puede construir un AuthService()
    // real en su listener de authStateChanges.
    await tester.pumpWidget(PartyCardGameApp(authService: FakeAuthService()));
    await tester.pumpAndSettle();

    expect(find.text('¿Quién juega?'), findsOneWidget);
    expect(find.text('Agrega los nombres de los jugadores'), findsOneWidget);
  });
}
