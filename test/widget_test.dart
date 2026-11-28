import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_reservation_app/main.dart';

void main() {
  testWidgets('Book a Room smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const HotelReservationApp());
    expect(find.text('Book a Room'), findsOneWidget);
  });
}
