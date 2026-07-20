import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:party_card_game/main.dart';

void main() {
  testWidgets('loads the players screen first', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(const {});
    await tester.pumpWidget(const PartyCardGameApp());
    await tester.pumpAndSettle();

    expect(find.text('¿Quién juega?'), findsOneWidget);
    expect(find.text('Agrega los nombres de los jugadores'), findsOneWidget);
  });
}
