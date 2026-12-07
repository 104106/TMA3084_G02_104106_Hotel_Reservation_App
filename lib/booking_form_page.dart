import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'hotel_map_page.dart';
import 'room_list_page.dart';
import 'room_type.dart';
import 'validators.dart';

class BookingFormPage extends StatefulWidget {
  final Future<void> Function(Map<String, dynamic> bookingData)? onSaveBooking;

  const BookingFormPage({super.key, this.onSaveBooking});

  @override
  State<BookingFormPage> createState() => _BookingFormPageState();
}

class _BookingFormPageState extends State<BookingFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  DateTime? _checkIn;
  double _guests = 2;
  RoomPreference _room = RoomPreference.double;
  bool _breakfast = false;
  bool _accepted = false;
  bool _isSaving = false;
  String? _dateError;
  String? _policyError;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _checkIn ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (!mounted || picked == null) return;
    setState(() {
      _checkIn = picked;
      _dateError = null;
    });
  }

  Future<void> _submit() async {
    final formIsValid = _formKey.currentState!.validate();
    final dateError = validateCheckIn(_checkIn);
    final policyError = validateAgreement(_accepted);

    setState(() {
      _dateError = dateError;
      _policyError = policyError;
    });

    if (!formIsValid || dateError != null || policyError != null) return;

    final guest = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final checkInText = MaterialLocalizations.of(
      context,
    ).formatShortDate(_checkIn!);
    final user = FirebaseAuth.instance.currentUser;

    setState(() => _isSaving = true);

    try {
      final bookingData = {
        'userId': user?.uid ?? 'guest',
        'userEmail': user?.email ?? '',
        'guestName': guest,
        'phone': phone,
        'checkInDate': checkInText,
        'guests': _guests.round(),
        'roomType': _room.name,
        'includeBreakfast': _breakfast,
        'createdAt': FieldValue.serverTimestamp(),
      };

      if (widget.onSaveBooking != null) {
        await widget.onSaveBooking!(bookingData);
      } else {
        await FirebaseFirestore.instance
            .collection('bookings')
            .add(bookingData);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF0F6B5B),
          content: Text('Booking saved to Firestore for $guest'),
        ),
      );

      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RoomListPage(
            preferred: _room,
            guests: _guests.round(),
            checkIn: checkInText,
          ),
        ),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text('Firestore error: ${e.message ?? e.code}'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _roomLabel(RoomPreference pref) {
    switch (pref) {
      case RoomPreference.single:
        return 'Single (RM 140/night)';
      case RoomPreference.double:
        return 'Double (RM 180/night)';
      case RoomPreference.family:
        return 'Family (RM 260/night)';
    }
  }

  int get _estimatedNightlyTotal {
    final roomRate = switch (_room) {
      RoomPreference.single => 140,
      RoomPreference.double => 180,
      RoomPreference.family => 260,
    };
    return roomRate + (_breakfast ? 25 : 0);
  }

  Future<void> _showGeminiConciergeDialog() async {
    final promptController = TextEditingController(
      text:
          'Which room is best for 2 guests with breakfast at Borneo Emerald Suites?',
    );
    String? answer;
    bool isLoading = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.auto_awesome, color: Color(0xFF0F6B5B)),
                  SizedBox(width: 8),
                  Text('Gemini Hotel Concierge'),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: promptController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Ask about rooms, rates, or your stay',
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (isLoading)
                        const Center(child: CircularProgressIndicator())
                      else if (answer != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F4F1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(answer!),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Close'),
                ),
                FilledButton.icon(
                  onPressed: isLoading
                      ? null
                      : () async {
                          final question = promptController.text.trim();
                          if (question.isEmpty) return;
                          setDialogState(() {
                            isLoading = true;
                            answer = null;
                          });
                          try {
                            final model = FirebaseAI.googleAI().generativeModel(
                              model: 'gemini-3.5-flash-lite',
                            );
                            final response = await model.generateContent([
                              Content.text(
                                'You are the concise concierge for Borneo Emerald Suites in Kuching '
                                '(Single RM 140/night, Double RM 180/night, Family RM 260/night, '
                                'Buffet Breakfast +RM 25/night). '
                                'Answer in 2-3 short sentences: $question',
                              ),
                            ]);
                            setDialogState(() {
                              answer = response.text ?? 'No response returned.';
                            });
                          } catch (e) {
                            setDialogState(() {
                              answer = 'Concierge error: $e';
                            });
                          } finally {
                            setDialogState(() => isLoading = false);
                          }
                        },
                  icon: const Icon(Icons.send),
                  label: const Text('Ask Gemini'),
                ),
              ],
            );
          },
        );
      },
    );

    promptController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = FirebaseAuth.instance.currentUser;
    final errorStyle = TextStyle(
      color: theme.colorScheme.error,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Book a Room'),
        actions: [
          IconButton(
            tooltip: 'Ask Gemini Concierge',
            icon: const Icon(Icons.auto_awesome),
            onPressed: _showGeminiConciergeDialog,
          ),
          IconButton(
            tooltip: 'Nearby Hotels Map',
            icon: const Icon(Icons.map_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const HotelMapPage()),
              );
            },
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Gradient Hospitality Header Banner Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F6B5B), Color(0xFF1A8F7A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x260F6B5B),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0x33FFFFFF),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.hotel_class_rounded,
                        color: Color(0xFFFDE68A),
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Borneo Emerald Suites',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            currentUser?.email != null
                                ? 'Signed in as ${currentUser!.email}'
                                : 'Kuching Waterfront • Instant Room Reservation',
                            style: const TextStyle(
                              color: Color(0xFFE0F2F1),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Card 1: Guest Details
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFD9EAE6)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.badge_outlined,
                            color: Color(0xFF0F6B5B),
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Guest Information',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F6B5B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Guest name',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: validateName,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone number',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                        validator: validatePhone,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Card 2: Stay Schedule & Room Preferences
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFD9EAE6)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            color: Color(0xFF0F6B5B),
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Stay Preferences',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F6B5B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _dateError != null
                              ? const Color(0xFFFEF2F2)
                              : (_checkIn != null
                                    ? const Color(0xFFE6F4F1)
                                    : const Color(0xFFF8FAFC)),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _dateError != null
                                ? theme.colorScheme.error
                                : (_checkIn != null
                                      ? const Color(0xFF0F6B5B)
                                      : const Color(0xFFCBD5E1)),
                            width: _checkIn != null ? 1.5 : 1.0,
                          ),
                        ),
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide.none,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_month),
                          label: Text(
                            _checkIn == null
                                ? 'Choose check-in date'
                                : MaterialLocalizations.of(
                                    context,
                                  ).formatShortDate(_checkIn!),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: _dateError != null
                            ? Padding(
                                key: ValueKey(_dateError),
                                padding: const EdgeInsets.only(
                                  top: 6,
                                  left: 12,
                                ),
                                child: Text(_dateError!, style: errorStyle),
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Guests: ${_guests.round()}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _roomLabel(_room),
                              style: const TextStyle(
                                color: Color(0xFF92400E),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _guests,
                        min: 1,
                        max: 6,
                        divisions: 5,
                        label: _guests.round().toString(),
                        onChanged: (value) => setState(() => _guests = value),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<RoomPreference>(
                        segments: const [
                          ButtonSegment(
                            value: RoomPreference.single,
                            label: Text('Single'),
                            icon: Icon(Icons.single_bed),
                          ),
                          ButtonSegment(
                            value: RoomPreference.double,
                            label: Text('Double'),
                            icon: Icon(Icons.bed),
                          ),
                          ButtonSegment(
                            value: RoomPreference.family,
                            label: Text('Family'),
                            icon: Icon(Icons.family_restroom),
                          ),
                        ],
                        selected: {_room},
                        onSelectionChanged: (Set<RoomPreference> next) =>
                            setState(() => _room = next.first),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(
                          Icons.free_breakfast_outlined,
                          color: Color(0xFFD97706),
                        ),
                        title: const Text('Include breakfast'),
                        subtitle: const Text('Buffet breakfast (+RM 25/night)'),
                        value: _breakfast,
                        onChanged: (bool value) =>
                            setState(() => _breakfast = value),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F4F1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFD9EAE6)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.payments_outlined,
                                  color: Color(0xFF0F6B5B),
                                  size: 20,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Estimated Total',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0F6B5B),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'RM $_estimatedNightlyTotal / night',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F6B5B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              CheckboxListTile(
                title: const Text('I accept the hotel policy'),
                value: _accepted,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (bool? value) {
                  setState(() {
                    _accepted = value ?? false;
                    _policyError = null;
                  });
                },
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _policyError != null
                    ? Padding(
                        key: ValueKey(_policyError),
                        padding: const EdgeInsets.only(left: 16, bottom: 8),
                        child: Text(_policyError!, style: errorStyle),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _isSaving ? null : _submit,
                icon: _isSaving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(_isSaving ? 'Saving...' : 'Reserve'),
              ),

              // Live Cloud Firestore Reservations Stream (Part A.3 Read)
              if (currentUser != null) ...[
                const SizedBox(height: 24),
                const Row(
                  children: [
                    Icon(
                      Icons.cloud_done_outlined,
                      color: Color(0xFF0F6B5B),
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Saved Cloud Reservations',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F6B5B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StreamBuilder(
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .where('userId', isEqualTo: currentUser.uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return Text(
                        'Error loading bookings: ${snapshot.error}',
                        style: errorStyle,
                      );
                    }
                    final docs = snapshot.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return Card(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: Color(0xFFD9EAE6)),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'No reservations saved yet. Fill out the form above and tap Reserve.',
                            style: TextStyle(color: Colors.black54),
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: docs.map((doc) {
                        final data = doc.data();
                        final guestName = data['guestName'] ?? 'Guest';
                        final roomType = (data['roomType'] ?? 'double')
                            .toString();
                        final checkIn = data['checkInDate'] ?? '';
                        final guests = data['guests'] ?? 1;
                        final breakfast = data['includeBreakfast'] == true
                            ? ' • Breakfast'
                            : '';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: Color(0xFFD9EAE6)),
                          ),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: Color(0xFFE6F4F1),
                              child: Icon(
                                Icons.hotel,
                                color: Color(0xFF0F6B5B),
                              ),
                            ),
                            title: Text(
                              '$guestName (${roomType.toUpperCase()})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              'Check-in: $checkIn • $guests guest(s)$breakfast',
                            ),
                            trailing: IconButton(
                              tooltip: 'Cancel booking',
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.redAccent,
                              ),
                              onPressed: () => doc.reference.delete(),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
