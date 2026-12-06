import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_reservation_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  testWidgets('Auth screen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const HotelReservationApp());
    await tester.pumpAndSettle();
    expect(find.text('Borneo Emerald Suites'), findsOneWidget);
  });
}
