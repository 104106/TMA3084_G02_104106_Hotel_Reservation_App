import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class _HotelItem {
  final String name;
  final double latitude;
  final double longitude;

  const _HotelItem({
    required this.name,
    required this.latitude,
    required this.longitude,
  });
}

class HotelMapPage extends StatefulWidget {
  const HotelMapPage({super.key});

  @override
  State<HotelMapPage> createState() => _HotelMapPageState();
}

class _HotelMapPageState extends State<HotelMapPage> {
  static const LatLng _fcsitCenter = LatLng(1.4648, 110.4270);

  final MapController _mapController = MapController();
  final Distance _distanceCalc = const Distance();

  double _currentZoom = 14.5;
  LatLng? _userLocation;
  String? _statusMessage;
  bool _isError = false;
  bool _isLocating = false;

  void _centerOnFcsit() {
    setState(() {
      _currentZoom = 15.0;
      _statusMessage = 'Map centred on FCSIT, UNIMAS (1.4648, 110.4270)';
      _isError = false;
    });
    _mapController.move(_fcsitCenter, _currentZoom);
  }

  void _zoomIn() {
    setState(() => _currentZoom = (_currentZoom + 1).clamp(3.0, 18.0));
    _mapController.move(_mapController.camera.center, _currentZoom);
  }

  void _zoomOut() {
    setState(() => _currentZoom = (_currentZoom - 1).clamp(3.0, 18.0));
    _mapController.move(_mapController.camera.center, _currentZoom);
  }

  Future<void> _locateMe(List<_HotelItem> hotelList) async {
    setState(() {
      _isLocating = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _isError = true;
          _statusMessage =
              'Location services are disabled. Please enable GPS in your browser or device settings.';
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _isError = true;
          _statusMessage =
              'Location permission denied. Allow location access in browser site permissions to find the nearest hotel.';
        });
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      final userPin = LatLng(position.latitude, position.longitude);

      String nearestText = 'No hotels loaded from Firestore yet.';
      if (hotelList.isNotEmpty) {
        _HotelItem? closest;
        double minMeters = double.infinity;

        for (final h in hotelList) {
          final meters = _distanceCalc.as(
            LengthUnit.Meter,
            userPin,
            LatLng(h.latitude, h.longitude),
          );
          if (meters < minMeters) {
            minMeters = meters;
            closest = h;
          }
        }

        if (closest != null) {
          final distLabel = minMeters >= 1000
              ? '${(minMeters / 1000).toStringAsFixed(2)} km'
              : '${minMeters.round()} m';
          nearestText = 'Nearest hotel: ${closest.name} ($distLabel away)';
        }
      }

      setState(() {
        _userLocation = userPin;
        _currentZoom = 14.5;
        _isError = false;
        _statusMessage = nearestText;
      });

      _mapController.move(userPin, _currentZoom);
    } catch (e) {
      setState(() {
        _isError = true;
        _statusMessage = 'Location permission denied or unavailable ($e).';
      });
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseFirestore.instance.collection('hotels').snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final hotelList = docs.map((doc) {
          final data = doc.data();
          return _HotelItem(
            name: (data['name'] ?? doc.id).toString(),
            latitude: ((data['latitude'] ?? 1.4648) as num).toDouble(),
            longitude: ((data['longitude'] ?? 110.4270) as num).toDouble(),
          );
        }).toList();

        final markers = <Marker>[
          const Marker(
            point: _fcsitCenter,
            width: 130,
            height: 60,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.school, color: Color(0xFF0F6B5B), size: 30),
                Text(
                  'FCSIT UNIMAS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    backgroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          ...hotelList.map((h) {
            final point = LatLng(h.latitude, h.longitude);
            return Marker(
              point: point,
              width: 150,
              height: 64,
              child: Tooltip(
                message:
                    '${h.name} (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on,
                      color: Color(0xFFD97706),
                      size: 34,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        h.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          if (_userLocation != null)
            Marker(
              point: _userLocation!,
              width: 110,
              height: 60,
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.my_location, color: Colors.blueAccent, size: 30),
                  Text(
                    'You',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.blueAccent,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
        ];

        return Scaffold(
          appBar: AppBar(
            title: const Text('Nearby Hotels Map'),
            actions: [
              IconButton(
                tooltip: 'Center on FCSIT (UNIMAS)',
                icon: const Icon(Icons.school_outlined),
                onPressed: _centerOnFcsit,
              ),
            ],
          ),
          body: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _fcsitCenter,
                  initialZoom: _currentZoom,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.unimas.hotel_reservation_app',
                  ),
                  MarkerLayer(markers: markers),
                ],
              ),
              if (_statusMessage != null)
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Card(
                    color: _isError
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFE6F4F1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: _isError
                            ? Colors.red.shade400
                            : const Color(0xFF0F6B5B),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isError
                                ? Icons.location_off_outlined
                                : Icons.near_me_outlined,
                            color: _isError
                                ? Colors.red.shade700
                                : const Color(0xFF0F6B5B),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _statusMessage!,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: _isError
                                    ? Colors.red.shade900
                                    : const Color(0xFF0F6B5B),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Dismiss',
                            icon: Icon(
                              Icons.close,
                              size: 18,
                              color: _isError
                                  ? Colors.red.shade700
                                  : const Color(0xFF0F6B5B),
                            ),
                            onPressed: () =>
                                setState(() => _statusMessage = null),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          floatingActionButton: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FloatingActionButton.small(
                heroTag: 'zoom_in',
                tooltip: 'Zoom in',
                onPressed: _zoomIn,
                child: const Icon(Icons.add),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'zoom_out',
                tooltip: 'Zoom out',
                onPressed: _zoomOut,
                child: const Icon(Icons.remove),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'center_fcsit',
                tooltip: 'Center on FCSIT',
                onPressed: _centerOnFcsit,
                child: const Icon(Icons.center_focus_strong),
              ),
              const SizedBox(height: 10),
              FloatingActionButton.extended(
                heroTag: 'locate_me',
                tooltip: 'Locate me and find nearest hotel',
                onPressed: _isLocating ? null : () => _locateMe(hotelList),
                icon: _isLocating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
                label: const Text('Locate me'),
              ),
            ],
          ),
        );
      },
    );
  }
}
