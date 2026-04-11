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
  String _statusMessage = 'Waiting for driver location...';
  String _etaText = '';
  DateTime? _lastLocationUpdate;

  // ── Hospital location (will be set from request data or default) ──────────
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

    // Try to set hospital location from request data
    final location = widget.requestData['location'];
    if (location != null && location is Map) {
      final coords = location['coordinates'];
      if (coords != null && coords is List && coords.length >= 2) {
        // GeoJSON is [lng, lat]
        _hospitalLocation = LatLng(
          (coords[1] as num).toDouble(),
          (coords[0] as num).toDouble(),
        );
      }
    }

    _initSocketListeners();
  }

  @override
  void dispose() {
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
        _lastLocationUpdate = DateTime.now();
        _statusMessage =
            'Driver ${widget.requestData['driverName'] ?? ''} is approaching...';

        // Recalculate ETA from current position
        final dist = _haversine(
          lat, lng,
          _hospitalLocation.latitude,
          _hospitalLocation.longitude,
        );
        final eta = (dist / 40 * 60).round();
        _etaText = '$eta min away';
      });

      // Pan map to show both driver and hospital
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
        _statusMessage = '🚑 Driver has arrived! Prepare to receive patient.';
        _etaText = 'ARRIVED';
      });

      if (!_arrivalDialogShown) {
        _arrivalDialogShown = true;
        _showArrivalDialog();
      }
    });

    // Also listen for general incident updates (delivered status)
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
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: _green, size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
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
    final a = _sin(dLat / 2) * _sin(dLat / 2) +
        _cos(lat1 * 3.141592653589793 / 180) *
            _cos(lat2 * 3.141592653589793 / 180) *
            _sin(dLng / 2) *
            _sin(dLng / 2);
    return R * 2 * _atan2(_sqrt(a), _sqrt(1 - a));
  }

  double _sin(double x) => x - x * x * x / 6;
  double _cos(double x) => 1 - x * x / 2;
  double _sqrt(double x) => x <= 0 ? 0 : x * x;
  double _atan2(double y, double x) => x > 0 ? y / x : 0;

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
            style:
                TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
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
                : (_driverLocation != null ? _orange : _white.withOpacity(0.2)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _driverArrived
                    ? Icons.check_circle
                    : (_driverLocation != null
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
    final color = _driverArrived
        ? _green
        : (_driverLocation != null ? _orange : _blue);
    final icon = _driverArrived
        ? Icons.check_circle_rounded
        : (_driverLocation != null
            ? Icons.directions_car_rounded
            : Icons.hourglass_empty_rounded);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: color,
      child: Row(
        children: [
          if (!_driverArrived && _driverLocation != null)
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
              _statusMessage,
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
                // Route line between driver and hospital
                if (_driverLocation != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [_driverLocation!, _hospitalLocation],
                        color: _orange.withOpacity(0.7),
                        strokeWidth: 4,
                        isDotted: true,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    // Hospital marker (YOU)
                    _buildMapMarker(
                      point: _hospitalLocation,
                      color: _blue,
                      icon: Icons.local_hospital_rounded,
                      label: 'YOU',
                    ),
                    // Driver marker (live)
                    if (_driverLocation != null)
                      _buildMapMarker(
                        point: _driverLocation!,
                        color: _driverArrived ? _green : _orange,
                        icon: _driverArrived
                            ? Icons.check_circle_rounded
                            : Icons.local_shipping_rounded,
                        label: _driverArrived ? 'HERE' : 'DRIVER',
                        pulse: !_driverArrived,
                      ),
                  ],
                ),
              ],
            ),

            // "No location yet" overlay
            if (_driverLocation == null)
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
                          const CircularProgressIndicator(
                              color: _orange),
                          const SizedBox(height: 12),
                          const Text(
                            'Waiting for driver location...',
                            style: TextStyle(
                                color: _dark,
                                fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Location updates every 10 seconds',
                            style:
                                TextStyle(color: _light, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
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