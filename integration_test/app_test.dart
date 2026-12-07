import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_reservation_app/auth_page.dart';
import 'package:hotel_reservation_app/main.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  testWidgets('launches app and renders guest authentication flow', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const HotelReservationApp(home: AuthPage()));
    await tester.pump();

    expect(find.text('Borneo Emerald Suites'), findsOneWidget);
    expect(find.text('Create Guest Account'), findsOneWidget);

    await tester.tap(find.text('Already have an account? Sign In'));
    await tester.pump();

    expect(find.text('Guest Sign In'), findsOneWidget);
  });
}
