import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/services/driver_service.dart';
import 'package:incident_reporting_app/services/api_service.dart';
import 'package:incident_reporting_app/services/socket_service.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

// ─── Theme ────────────────────────────────────────────────────────────────────
const Color _red = Color(0xFFC62828);
const Color _redLight = Color(0xFFFFEBEE);
const Color _white = Colors.white;
const Color _bgGrey = Color(0xFFF5F5F5);
const Color _dark = Color(0xFF212121);
const Color _medium = Color(0xFF757575);
const Color _light = Color(0xFF9E9E9E);
const Color _border = Color(0xFFEEEEEE);
const Color _green = Color(0xFF2E7D32);
const Color _orange = Color(0xFFE65100);
const Color _blue = Color(0xFF1565C0);

// ─── Hospital Model ───────────────────────────────────────────────────────────
class NearbyHospital {
  final String? id;
  final String name;
  final double latitude;
  final double longitude;
  final double distance;
  final int etaMinutes;

  NearbyHospital({
    this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.distance,
    required this.etaMinutes,
  });

  factory NearbyHospital.fromJson(Map<String, dynamic> j) => NearbyHospital(
        id: j['id']?.toString(),
        name: j['name'] ?? 'Hospital',
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        distance: (j['distance'] as num).toDouble(),
        etaMinutes: (j['etaMinutes'] as num).toInt(),
      );

  LatLng get latLng => LatLng(latitude, longitude);
}

// ─── Screen ───────────────────────────────────────────────────────────────────
class DriverIncidentDetailScreen extends StatefulWidget {
  final Incident incident;
  final LatLng? currentLocation;
  final LatLng? driverLocation;
  final String? driverAddress;
  final Function(Incident, String, {String? hospital}) onStatusUpdate;


  const DriverIncidentDetailScreen({
    super.key,
    required this.incident,
    this.currentLocation,
    this.driverLocation,
    this.driverAddress,
    required this.onStatusUpdate,
  });

  @override
  State<DriverIncidentDetailScreen> createState() =>
      _DriverIncidentDetailScreenState();
}

class _DriverIncidentDetailScreenState
    extends State<DriverIncidentDetailScreen> with TickerProviderStateMixin {
  // ── State ──────────────────────────────────────────────────────────────────
  late MapController _mapController;
  bool _isLoading = false;

  // Current live driver status (may differ from widget.incident if updated)
  late String _currentStatus;

  // Nearby hospitals (fetched when driver arrives at scene)
  List<NearbyHospital> _nearbyHospitals = [];
  NearbyHospital? _selectedHospital;
  bool _loadingHospitals = false;
  bool _hospitalsLoaded = false;

  // Hospital request state
  bool _hospitalRequestPending = false;
  String? _requestedHospitalName;
  Map<String, dynamic>? _hospitalResponse;

  // Route polylines
  List<LatLng> _routeToIncident = []; // driver → incident
  List<LatLng> _routeToHospital = []; // incident → hospital
  Timer? _locationBroadcastTimer;

  // Which route is active on map
  _RouteMode _routeMode = _RouteMode.toIncident;

  // Map animation
  late AnimationController _pulseController;

  // ── Init / Dispose ─────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _currentStatus = widget.incident.driverStatus ?? 'assigned';
    _mapController = MapController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: _red,
      statusBarIconBrightness: Brightness.light,
    ));

    WidgetsBinding.instance.addPostFrameCallback((_) => _initMap());
    _initHospitalResponseListener();
  }

  @override
  void dispose() {
    _stopLocationBroadcast();
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _initHospitalResponseListener() {
    SocketService.onHospitalResponse((data) {
      if (!mounted) return;

      // Close any open dialogs
      Navigator.of(context, rootNavigator: true).pop();

      setState(() {
        _hospitalRequestPending = false;
        _hospitalResponse = data;
      });

      if (data['response'] == 'accepted') {
        _showHospitalAcceptedDialog(data);
      } else {
        _showHospitalRejectedDialog(data);
      }
    });
  }

  void _startLocationBroadcast() {
  _locationBroadcastTimer?.cancel();
  _locationBroadcastTimer = Timer.periodic(const Duration(seconds: 10), (_) {
    final pos = widget.currentLocation ?? widget.driverLocation;
    if (pos != null && mounted) {
      SocketService.emitDriverLocation(
        widget.incident.id,
        pos.latitude,
        pos.longitude,
      );
    }
  });
  print('📍 Started location broadcast for incident: ${widget.incident.id}');
}

void _stopLocationBroadcast() {
  _locationBroadcastTimer?.cancel();
  _locationBroadcastTimer = null;
  print('📍 Stopped location broadcast');
}

  // ── Map helpers ────────────────────────────────────────────────────────────
  void _initMap() {
    final driverPos = widget.currentLocation ?? widget.driverLocation;
    final incidentPos = _incidentLatLng;

    if (driverPos != null) {
      _routeToIncident = [driverPos, incidentPos];
      _fitBounds([driverPos, incidentPos]);
    }
    if (mounted) setState(() {});
  }

  void _fitBounds(List<LatLng> points) {
    try {
      final bounds = LatLngBounds.fromPoints(points);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(60),
        ),
      );
    } catch (_) {}
  }

  LatLng get _incidentLatLng {
    final loc = widget.incident.location;
    if (loc != null) {
      if (loc.latitude != null && loc.longitude != null) {
        return LatLng(loc.latitude!, loc.longitude!);
      }
      if (loc.coordinates != null && loc.coordinates!.length >= 2) {
        return LatLng(loc.coordinates![1], loc.coordinates![0]);
      }
    }
    return const LatLng(24.8607, 67.0011);
  }

  // ── Nearest Hospitals ──────────────────────────────────────────────────────
  Future<void> _fetchNearestHospitals() async {
    if (_hospitalsLoaded) {
      _showHospitalPickerSheet();
      return;
    }

    final pos = _incidentLatLng;
    setState(() => _loadingHospitals = true);

    try {
      final response = await ApiService.get(
        '/incidents/nearest-hospitals?lat=${pos.latitude}&lng=${pos.longitude}&limit=3',
      );

      if (response['success'] == true) {
        // ApiService wraps the full server response inside response['data']
        // so the actual list is at response['data']['data']
        final responseData = response['data'];

        List<dynamic> hospitalList = [];
        if (responseData is Map && responseData['data'] is List) {
          hospitalList = responseData['data'] as List;
        } else if (responseData is List) {
          hospitalList = responseData;
        }

        final list = hospitalList
            .map((e) => NearbyHospital.fromJson(Map<String, dynamic>.from(e)))
            .toList();

        setState(() {
          _nearbyHospitals = list;
          _hospitalsLoaded = true;
          _loadingHospitals = false;
        });
        _showHospitalPickerSheet();
      } else {
        setState(() => _loadingHospitals = false);
        _showError('Could not fetch nearby hospitals');
      }
    } catch (e) {
      setState(() => _loadingHospitals = false);
      _showError('Error: $e');
    }
  }

  Future<void> _requestHospital(NearbyHospital hospital) async {
    setState(() {
      _isLoading = true;
      _hospitalRequestPending = true;
      _requestedHospitalName = hospital.name;
    });

    try {
      final result = await DriverService.requestHospitalAssignment(
        widget.incident.id,
        hospitalId: hospital.id ?? hospital.name, // Fallback to name if ID is not available
        hospitalName: hospital.name,
        eta: hospital.etaMinutes.toString(),
        distance: hospital.distance.toString(),
      );

      if (result['success']) {
        _showSuccess('Request sent to ${hospital.name}');

        // Show waiting dialog
        if (mounted) {
          _showWaitingForHospitalDialog(hospital);
        }
      } else {
        setState(() {
          _isLoading = false;
          _hospitalRequestPending = false;
        });
        _showError('Failed to send request: ${result['error']}');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _hospitalRequestPending = false;
      });
      _showError('Error: $e');
    } finally {
      if (mounted && !_hospitalRequestPending) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showWaitingForHospitalDialog(NearbyHospital hospital) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          backgroundColor: _white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _orange.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.local_hospital, color: _orange),
              ),
              const SizedBox(width: 12),
              const Text('Waiting for Hospital'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: _red),
              const SizedBox(height: 16),
              Text(
                'Waiting for ${hospital.name} to respond...',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text(
                'ETA: ${hospital.etaMinutes} minutes',
                style: TextStyle(color: _medium),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _cancelRequest();
              },
              child: const Text('Cancel Request'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancelRequest() async {
    setState(() {
      _hospitalRequestPending = false;
      _isLoading = false;
    });
    // You might want to add an API call to cancel the request here
    _showSnackBar('Request cancelled', _orange);
  }

  void _showHospitalAcceptedDialog(Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _green.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle, color: _green),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Hospital Accepted!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Hospital', data['hospitalName'] ?? 'Unknown'),
            if (data['bedNumber'] != null && data['bedNumber'].toString().isNotEmpty)
              _buildDetailRow('Bed Number', data['bedNumber'].toString()),
            if (data['doctorName'] != null && data['doctorName'].toString().isNotEmpty)
              _buildDetailRow('Doctor', data['doctorName'].toString()),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _bgGrey,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Please proceed to the hospital immediately.',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (_selectedHospital != null) {
                _openNavigation(destination: _selectedHospital!.latLng);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: _white,
            ),
            child: const Text('Navigate to Hospital'),
          ),
        ],
      ),
    );
  }

  void _showHospitalRejectedDialog(Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.cancel, color: _red),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Hospital Rejected',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Hospital', data['hospitalName'] ?? 'Unknown'),
            _buildDetailRow('Reason', data['reason'] ?? 'No reason provided'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _fetchNearestHospitals(); // Show hospital picker again
            },
            child: const Text('Try Another Hospital'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(color: _medium, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: _dark, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _showHospitalPickerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _HospitalPickerSheet(
        hospitals: _nearbyHospitals,
        selected: _selectedHospital,
        onSelect: (h) {
          Navigator.pop(context);
          setState(() {
            _selectedHospital = h;
            _routeMode = _RouteMode.toHospital;
            _routeToHospital = [_incidentLatLng, h.latLng];
          });
          _fitBounds([_incidentLatLng, h.latLng]);

          // Ask for confirmation before sending request
          _showHospitalConfirmationDialog(h);
        },
      ),
    );
  }

  void _showHospitalConfirmationDialog(NearbyHospital hospital) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _blue.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.local_hospital, color: _blue),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Confirm Hospital',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hospital: ${hospital.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Distance: ${hospital.distance} km • ETA: ${hospital.etaMinutes} min'),
            const SizedBox(height: 16),
            const Text(
              'Send a request to this hospital? They will need to accept before you proceed.',
              style: TextStyle(color: _medium),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _requestHospital(hospital);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _blue,
              foregroundColor: _white,
            ),
            child: const Text('Send Request'),
          ),
        ],
      ),
    );
  }

  void _showHospitalSelectedBanner(NearbyHospital h) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.local_hospital_rounded, color: _white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${h.name} selected • ${h.distance.toStringAsFixed(1)} km • ${h.etaMinutes} min',
                style: const TextStyle(color: _white),
              ),
            ),
          ],
        ),
        backgroundColor: _blue,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ── Status Updates ─────────────────────────────────────────────────────────
  Future<void> _updateStatus(String newStatus) async {
  setState(() => _isLoading = true);
  try {
    String? hospitalName;
    if (newStatus == 'transporting' || newStatus == 'delivered') {
      if (_selectedHospital == null) {
        setState(() => _isLoading = false);
        _showError('Please select a hospital first');
        await _fetchNearestHospitals();
        return;
      }
      hospitalName = _selectedHospital!.name;
    }

    final result = await DriverService.updateDriverWorkflowStatus(
      widget.incident.id,
      newStatus,
      hospital: hospitalName,
      patientCondition: 'Patient in transit',
    );

    if (result['success'] == true) {
      setState(() => _currentStatus = newStatus);
      widget.onStatusUpdate(widget.incident, newStatus, hospital: hospitalName);

      // ✅ START broadcasting when transporting
      if (newStatus == 'transporting') {
        _startLocationBroadcast();
      }

      // ✅ STOP broadcasting and emit arrival when delivered
      if (newStatus == 'delivered' || newStatus == 'completed') {
        _stopLocationBroadcast();
        if (_selectedHospital != null) {
          SocketService.emitDriverArrivedAtHospital(
            widget.incident.id,
            _selectedHospital!.name,
          );
        }
        _showSuccess('Case delivered to ${hospitalName ?? 'hospital'}!');
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) Navigator.pop(context);
      } else {
        _showSuccess(_statusSuccessMessage(newStatus));
      }
    } else {
      _showError(result['error'] ?? 'Failed to update status');
    }
  } catch (e) {
    _showError('Error: $e');
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}
  String _statusSuccessMessage(String status) {
    switch (status) {
      case 'arrived':
        return 'Marked as arrived at scene';
      case 'transporting':
        return 'Transport started';
      case 'delivered':
        return 'Patient delivered!';
      default:
        return 'Status updated';
    }
  }

  // ── Open in external maps app ──────────────────────────────────────────────
  Future<void> _openNavigation({LatLng? destination}) async {
    final dest = destination ?? _incidentLatLng;
    final origin = widget.currentLocation ?? widget.driverLocation;

    String url;
    if (origin != null) {
      url = 'https://www.google.com/maps/dir/?api=1'
          '&origin=${origin.latitude},${origin.longitude}'
          '&destination=${dest.latitude},${dest.longitude}'
          '&travelmode=driving';
    } else {
      url = 'https://www.google.com/maps/search/?api=1'
          '&query=${dest.latitude},${dest.longitude}';
    }

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _showError('Could not open maps');
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgGrey,
      appBar: _buildAppBar(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _red))
          : CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _buildMapSection()),
                SliverToBoxAdapter(child: _buildStatusBanner()),
                SliverToBoxAdapter(child: _buildIncidentInfo()),
                SliverToBoxAdapter(child: _buildTimeline()),
                SliverToBoxAdapter(child: _buildActionButtons()),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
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
          const Text('Incident Details',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          Text(
            _statusLabel(_currentStatus),
            style: TextStyle(fontSize: 11, color: _white.withOpacity(0.8)),
          ),
        ],
      ),
      actions: [
        if (_selectedHospital != null)
          IconButton(
            tooltip: 'Navigate to hospital',
            icon: const Icon(Icons.local_hospital_rounded),
            onPressed: () => _openNavigation(destination: _selectedHospital!.latLng),
          ),
        IconButton(
          tooltip: 'Navigate to incident',
          icon: const Icon(Icons.navigation_rounded),
          onPressed: () => _openNavigation(),
        ),
      ],
    );
  }

  // ── Map ────────────────────────────────────────────────────────────────────
  Widget _buildMapSection() {
    final driverPos = widget.currentLocation ?? widget.driverLocation;

    return Container(
      height: 300,
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 15,
              offset: const Offset(0, 5))
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: driverPos ?? _incidentLatLng,
                initialZoom: 13,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                  subdomains: const ['a', 'b', 'c'],
                  userAgentPackageName: 'com.incident.reporting.app',
                ),
                // Route lines
                PolylineLayer(polylines: _buildPolylines()),
                // Markers
                MarkerLayer(markers: _buildMarkers(driverPos)),
              ],
            ),
            // Map toggle — top left
            Positioned(
              top: 10,
              left: 10,
              child: _buildMapToggle(),
            ),
            // Distance/ETA — bottom right
            Positioned(
              bottom: 10,
              right: 10,
              child: _buildDistanceEtaChip(driverPos),
            ),
          ],
        ),
      ),
    );
  }

  List<Polyline> _buildPolylines() {
    final polylines = <Polyline>[];

    if (_routeMode == _RouteMode.toIncident && _routeToIncident.isNotEmpty) {
      polylines.add(Polyline(
        points: _routeToIncident,
        color: _red,
        strokeWidth: 4,
        isDotted: false,
      ));
    }
    if (_routeMode == _RouteMode.toHospital && _routeToHospital.isNotEmpty) {
      polylines.add(Polyline(
        points: _routeToHospital,
        color: _blue,
        strokeWidth: 4,
      ));
    }
    return polylines;
  }

  List<Marker> _buildMarkers(LatLng? driverPos) {
    final markers = <Marker>[];

    // Driver marker
    if (driverPos != null) {
      markers.add(_buildMarker(
        point: driverPos,
        color: _red,
        icon: Icons.local_shipping_rounded,
        label: 'YOU',
      ));
    }

    // Incident marker
    markers.add(_buildMarker(
      point: _incidentLatLng,
      color: _orange,
      icon: Icons.warning_amber_rounded,
      label: 'INC',
    ));

    // Hospital marker (when route to hospital is active)
    if (_selectedHospital != null && _routeMode == _RouteMode.toHospital) {
      markers.add(_buildMarker(
        point: _selectedHospital!.latLng,
        color: _blue,
        icon: Icons.local_hospital_rounded,
        label: 'HOSP',
      ));
    }

    return markers;
  }

  Marker _buildMarker({
    required LatLng point,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Marker(
      point: point,
      width: 56,
      height: 56,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: _white, width: 2),
              boxShadow: [
                BoxShadow(
                    color: color.withOpacity(0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 3))
              ],
            ),
            child: Icon(icon, color: _white, size: 18),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(label,
                style: const TextStyle(
                    color: _white, fontSize: 7, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildMapToggle() {
    if (_selectedHospital == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 6)
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleChip('To Scene', _RouteMode.toIncident, _orange),
          const SizedBox(width: 6),
          _toggleChip('To Hospital', _RouteMode.toHospital, _blue),
        ],
      ),
    );
  }

  Widget _toggleChip(String label, _RouteMode mode, Color color) {
    final isActive = _routeMode == mode;
    return GestureDetector(
      onTap: () {
        setState(() => _routeMode = mode);
        if (mode == _RouteMode.toIncident && _routeToIncident.isNotEmpty) {
          _fitBounds(_routeToIncident);
        }
        if (mode == _RouteMode.toHospital && _routeToHospital.isNotEmpty) {
          _fitBounds(_routeToHospital);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? _white : _medium,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildDistanceEtaChip(LatLng? driverPos) {
    LatLng? from;
    LatLng? to;
    String destLabel = 'Scene';

    if (_routeMode == _RouteMode.toHospital && _selectedHospital != null) {
      from = _incidentLatLng;
      to = _selectedHospital!.latLng;
      destLabel = _selectedHospital!.name;
    } else if (driverPos != null) {
      from = driverPos;
      to = _incidentLatLng;
    }

    if (from == null || to == null) return const SizedBox.shrink();

    final dist = _haversineFlutter(
        from.latitude, from.longitude, to.latitude, to.longitude);
    final eta = (dist / 40 * 60).round();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('${dist.toStringAsFixed(1)} km',
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 14, color: _dark)),
          Text('ETA $eta min',
              style: const TextStyle(color: _light, fontSize: 11)),
          Text('to $destLabel',
              style: TextStyle(
                  color: _routeMode == _RouteMode.toHospital ? _blue : _orange,
                  fontSize: 10,
                  fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  // ── Status Banner ──────────────────────────────────────────────────────────
  Widget _buildStatusBanner() {
    Color bannerColor;
    IconData bannerIcon;
    String bannerMessage;

    if (_hospitalRequestPending) {
      bannerColor = _orange;
      bannerIcon = Icons.hourglass_empty_rounded;
      bannerMessage = 'Waiting for $_requestedHospitalName to respond...';
    } else if (_hospitalResponse != null && _hospitalResponse!['response'] == 'accepted') {
      bannerColor = _green;
      bannerIcon = Icons.check_circle_rounded;
      bannerMessage = 'Hospital accepted! Proceed to ${_selectedHospital?.name}';
    } else {
      final config = _statusBannerConfig(_currentStatus);
      bannerColor = config.color;
      bannerIcon = config.icon;
      bannerMessage = config.message;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bannerColor.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: bannerColor.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          Icon(bannerIcon, color: bannerColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              bannerMessage,
              style: TextStyle(
                  color: bannerColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13),
            ),
          ),
          if (_selectedHospital != null &&
              (_currentStatus == 'arrived' ||
                  _currentStatus == 'transporting') &&
              !_hospitalRequestPending)
            GestureDetector(
              onTap: () =>
                  _openNavigation(destination: _selectedHospital!.latLng),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _blue,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.navigation_rounded, color: _white, size: 14),
                    SizedBox(width: 4),
                    Text('Navigate',
                        style: TextStyle(color: _white, fontSize: 11)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Incident Info ──────────────────────────────────────────────────────────
  Widget _buildIncidentInfo() {
    final inc = widget.incident;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: _redLight, borderRadius: BorderRadius.circular(12)),
                child: Icon(_categoryIcon(inc.category),
                    color: _red, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(inc.category ?? 'Incident',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _dark)),
                    const SizedBox(height: 4),
                    _priorityBadge(inc.priority),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _infoRow(Icons.location_on_rounded,
              'Location', inc.location?.address ?? 'Unknown'),
          const SizedBox(height: 10),
          _infoRow(Icons.description_rounded,
              'Description', inc.description ?? 'No description'),
          if (inc.patientStatus?.condition != null) ...[
            const SizedBox(height: 10),
            _infoRow(Icons.medical_information_rounded,
                'Patient Condition', inc.patientStatus!.condition!),
          ],
          if (_selectedHospital != null) ...[
            const SizedBox(height: 10),
            _infoRow(Icons.local_hospital_rounded,
                'Selected Hospital',
                '${_selectedHospital!.name} (${_selectedHospital!.distance.toStringAsFixed(1)} km)'),
          ],
          if (_hospitalRequestPending) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _orange.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(_orange),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Waiting for hospital approval...',
                      style: TextStyle(color: _orange, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Timeline ───────────────────────────────────────────────────────────────
  Widget _buildTimeline() {
    final steps = [
      _TimelineStep('Assigned', 'assigned', Icons.assignment_rounded),
      _TimelineStep('Start Ride', 'en_route', Icons.local_shipping_rounded),
      _TimelineStep('Arrived at Scene', 'arrived', Icons.location_on_rounded),
      _TimelineStep('Hospital Route', 'hospital_route',
          Icons.local_hospital_rounded),
      _TimelineStep('Transporting', 'transporting', Icons.directions_car_rounded),
      _TimelineStep('Case Delivered', 'delivered', Icons.check_circle_rounded),
    ];

    final activeIndex = _timelineIndex(_currentStatus);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('JOURNEY PROGRESS',
              style: TextStyle(
                  color: _light,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5)),
          const SizedBox(height: 16),
          ...steps.asMap().entries.map((e) {
            final i = e.key;
            final step = e.value;
            final done = i < activeIndex;
            final active = i == activeIndex;
            return _timelineTile(
              step: step,
              done: done,
              active: active,
              isFirst: i == 0,
              isLast: i == steps.length - 1,
            );
          }),
        ],
      ),
    );
  }

  Widget _timelineTile({
    required _TimelineStep step,
    required bool done,
    required bool active,
    required bool isFirst,
    required bool isLast,
  }) {
    final color = done
        ? _green
        : active
            ? _red
            : _border;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Line + dot column
        SizedBox(
          width: 24,
          child: Column(
            children: [
              if (!isFirst)
                Container(width: 2, height: 16, color: done ? _green : _border),
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: done ? _green : (active ? _red : _white),
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 2),
                ),
                child: done
                    ? const Icon(Icons.check, size: 10, color: _white)
                    : (active
                        ? const Icon(Icons.circle, size: 6, color: _white)
                        : null),
              ),
              if (!isLast)
                Container(width: 2, height: 32, color: done ? _green : _border),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 0),
          child: Row(
            children: [
              Icon(step.icon,
                  size: 16,
                  color: done ? _green : (active ? _red : _light)),
              const SizedBox(width: 6),
              Text(
                step.label,
                style: TextStyle(
                  color: done ? _green : (active ? _red : _light),
                  fontSize: 13,
                  fontWeight: active ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              if (active) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: _red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text('CURRENT',
                      style: TextStyle(
                          color: _red,
                          fontSize: 9,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ── Action Buttons ─────────────────────────────────────────────────────────
  Widget _buildActionButtons() {
    return Container(
      margin: const EdgeInsets.all(16),
      child: Column(
        children: [
          // ── ASSIGNED → Start Ride ──────────────────────────────────────
          if (_currentStatus == 'assigned' || _currentStatus == 'pending_acceptance')
            _actionBtn(
              label: 'Start Ride to Scene',
              icon: Icons.local_shipping_rounded,
              color: _orange,
              subtitle: 'Navigate to incident location',
              onTap: () => _updateStatus('arrived'),
            ),

          // ── ARRIVED → Enable Hospital Route ───────────────────────────
          if (_currentStatus == 'arrived') ...[
            if (_hospitalRequestPending) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _orange),
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(_orange),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Waiting for Hospital',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            'Request sent to $_requestedHospitalName',
                            style: TextStyle(color: _medium, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              _actionBtn(
                label: 'Enable Hospital Route',
                icon: Icons.local_hospital_rounded,
                color: _blue,
                subtitle: _loadingHospitals
                    ? 'Finding nearby hospitals...'
                    : (_selectedHospital != null
                        ? 'Change hospital (${_selectedHospital!.name})'
                        : 'Find nearest hospitals'),
                loading: _loadingHospitals,
                onTap: _loadingHospitals ? null : _fetchNearestHospitals,
              ),
              if (_selectedHospital != null) ...[
                const SizedBox(height: 12),
                _actionBtn(
                  label: 'Start Transport to Hospital',
                  icon: Icons.directions_car_rounded,
                  color: Colors.purple,
                  subtitle:
                      '${_selectedHospital!.name} • ${_selectedHospital!.etaMinutes} min',
                  onTap: () => _updateStatus('transporting'),
                ),
              ],
            ],
          ],

          // ── TRANSPORTING → Case Delivered ─────────────────────────────
          if (_currentStatus == 'transporting')
            _actionBtn(
              label: 'Case Delivered',
              icon: Icons.check_circle_rounded,
              color: _green,
              subtitle: _selectedHospital != null
                  ? 'Patient delivered to ${_selectedHospital!.name}'
                  : 'Mark patient as delivered',
              onTap: () => _updateStatus('delivered'),
            ),

          // ── DELIVERED → Complete ───────────────────────────────────────
          if (_currentStatus == 'delivered')
            _actionBtn(
              label: 'Complete Mission',
              icon: Icons.task_alt_rounded,
              color: Colors.teal,
              subtitle: 'Mark incident as fully completed',
              onTap: () => _updateStatus('completed'),
            ),

          // Navigate button (always shown when hospital selected and not pending)
          if (_selectedHospital != null && !_hospitalRequestPending) ...[
            const SizedBox(height: 12),
            _outlineBtn(
              label: 'Navigate to ${_selectedHospital!.name}',
              icon: Icons.navigation_rounded,
              color: _blue,
              onTap: () => _openNavigation(destination: _selectedHospital!.latLng),
            ),
          ],
        ],
      ),
    );
  }

  Widget _actionBtn({
    required String label,
    required IconData icon,
    required Color color,
    String? subtitle,
    bool loading = false,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: onTap == null ? color.withOpacity(0.5) : color,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: color.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: _white, strokeWidth: 2))
                  : Icon(icon, color: _white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: _white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            color: _white.withOpacity(0.8), fontSize: 12)),
                  ],
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                color: _white.withOpacity(0.7), size: 16),
          ],
        ),
      ),
    );
  }

  Widget _outlineBtn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w600, fontSize: 14)),
          ],
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  BoxDecoration _cardDecoration() => BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 4))
        ],
      );

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration:
              BoxDecoration(color: _bgGrey, borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 16, color: _medium),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(color: _light, fontSize: 11)),
              const SizedBox(height: 2),
              Text(value,
                  style: const TextStyle(color: _dark, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _priorityBadge(String? priority) {
    final color = _priorityColor(priority);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        (priority ?? 'MEDIUM').toUpperCase(),
        style: TextStyle(
            color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }

  IconData _categoryIcon(String? c) {
    switch (c?.toLowerCase()) {
      case 'accident':
        return Icons.car_crash_rounded;
      case 'fire':
        return Icons.fire_truck_rounded;
      case 'medical':
        return Icons.medical_services_rounded;
      default:
        return Icons.warning_amber_rounded;
    }
  }

  Color _priorityColor(String? p) {
    switch (p?.toLowerCase()) {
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

  String _statusLabel(String s) {
    switch (s) {
      case 'pending_acceptance':
        return 'Awaiting your response';
      case 'assigned':
        return 'Ready to start ride';
      case 'arrived':
        return 'Arrived at scene';
      case 'transporting':
        return 'Transporting patient';
      case 'delivered':
        return 'Patient delivered';
      case 'completed':
        return 'Mission complete';
      default:
        return s;
    }
  }

  int _timelineIndex(String s) {
    switch (s) {
      case 'pending_acceptance':
      case 'assigned':
        return 0;
      case 'arrived':
        return 2;
      case 'transporting':
        return 4;
      case 'delivered':
        return 5;
      case 'completed':
        return 6;
      default:
        return 0;
    }
  }

  _StatusBannerConfig _statusBannerConfig(String s) {
    switch (s) {
      case 'assigned':
      case 'pending_acceptance':
        return _StatusBannerConfig(_orange, Icons.local_shipping_rounded,
            'Tap "Start Ride" to navigate to the incident scene.');
      case 'arrived':
        return _StatusBannerConfig(_blue, Icons.local_hospital_rounded,
            'Tap "Enable Hospital Route" to find the nearest hospital.');
      case 'transporting':
        return _StatusBannerConfig(
            Colors.purple,
            Icons.directions_car_rounded,
            'Patient on board. Navigate to ${_selectedHospital?.name ?? "hospital"}.');
      case 'delivered':
        return _StatusBannerConfig(_green, Icons.check_circle_rounded,
            'Patient delivered! Tap "Complete Mission" to close.');
      default:
        return _StatusBannerConfig(_medium, Icons.info_rounded, '');
    }
  }

  double _haversineFlutter(
      double lat1, double lng1, double lat2, double lng2) {
    const R = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLng = (lng2 - lng1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLng / 2) *
            sin(dLng / 2);
    return R * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: _red,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.check_circle, color: _white, size: 18),
        const SizedBox(width: 8),
        Text(msg),
      ]),
      backgroundColor: _green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  void _showSnackBar(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }
}

// ─── Hospital Picker Bottom Sheet ─────────────────────────────────────────────
class _HospitalPickerSheet extends StatelessWidget {
  final List<NearbyHospital> hospitals;
  final NearbyHospital? selected;
  final void Function(NearbyHospital) onSelect;

  const _HospitalPickerSheet({
    required this.hospitals,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: _border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Nearest Hospitals',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: _dark)),
          const SizedBox(height: 4),
          const Text('Select a hospital to route to',
              style: TextStyle(color: _light, fontSize: 13)),
          const SizedBox(height: 16),
          ...hospitals.asMap().entries.map((e) {
            final i = e.key;
            final h = e.value;
            final isSelected = selected?.name == h.name;
            return _HospitalTile(
              hospital: h,
              rank: i + 1,
              isSelected: isSelected,
              isClosest: i == 0,
              onTap: () => onSelect(h),
            );
          }),
        ],
      ),
    );
  }
}

class _HospitalTile extends StatelessWidget {
  final NearbyHospital hospital;
  final int rank;
  final bool isSelected;
  final bool isClosest;
  final VoidCallback onTap;

  const _HospitalTile({
    required this.hospital,
    required this.rank,
    required this.isSelected,
    required this.isClosest,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? _blue.withOpacity(0.08)
              : (isClosest ? _green.withOpacity(0.05) : _bgGrey),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? _blue
                : (isClosest ? _green.withOpacity(0.4) : _border),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            // Rank badge
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isClosest ? _green : (isSelected ? _blue : _medium),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text('#$rank',
                    style: const TextStyle(
                        color: _white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(hospital.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: _dark)),
                      ),
                      if (isClosest)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _green,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('NEAREST',
                              style: TextStyle(
                                  color: _white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.straighten_rounded, size: 13, color: _medium),
                      const SizedBox(width: 4),
                      Text('${hospital.distance.toStringAsFixed(1)} km',
                          style:
                              const TextStyle(color: _medium, fontSize: 12)),
                      const SizedBox(width: 12),
                      Icon(Icons.timer_rounded, size: 13, color: _medium),
                      const SizedBox(width: 4),
                      Text('${hospital.etaMinutes} min',
                          style:
                              const TextStyle(color: _medium, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: isSelected ? _blue : _light,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Supporting types ─────────────────────────────────────────────────────────
enum _RouteMode { toIncident, toHospital }

class _TimelineStep {
  final String label;
  final String statusKey;
  final IconData icon;
  _TimelineStep(this.label, this.statusKey, this.icon);
}

class _StatusBannerConfig {
  final Color color;
  final IconData icon;
  final String message;
  _StatusBannerConfig(this.color, this.icon, this.message);
}