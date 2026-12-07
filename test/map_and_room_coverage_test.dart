import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_reservation_app/auth_page.dart';
import 'package:hotel_reservation_app/main.dart';
import 'package:hotel_reservation_app/room_list_page.dart';
import 'package:hotel_reservation_app/room_type.dart';
import 'package:hotel_reservation_app/validators.dart';
import 'package:latlong2/latlong.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  group('buildRooms and RoomType coverage', () {
    test('builds single, double, and family rooms with expected prices', () {
      for (final pref in RoomPreference.values) {
        final rooms = buildRooms(pref);
        expect(rooms.length, 3);
        for (final room in rooms) {
          expect(room.name, isNotEmpty);
          expect(room.pricePerNight, greaterThan(0));
          expect(room.description, isNotEmpty);
          expect(room.icon, isNotNull);
        }
      }

      final singleRooms = buildRooms(RoomPreference.single);
      expect(singleRooms[0].name, 'Single Room');
      expect(singleRooms[0].pricePerNight, 140);
      expect(singleRooms[0].isExpanded, isTrue);
      expect(singleRooms[1].isExpanded, isFalse);
      expect(singleRooms[2].isExpanded, isFalse);

      final doubleRooms = buildRooms(RoomPreference.double);
      expect(doubleRooms[1].isExpanded, isTrue);
      expect(doubleRooms[1].pricePerNight, 180);

      final familyRooms = buildRooms(RoomPreference.family);
      expect(familyRooms[2].isExpanded, isTrue);
      expect(familyRooms[2].pricePerNight, 260);
    });

    test('toggles isExpanded state on RoomType', () {
      final rooms = buildRooms(RoomPreference.family);
      expect(rooms[2].isExpanded, isTrue);
      rooms[2].isExpanded = false;
      expect(rooms[2].isExpanded, isFalse);
    });
  });

  group('Validators edge cases coverage', () {
    test('validateName checks empty, short, and valid names', () {
      expect(validateName(null), isNotNull);
      expect(validateName(''), isNotNull);
      expect(validateName('   '), isNotNull);
      expect(validateName('Jo'), isNotNull);
      expect(validateName('  ab  '), isNotNull);
      expect(validateName('  John Doe  '), isNull);
      expect(validateName('John Doe'), isNull);
    });

    test('validateEmail checks empty, malformed, and valid emails', () {
      expect(validateEmail(null), isNotNull);
      expect(validateEmail(''), isNotNull);
      expect(validateEmail('   '), isNotNull);
      expect(validateEmail('user@'), isNotNull);
      expect(validateEmail('user@domain.com'), isNull);
    });

    test('validatePhone checks empty, wrong length, and valid numbers', () {
      expect(validatePhone(null), isNotNull);
      expect(validatePhone(''), isNotNull);
      expect(validatePhone('012345678'), isNotNull);
      expect(validatePhone('012345678901'), isNotNull);
      expect(validatePhone('abcdefghij'), isNotNull);
      expect(validatePhone('0123456789'), isNull);
      expect(validatePhone('01234567890'), isNull);
    });

    test('validateCheckIn and validateAgreement check required inputs', () {
      expect(validateCheckIn(null), isNotNull);
      expect(validateCheckIn(DateTime(2020, 1, 1)), isNull);
      expect(validateCheckIn(DateTime(2026, 12, 25)), isNull);
      expect(validateAgreement(false), isNotNull);
      expect(validateAgreement(true), isNull);
    });
  });

  group('Map coordinate distance calculation', () {
    test('calculates non-negative distance in meters between coordinates', () {
      const distanceCalc = Distance();
      const fcsit = LatLng(1.4648, 110.4270);
      const nearby = LatLng(1.4700, 110.4300);

      final samePointMeters = distanceCalc.as(LengthUnit.Meter, fcsit, fcsit);
      final awayMeters = distanceCalc.as(LengthUnit.Meter, fcsit, nearby);

      expect(samePointMeters, 0);
      expect(awayMeters, greaterThan(0));
    });
  });

  group('Basic Material widget smoke test', () {
    testWidgets('renders room prices and icons cleanly', (
      WidgetTester tester,
    ) async {
      final rooms = buildRooms(RoomPreference.double);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: rooms
                  .map(
                    (r) => ListTile(
                      leading: Icon(r.icon),
                      title: Text(r.name),
                      subtitle: Text('RM ${r.pricePerNight}'),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      );

      expect(find.text('Single Room'), findsOneWidget);
      expect(find.text('Double Room'), findsOneWidget);
      expect(find.text('Family Room'), findsOneWidget);
      expect(find.text('RM 180'), findsOneWidget);
    });
  });

  group('AuthPage widget coverage', () {
    testWidgets(
      'toggles sign-up/sign-in mode, password visibility, and validation',
      (WidgetTester tester) async {
        await tester.pumpWidget(const MaterialApp(home: AuthPage()));

        expect(find.text('Create Guest Account'), findsOneWidget);
        expect(find.text('Sign Up'), findsOneWidget);

        await tester.tap(find.text('Sign Up'));
        await tester.pump();
        expect(find.text('Enter a valid email address'), findsOneWidget);
        expect(
          find.text('Password must be at least 6 characters'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byType(TextFormField).first,
          'guest@example.com',
        );
        await tester.enterText(find.byType(TextFormField).last, 'secret123');
        await tester.pump();

        await tester.tap(find.byIcon(Icons.visibility_outlined));
        await tester.pump();
        expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

        await tester.tap(find.byIcon(Icons.visibility_off_outlined));
        await tester.pump();
        expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

        await tester.tap(find.text('Already have an account? Sign In'));
        await tester.pump();
        expect(find.text('Guest Sign In'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);

        await tester.tap(find.text("Don't have an account? Sign Up"));
        await tester.pump();
        expect(find.text('Create Guest Account'), findsOneWidget);
      },
    );

    testWidgets('submits credentials in sign-up mode cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: AuthPage()));

      await tester.enterText(
        find.byType(TextFormField).first,
        'guest@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'secret123');
      await tester.tap(find.text('Sign Up'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(AuthPage), findsOneWidget);
    });
  });

  group('RoomListPage widget coverage', () {
    testWidgets('displays guest count, preferred badge, and confirms room', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RoomListPage(
            preferred: RoomPreference.double,
            guests: 1,
            checkIn: '12/12/2026',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Choose Your Room'), findsOneWidget);
      expect(find.text('1 guest'), findsOneWidget);
      expect(find.text('Preferred'), findsOneWidget);

      final confirmBtn = find.text('Confirm Double Room');
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pump();

      expect(find.text('Double Room selected!'), findsOneWidget);
    });

    testWidgets(
      'displays plural guests, confirms family room, and toggles panels',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: RoomListPage(
              preferred: RoomPreference.family,
              guests: 3,
              checkIn: '15/12/2026',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('3 guests'), findsOneWidget);

        final confirmFamily = find.text('Confirm Family Room');
        await tester.ensureVisible(confirmFamily);
        await tester.tap(confirmFamily);
        await tester.pump();
        expect(find.text('Family Room selected!'), findsOneWidget);

        final panelList = tester.widget<ExpansionPanelList>(
          find.byType(ExpansionPanelList),
        );
        expect(panelList.children[2].isExpanded, isTrue);

        final familyHeader = find.text('Family Room');
        await tester.ensureVisible(familyHeader);
        await tester.tap(familyHeader);
        await tester.pump(const Duration(milliseconds: 300));

        final updatedList = tester.widget<ExpansionPanelList>(
          find.byType(ExpansionPanelList),
        );
        expect(updatedList.children[2].isExpanded, isFalse);
      },
    );

    testWidgets('expands double room panel cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RoomListPage(
            preferred: RoomPreference.single,
            guests: 2,
            checkIn: '20/12/2026',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final doubleHeader = find.text('Double Room');
      await tester.ensureVisible(doubleHeader);
      await tester.tap(doubleHeader);
      await tester.pump(const Duration(milliseconds: 300));

      final panelList = tester.widget<ExpansionPanelList>(
        find.byType(ExpansionPanelList),
      );
      expect(panelList.children[1].isExpanded, isTrue);
    });

    testWidgets('taps map icon button on RoomListPage without crashing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RoomListPage(
            preferred: RoomPreference.single,
            guests: 1,
            checkIn: '12/12/2026',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.map_outlined));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(RoomListPage), findsOneWidget);
    });
  });

  group('HotelReservationApp theme and routing coverage', () {
    testWidgets('builds Material 3 app with custom home widget', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const HotelReservationApp(home: AuthPage()));
      await tester.pump();

      expect(find.text('Borneo Emerald Suites'), findsOneWidget);
      expect(find.text('Create Guest Account'), findsOneWidget);
    });
  });
}
