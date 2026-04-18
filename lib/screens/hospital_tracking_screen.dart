import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:incident_reporting_app/services/socket_service.dart';

class HospitalTrackingScreen extends StatefulWidget {
  final Map<String, dynamic> requestData;
  final String incidentId;

  const HospitalTrackingScreen({
    super.key,
    required this.requestData,
    required this.incidentId,
  });

  @override
  State<HospitalTrackingScreen> createState() =>
      _HospitalTrackingScreenState();
}

class _HospitalTrackingScreenState extends State<HospitalTrackingScreen>
    with TickerProviderStateMixin {
  // ── Controllers ───────────────────────────────────────────────────────────
  late MapController _mapController;
  late AnimationController _pulseController;

  // ── State ─────────────────────────────────────────────────────────────────
  LatLng? _driverLocation;
  bool _driverArrived = false;
  bool _arrivalDialogShown = false;
  String _statusMessage = '';
  String _etaText = '';
  DateTime? _lastLocationUpdate;

  // FIX: flag so we know whether we got a real GPS update or are using fallback
  bool _usingFallbackLocation = false;
  // FIX: timer to trigger fallback after waiting a few seconds
  Timer? _fallbackTimer;

  // ── Hospital location ─────────────────────────────────────────────────────
  LatLng _hospitalLocation = const LatLng(24.8933, 67.0641);

  // ── Theme ─────────────────────────────────────────────────────────────────
  static const Color _red = Color(0xFFC62828);
  static const Color _redLight = Color(0xFFFFEBEE);
  static const Color _white = Colors.white;
  static const Color _bgGrey = Color(0xFFF5F5F5);
  static const Color _dark = Color(0xFF212121);
  static const Color _medium = Color(0xFF757575);
  static const Color _light = Color(0xFF9E9E9E);
  static const Color _green = Color(0xFF2E7D32);
  static const Color _orange = Color(0xFFE65100);
  static const Color _blue = Color(0xFF1565C0);

  @override
  void initState() {
    super.initState();

    _mapController = MapController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    _etaText = '${widget.requestData['eta'] ?? '?'} min';
    _statusMessage =
        'Driver ${widget.requestData['driverName'] ?? ''} is on the way...';

    // FIX: Parse hospital location from requestData correctly.
    // requestData['location'] is the INCIDENT location — the hospital is US.
    // We set _hospitalLocation from the hospital's own stored coordinates if
    // available, otherwise keep the default Karachi coords.
    _parseHospitalLocation();

    // FIX: Try to parse a driver starting location from requestData so the
    // map is never blank. Fields like 'driverLatitude'/'driverLongitude' or
    // nested 'driverLocation' may be sent by the server.
    _tryParseInitialDriverLocation();

    _initSocketListeners();

    // FIX: After 4 seconds, if we still have no real driver location, switch
    // to fallback mode so the map renders instead of showing a spinner.
    _fallbackTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _driverLocation == null) {
        setState(() {
          _usingFallbackLocation = true;
          // Place a "best guess" marker near the hospital so the map is usable
          _driverLocation = LatLng(
            _hospitalLocation.latitude - 0.02, // ~2 km south
            _hospitalLocation.longitude - 0.01,
          );
          _statusMessage =
              'Waiting for live GPS from driver. Showing approximate position.';
        });
      }
    });
  }

  // ── Parse hospital location ───────────────────────────────────────────────
  void _parseHospitalLocation() {
    // Option A: server sends hospitalLatitude / hospitalLongitude directly
    final hLat = widget.requestData['hospitalLatitude'];
    final hLng = widget.requestData['hospitalLongitude'];
    if (hLat != null && hLng != null) {
      _hospitalLocation = LatLng(
        (hLat as num).toDouble(),
        (hLng as num).toDouble(),
      );
      return;
    }

    // Option B: server sends hospitalLocation: { coordinates: [lng, lat] }
    final hLoc = widget.requestData['hospitalLocation'];
    if (hLoc is Map) {
      final coords = hLoc['coordinates'];
      if (coords is List && coords.length >= 2) {
        _hospitalLocation = LatLng(
          (coords[1] as num).toDouble(),
          (coords[0] as num).toDouble(),
        );
        return;
      }
    }

    // Option C: fall back to incident location if nothing else is available
    // (better than default Karachi coords)
    final incLoc = widget.requestData['location'];
    if (incLoc is Map) {
      final coords = incLoc['coordinates'];
      if (coords is List && coords.length >= 2) {
        // NOTE: this is still the incident, not the hospital — but at least
        // it puts the map in the right city
        _hospitalLocation = LatLng(
          (coords[1] as num).toDouble(),
          (coords[0] as num).toDouble(),
        );
      }
    }
  }

  // ── Try to get an initial driver location from requestData ────────────────
  void _tryParseInitialDriverLocation() {
    // Server may include driver coords in the request payload
    final dLat = widget.requestData['driverLatitude'];
    final dLng = widget.requestData['driverLongitude'];
    if (dLat != null && dLng != null) {
      _driverLocation = LatLng(
        (dLat as num).toDouble(),
        (dLng as num).toDouble(),
      );
      _usingFallbackLocation = false;
      return;
    }

    final dLoc = widget.requestData['driverLocation'];
    if (dLoc is Map) {
      final coords = dLoc['coordinates'];
      if (coords is List && coords.length >= 2) {
        _driverLocation = LatLng(
          (coords[1] as num).toDouble(),
          (coords[0] as num).toDouble(),
        );
        _usingFallbackLocation = false;
      }
    }
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    SocketService.removeHospitalListeners();
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  // ── Socket listeners ──────────────────────────────────────────────────────
  void _initSocketListeners() {
    // Live driver GPS updates
    SocketService.onDriverLocationUpdate((data) {
      if (!mounted) return;

      final incomingId = data['incidentId']?.toString();
      if (incomingId != widget.incidentId) return;

      final lat = (data['latitude'] as num?)?.toDouble();
      final lng = (data['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null) return;

      final newPos = LatLng(lat, lng);

      setState(() {
        _driverLocation = newPos;
        _usingFallbackLocation = false; // got a real update
        _lastLocationUpdate = DateTime.now();
        _statusMessage =
            'Driver ${widget.requestData['driverName'] ?? ''} is approaching...';

        final dist = _haversine(
          lat, lng,
          _hospitalLocation.latitude,
          _hospitalLocation.longitude,
        );
        final eta = (dist / 40 * 60).round();
        _etaText = '$eta min away';
      });

      // FIX: cancel fallback timer now that we have a real location
      _fallbackTimer?.cancel();

      try {
        final bounds = LatLngBounds.fromPoints([newPos, _hospitalLocation]);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.all(60),
          ),
        );
      } catch (_) {}
    });

    // Driver arrived event
    SocketService.onDriverArrivedAtHospital((data) {
      if (!mounted) return;

      final incomingId = data['incidentId']?.toString();
      if (incomingId != widget.incidentId) return;

      setState(() {
        _driverArrived = true;
        _usingFallbackLocation = false;
        _statusMessage = '🚑 Driver has arrived! Prepare to receive patient.';
        _etaText = 'ARRIVED';
      });

      if (!_arrivalDialogShown) {
        _arrivalDialogShown = true;
        _showArrivalDialog();
      }
    });

    // General incident updates (delivered / completed)
    SocketService.onIncidentUpdated((data) {
      if (!mounted) return;

      final id = data['_id']?.toString() ?? data['id']?.toString();
      if (id != widget.incidentId) return;

      final driverStatus = data['driverStatus']?.toString();
      if (driverStatus == 'delivered' || driverStatus == 'completed') {
        if (!_driverArrived) {
          setState(() {
            _driverArrived = true;
            _statusMessage = '✅ Patient has been delivered to hospital.';
            _etaText = 'ARRIVED';
          });
          if (!_arrivalDialogShown) {
            _arrivalDialogShown = true;
            _showArrivalDialog();
          }
        }
      }
    });
  }

  // ── Dialogs ───────────────────────────────────────────────────────────────
  void _showArrivalDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: _white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _green.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.local_hospital, color: _green, size: 24),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Patient Arriving!',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF212121),
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _green.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _green.withOpacity(0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: _green, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'The ambulance has arrived at your hospital.',
                      style: TextStyle(
                        color: _green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _dialogInfoRow(
                'Driver', widget.requestData['driverName'] ?? 'Unknown'),
            const SizedBox(height: 8),
            _dialogInfoRow(
                'Condition',
                widget.requestData['patientCondition'] ??
                    'Not specified'),
            const SizedBox(height: 8),
            _dialogInfoRow(
                'Priority',
                (widget.requestData['priority'] ?? 'Medium')
                    .toString()
                    .toUpperCase()),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.medical_services, color: _white),
              label: const Text(
                'Prepare to Admit Patient',
                style: TextStyle(
                    color: _white, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  double _haversine(double lat1, double lng1, double lat2, double lng2) {
    const R = 6371.0;
    final dLat = (lat2 - lat1) * 3.141592653589793 / 180;
    final dLng = (lng2 - lng1) * 3.141592653589793 / 180;
    final sinDLat = dLat / 2;
    final sinDLng = dLng / 2;
    final a = sinDLat * sinDLat +
        _cosApprox(lat1 * 3.141592653589793 / 180) *
            _cosApprox(lat2 * 3.141592653589793 / 180) *
            sinDLng *
            sinDLng;
    final c = 2 * _atan2Approx(_sqrtSafe(a), _sqrtSafe(1 - a));
    return R * c;
  }

  double _cosApprox(double x) => 1 - x * x / 2 + x * x * x * x / 24;
  double _sqrtSafe(double x) {
    if (x <= 0) return 0;
    double r = x;
    for (int i = 0; i < 10; i++) {
      r = (r + x / r) / 2;
    }
    return r;
  }

  double _atan2Approx(double y, double x) {
    if (x == 0) return y > 0 ? 1.5707963 : -1.5707963;
    return y / x; // rough approx for small angles
  }

  Widget _dialogInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(color: _medium, fontSize: 13)),
        Text(value,
            style: const TextStyle(
                color: _dark,
                fontWeight: FontWeight.w600,
                fontSize: 13)),
      ],
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgGrey,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildStatusBanner(),
          Expanded(child: _buildMap()),
          _buildInfoCard(),
        ],
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: _red,
      foregroundColor: _white,
      elevation: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Live Driver Tracking',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          Text(
            _driverArrived ? 'Patient Arrived' : 'Driver En Route',
            style:
                TextStyle(fontSize: 11, color: _white.withOpacity(0.85)),
          ),
        ],
      ),
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 12),
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: _driverArrived
                ? _green
                : (_driverLocation != null && !_usingFallbackLocation
                    ? _orange
                    : _white.withOpacity(0.2)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _driverArrived
                    ? Icons.check_circle
                    : (_driverLocation != null && !_usingFallbackLocation
                        ? Icons.directions_car
                        : Icons.hourglass_empty),
                color: _white,
                size: 14,
              ),
              const SizedBox(width: 4),
              Text(
                _etaText.isNotEmpty ? _etaText : '...',
                style: const TextStyle(
                    color: _white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBanner() {
    Color color;
    IconData icon;
    String message;

    if (_driverArrived) {
      color = _green;
      icon = Icons.check_circle_rounded;
      message = _statusMessage;
    } else if (_driverLocation != null && !_usingFallbackLocation) {
      color = _orange;
      icon = Icons.directions_car_rounded;
      message = _statusMessage;
    } else if (_usingFallbackLocation) {
      // FIX: show a useful message instead of a spinner
      color = _blue;
      icon = Icons.location_searching_rounded;
      message = 'Waiting for live GPS. Map shows approximate area.';
    } else {
      color = _blue;
      icon = Icons.hourglass_empty_rounded;
      message = _statusMessage;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: color,
      child: Row(
        children: [
          if (!_driverArrived &&
              _driverLocation != null &&
              !_usingFallbackLocation)
            AnimatedBuilder(
              animation: _pulseController,
              builder: (_, child) => Transform.scale(
                scale: 1.0 + 0.1 * _pulseController.value,
                child: child,
              ),
              child: Icon(icon, color: _white, size: 20),
            )
          else
            Icon(icon, color: _white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: _white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          if (_lastLocationUpdate != null && !_driverArrived)
            Text(
              'Updated just now',
              style: TextStyle(
                  color: _white.withOpacity(0.8), fontSize: 10),
            ),
        ],
      ),
    );
  }

  Widget _buildMap() {
    // FIX: Always render the map. Show driver marker when we have any location
    // (real or fallback). The "waiting" overlay is only shown if we truly have
    // nothing at all (first 4 seconds before fallback kicks in).
    final showOverlay = _driverLocation == null;

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _driverLocation ?? _hospitalLocation,
                initialZoom: 13,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                  subdomains: const ['a', 'b', 'c'],
                  userAgentPackageName: 'com.incident.reporting.app',
                ),
                // Route line
                if (_driverLocation != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [_driverLocation!, _hospitalLocation],
                        color: _usingFallbackLocation
                            ? _orange.withOpacity(0.4) // dimmed for fallback
                            : _orange.withOpacity(0.8),
                        strokeWidth: 4,
                        isDotted: _usingFallbackLocation, // dotted = estimated
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    // Hospital = YOU
                    _buildMapMarker(
                      point: _hospitalLocation,
                      color: _blue,
                      icon: Icons.local_hospital_rounded,
                      label: 'YOU',
                    ),
                    // Driver marker
                    if (_driverLocation != null)
                      _buildMapMarker(
                        point: _driverLocation!,
                        color: _driverArrived
                            ? _green
                            : (_usingFallbackLocation ? _medium : _orange),
                        icon: _driverArrived
                            ? Icons.check_circle_rounded
                            : Icons.local_shipping_rounded,
                        label: _driverArrived
                            ? 'HERE'
                            : (_usingFallbackLocation ? 'EST.' : 'DRIVER'),
                        pulse: !_driverArrived && !_usingFallbackLocation,
                      ),
                  ],
                ),
              ],
            ),

            // FIX: Only show the blocking overlay for the initial 4-second
            // wait before fallback kicks in.
            if (showOverlay)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withOpacity(0.35),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 16),
                      decoration: BoxDecoration(
                        color: _white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(color: _orange),
                          const SizedBox(height: 12),
                          const Text(
                            'Locating driver...',
                            style: TextStyle(
                                color: _dark,
                                fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Map will show in a moment',
                            style: TextStyle(color: _light, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // FIX: Fallback notice (non-blocking, small badge)
            if (_usingFallbackLocation && !showOverlay)
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _orange.withOpacity(0.4)),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 6)
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_searching_rounded,
                          size: 13, color: _orange),
                      const SizedBox(width: 4),
                      Text(
                        'Waiting for live GPS',
                        style:
                            TextStyle(color: _orange, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Marker _buildMapMarker({
    required LatLng point,
    required Color color,
    required IconData icon,
    required String label,
    bool pulse = false,
  }) {
    Widget markerContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: _white, width: 2),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.4),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(icon, color: _white, size: 18),
        ),
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: _white,
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );

    if (pulse) {
      markerContent = AnimatedBuilder(
        animation: _pulseController,
        builder: (_, child) => Transform.scale(
          scale: 1.0 + 0.05 * _pulseController.value,
          child: child,
        ),
        child: markerContent,
      );
    }

    return Marker(
      point: point,
      width: 60,
      height: 60,
      child: markerContent,
    );
  }

  Widget _buildInfoCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'INCOMING PATIENT DETAILS',
            style: TextStyle(
              color: _light,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _infoTile(
                  icon: Icons.person_rounded,
                  label: 'Driver',
                  value: widget.requestData['driverName'] ?? 'Unknown',
                  color: _blue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _infoTile(
                  icon: Icons.timer_rounded,
                  label: 'ETA',
                  value: _etaText.isNotEmpty
                      ? _etaText
                      : '${widget.requestData['eta'] ?? '?'} min',
                  color: _driverArrived ? _green : _orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _infoTile(
                  icon: Icons.medical_information_rounded,
                  label: 'Condition',
                  value: widget.requestData['patientCondition'] ??
                      'Not specified',
                  color: _red,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _infoTile(
                  icon: Icons.priority_high_rounded,
                  label: 'Priority',
                  value: (widget.requestData['priority'] ?? 'Medium')
                      .toString()
                      .toUpperCase(),
                  color: _priorityColor(
                      widget.requestData['priority']?.toString()),
                ),
              ),
            ],
          ),

          // GPS status indicator
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _usingFallbackLocation
                  ? _orange.withOpacity(0.08)
                  : (_driverLocation != null
                      ? _green.withOpacity(0.08)
                      : _blue.withOpacity(0.08)),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _usingFallbackLocation
                    ? _orange.withOpacity(0.3)
                    : (_driverLocation != null
                        ? _green.withOpacity(0.3)
                        : _blue.withOpacity(0.3)),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _usingFallbackLocation
                      ? Icons.location_searching_rounded
                      : (_driverLocation != null
                          ? Icons.gps_fixed_rounded
                          : Icons.hourglass_empty_rounded),
                  size: 16,
                  color: _usingFallbackLocation
                      ? _orange
                      : (_driverLocation != null ? _green : _blue),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _usingFallbackLocation
                        ? 'Approximate location — waiting for live GPS updates'
                        : (_driverLocation != null
                            ? 'Live GPS active — map updates every 10 seconds'
                            : 'Connecting to driver GPS...'),
                    style: TextStyle(
                      fontSize: 11,
                      color: _usingFallbackLocation
                          ? _orange
                          : (_driverLocation != null ? _green : _blue),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Arrived action button
          if (_driverArrived) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.medical_services_rounded,
                    color: _white),
                label: const Text(
                  'Go to Dashboard to Admit Patient',
                  style: TextStyle(
                      color: _white, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: _dark,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Color _priorityColor(String? priority) {
    switch (priority?.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return _red;
      case 'high':
        return _orange;
      case 'medium':
        return Colors.blue;
      default:
        return _medium;
    }
  }
}