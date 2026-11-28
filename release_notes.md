## Hotel Reservation App v0.2.0-prototype

Milestone M2: Design and Prototype (Lab 06 — Lesson 08)

### What works
- Customized Material 3 Emerald & Amber hotel theme (**Borneo Emerald Suites**) with gradient header banner and structured elevation cards
- Booking form (`BookingFormPage`) with validation for guest name, phone number, check-in date, and hotel policy acceptance
- Interactive date picker, guest count slider, room type `SegmentedButton`, breakfast `SwitchListTile`, and smooth `AnimatedContainer` + `AnimatedSwitcher` state transitions
- Room list screen (`RoomListPage`) with `TweenAnimationBuilder` entrance motion and `ExpansionPanelList` pre-expanding the preferred room type
- SnackBar feedback on booking submission and room confirmation

### Quality
- 22 automated tests across `validators_test.dart` (15), `booking_form_test.dart` (5), and `room_list_test.dart` (2)
- GitHub Actions CI runs `flutter analyze`, `flutter test --coverage`, enforces the >= 60% coverage gate, and uploads `coverage-report`

### Known gaps
- Bookings are stored in memory only (no backend persistence yet)
- Prototype covers the two core booking and room-selection screens
