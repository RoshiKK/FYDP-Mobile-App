import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/screens/assignment_countdown.dart';
import 'package:incident_reporting_app/screens/driver_tracking_screen.dart';
import 'package:incident_reporting_app/services/api_service.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:incident_reporting_app/services/dashboard_service.dart';
import 'package:incident_reporting_app/services/auth_service.dart';
import 'package:incident_reporting_app/services/state_persistence_service.dart';
import 'package:incident_reporting_app/services/driver_service.dart';
import 'package:incident_reporting_app/services/socket_service.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:flutter_animate/flutter_animate.dart';

// Theme Constants (Matching Department/Admin)
const Color primaryRed = Color(0xFFC62828);
const Color primaryRedLight = Color(0xFFFFEBEE);
const Color primaryRedExtraLight = Color(0xFFFFF5F5);
const Color white = Colors.white;
const Color backgroundGrey = Color(0xFFF5F5F5);
const Color textDark = Color(0xFF212121);
const Color textMedium = Color(0xFF757575);
const Color textLight = Color(0xFF9E9E9E);
const Color borderLight = Color(0xFFEEEEEE);
const Color successGreen = Color(0xFF2E7D32);
const Color warningOrange = Color(0xFFE65100);

class DriverScreen extends StatefulWidget {
  const DriverScreen({super.key});

  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _animController;
  bool _isLoading = false;
  int _currentTabIndex = 0;
  String? _selectedHospital;

  // Socket notification banners
  bool _showNewIncidentBanner = false;
  Map<String, dynamic>? _newIncidentData;
  
  bool _showAssignmentBanner = false;
  Map<String, dynamic>? _assignmentData;

  Map<String, dynamic> driverStats = {};
  List<Incident> pendingIncidents = [];
  List<Incident> activeIncidents = [];
  List<Incident> completedIncidents = [];
  Map<String, dynamic>? currentUser;
  String? currentDriverId;

  // Map related variables
  LatLng? _currentLocation;
  late MapController _mapController;
  bool _isGettingLocation = false;
  String _location = "Getting location...";
  String _exactAddress = "Fetching address...";
  double? _latitude;
  double? _longitude;
  double? _driverLatitude;
  double? _driverLongitude;
  String _driverAddress = "Loading driver location...";
  LatLng? _driverLocation;

  // Track progress state for each incident
  final Map<String, DriverIncidentProgress> _incidentProgress = {};

  // ✅ Tracks assignedAt per incident for countdown widget
  final Map<String, DateTime> _assignedAtMap = {};

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _mapController = MapController();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: primaryRed,
      statusBarIconBrightness: Brightness.light,
    ));

    _initializeDriverData();
  }

  void _initSocketListeners() {
  print('🔌 Initializing socket listeners for driver: $currentDriverId');
  
  // First, remove any existing listeners to avoid duplicates
  SocketService.removeTimerListeners();
  
  // Clear old listeners before re-registering
  SocketService.onIncidentAssigned((data) {
    print('🚨🚨🚨 INCIDENT ASSIGNED TO DRIVER! 🚨🚨🚨');
    print('📦 Full data received: $data');
    print('📦 Data type: ${data.runtimeType}');
    print('📦 Keys: ${data.keys}');

    if (!mounted) {
      print('❌ Widget not mounted, ignoring');
      return;
    }

    try {
      // Handle different possible data structures
      dynamic incidentData;
      if (data['incident'] != null) {
        incidentData = data['incident'];
        print('📦 Using nested incident data');
      } else {
        incidentData = data;
        print('📦 Using top-level data as incident');
      }

      print('📦 Incident data type: ${incidentData.runtimeType}');
      
      final incident = Incident.fromJson(incidentData);
      
      print('✅ Successfully parsed incident: ${incident.id}');
      print('📍 Category: ${incident.category}');
      print('📍 Status: ${incident.status}');
      print('📍 Driver Status: ${incident.driverStatus}');
      
      setState(() {
        _newIncidentData = {
          'incident': incident,
          'eta': data['eta']?.toString() ?? 'Calculating...',
          'distance': data['distance']?.toString() ?? 'Unknown',
        };
        _showNewIncidentBanner = true;

        // Add to pending incidents if status is pending_acceptance
        if (incident.driverStatus == 'pending_acceptance' &&
            !pendingIncidents.any((i) => i.id == incident.id)) {
          print('➕ Adding incident to pending list');
          pendingIncidents.insert(0, incident);
        } else {
          print('ℹ️ Incident already in list or wrong status: ${incident.driverStatus}');
        }
      });

      _triggerVibration(type: 'heavy');

      // Auto-hide banner after 30 seconds
      Future.delayed(const Duration(seconds: 30), () {
        if (mounted && _showNewIncidentBanner) {
          setState(() => _showNewIncidentBanner = false);
        }
      });
      
    } catch (e, stack) {
      print('❌❌❌ Error parsing assigned incident: $e');
      print('📚 Stack trace: $stack');
      print('📦 Problematic data: $data');
    }
  });

  SocketService.onIncidentUpdated((data) {
    print('📡 Incident status updated: $data');
    if (mounted) _loadDriverData();
  });

  // ✅ 2-minute countdown timer listeners
  SocketService.onAssignmentCountdown((data) {
    print('⏱️⏱️⏱️ Assignment countdown started: $data');
    if (!mounted) return;

    final incidentId = data['incidentId']?.toString();
    final assignedAtStr = data['assignedAt']?.toString();

    if (incidentId != null && assignedAtStr != null) {
      setState(() {
        _assignedAtMap[incidentId] = DateTime.parse(assignedAtStr);
      });
      print('✅ Added countdown for incident $incidentId');
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('⏱️ You have 2 minutes to accept or reject this assignment'),
        duration: Duration(seconds: 4),
        backgroundColor: Color(0xFF1976D2),
      ),
    );
  });

  SocketService.onAssignmentExpired((data) {
    print('⏰⏰⏰ Assignment expired: $data');
    if (!mounted) return;

    final incidentId = data['incidentId']?.toString();
    if (incidentId != null) {
      setState(() {
        _assignedAtMap.remove(incidentId);
        // Remove from pending incidents if still there
        pendingIncidents.removeWhere((i) => i.id == incidentId);
      });
      print('✅ Removed expired incident $incidentId');
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('⏰ Assignment expired — incident has been reassigned'),
        duration: Duration(seconds: 5),
        backgroundColor: Color(0xFFF44336),
      ),
    );

    _loadDriverData();
  });

  SocketService.onRejectionConfirmed((data) {
    print('✅✅✅ Rejection confirmed: $data');
    if (!mounted) return;

    final incidentId = data['incidentId']?.toString();
    if (incidentId != null) {
      setState(() {
        _assignedAtMap.remove(incidentId);
        // Remove from pending incidents
        pendingIncidents.removeWhere((i) => i.id == incidentId);
      });
      print('✅ Removed rejected incident $incidentId');
      
      // Show confirmation to driver
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(data['message'] ?? 'Your rejection was processed'),
          duration: const Duration(seconds: 3),
          backgroundColor: successGreen,
        ),
      );
    }
  });
}
  // ── Status badge with live countdown for pending incidents ───────────────
  Widget _buildStatusBadge(Incident incident) {
    final incidentId = incident.id;

    if (incident.driverStatus == 'pending_acceptance') {
      final assignedAt = _assignedAtMap[incidentId];
      if (assignedAt != null) {
        return AssignmentCountdownTimer(
          assignedAt: assignedAt,
          windowSeconds: 120,
          onExpired: () {
            if (mounted) setState(() => _assignedAtMap.remove(incidentId));
          },
        );
      }
      return _pendingBadge();
    }

    if (incident.driverStatus == 'accepted') {
      return _statusChip('Accepted', const Color(0xFF4CAF50));
    }
    if (incident.driverStatus == 'rejected') {
      return _statusChip('Rejected', const Color(0xFFF44336));
    }
    return const SizedBox.shrink();
  }

  Widget _pendingBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1976D2).withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF1976D2), width: 1),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.pending_rounded, size: 14, color: Color(0xFF1976D2)),
          SizedBox(width: 4),
          Text(
            'Pending',
            style: TextStyle(
              color: Color(0xFF1976D2),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  void _triggerVibration({required String type}) {
    try {
      switch (type) {
        case 'heavy':
          HapticFeedback.heavyImpact();
          Future.delayed(const Duration(milliseconds: 200), () {
            HapticFeedback.heavyImpact();
          });
          break;
        case 'medium':
          HapticFeedback.mediumImpact();
          break;
        case 'light':
          HapticFeedback.lightImpact();
          break;
        default:
          HapticFeedback.selectionClick();
      }
    } catch (e) {
      print('Vibration error: $e');
    }
  }

  Future<void> _getCurrentLocation() async {
    if (_isGettingLocation) return;

    setState(() {
      _isGettingLocation = true;
      _location = 'Getting your location...';
      _exactAddress = 'Fetching exact address...';
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _location = 'Location services disabled';
          _exactAddress = 'Enable location services in settings';
          _isGettingLocation = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _location = 'Location permission denied';
            _exactAddress = 'Please grant location permission';
            _isGettingLocation = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _location = 'Location permission permanently denied';
          _exactAddress = 'Enable in app settings';
          _isGettingLocation = false;
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 30));

      List<Placemark> placemarks = [];
      try {
        placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        ).timeout(const Duration(seconds: 10));
      } catch (e) {
        print('Error getting placemarks: $e');
      }

      String exactAddress =
          'Lat: ${position.latitude.toStringAsFixed(6)}, Lng: ${position.longitude.toStringAsFixed(6)}';
      if (placemarks.isNotEmpty) {
        exactAddress = _formatAddress(placemarks.first);
      }

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _currentLocation = LatLng(position.latitude, position.longitude);
        _location =
            '${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}';
        _exactAddress = exactAddress;
        _isGettingLocation = false;
      });

      Future.delayed(const Duration(milliseconds: 300), () {
        if (_currentLocation != null && mounted) {
          try {
            _mapController.move(_currentLocation!, 14.0);
          } catch (e) {
            print('Map controller not ready: $e');
          }
        }
      });
    } on TimeoutException {
      setState(() {
        _location = 'Location timeout';
        _exactAddress = 'Please try refreshing';
        _isGettingLocation = false;
      });
    } catch (e) {
      print('Location error: $e');
      setState(() {
        _location = 'Error getting location';
        _exactAddress = 'Tap refresh to try again';
        _isGettingLocation = false;
      });
    }
  }

  String _formatAddress(Placemark placemark) {
    List<String> parts = [];

    if (placemark.street != null && placemark.street!.isNotEmpty) {
      parts.add(placemark.street!);
    }
    if (placemark.subLocality != null && placemark.subLocality!.isNotEmpty) {
      parts.add(placemark.subLocality!);
    } else if (placemark.locality != null && placemark.locality!.isNotEmpty) {
      parts.add(placemark.locality!);
    }
    if (placemark.administrativeArea != null &&
        placemark.administrativeArea!.isNotEmpty) {
      parts.add(placemark.administrativeArea!);
    }
    if (placemark.country != null && placemark.country!.isNotEmpty) {
      parts.add(placemark.country!);
    }

    if (parts.isEmpty) {
      return 'Lat: ${_latitude?.toStringAsFixed(6) ?? '?'}, Lng: ${_longitude?.toStringAsFixed(6) ?? '?'}';
    }

    return parts.join(', ');
  }

  Future<void> _openInMaps({double? destLat, double? destLng}) async {
    if (_latitude == null || _longitude == null) return;

    String url;
    if (destLat != null && destLng != null) {
      url =
          'https://www.google.com/maps/dir/?api=1&origin=$_latitude,$_longitude&destination=$destLat,$destLng&travelmode=driving';
    } else {
      url =
          'https://www.google.com/maps/search/?api=1&query=$_latitude,$_longitude';
    }

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _showErrorSnackBar('Could not open maps');
    }
  }

  (double, double)? _parseCoordinatesFromString(String? locationStr) {
    if (locationStr == null || locationStr.isEmpty) return null;

    try {
      final regex = RegExp(r'(-?\d+\.?\d*)');
      final matches = regex.allMatches(locationStr).toList();
      if (matches.length >= 2) {
        final lat = double.parse(matches[0].group(0)!);
        final lng = double.parse(matches[1].group(0)!);
        return (lat, lng);
      }
    } catch (e) {
      print('Error parsing coordinates: $e');
    }
    return null;
  }

  LatLng _getLatLngFromIncident(Incident incident) {
    if (incident.location != null) {
      if (incident.location.latitude != null &&
          incident.location.longitude != null) {
        return LatLng(
            incident.location.latitude!, incident.location.longitude!);
      }

      if (incident.location.coordinates != null &&
          incident.location.coordinates!.length >= 2) {
        final lng = incident.location.coordinates![0];
        final lat = incident.location.coordinates![1];
        return LatLng(lat, lng);
      }

      if (incident.location.address != null) {
        final coords =
            _parseCoordinatesFromString(incident.location.address!);
        if (coords != null) {
          return LatLng(coords.$1, coords.$2);
        }
      }
    }

    return _currentLocation ?? const LatLng(24.8607, 67.0011);
  }

  @override
  void dispose() {
    // ✅ Clean up all timer socket listeners
    SocketService.removeTimerListeners();
    _pulseController.dispose();
    _animController.dispose();
    _mapController.dispose();
    super.dispose();
  }

 Future<void> _initializeDriverData() async {
  setState(() => _isLoading = true);

  // Initialize socket first
  SocketService.initialize();
  print('🔌 Socket initialized. Waiting for connection...');

  try {
    final userResult = await _loadCurrentUserWithFallback();
    if (userResult['success']) {
      final user = userResult['data'];
      setState(() {
        currentUser = user;
        currentDriverId = user['_id'] ?? user['id'] ?? user['userId'];
        _extractDriverLocationFromUser(user);
      });

      if (currentDriverId != null) {
        // Wait a bit for socket to connect, then join room
        Future.delayed(const Duration(milliseconds: 500), () {
          SocketService.joinDriverRoom(currentDriverId!);
          print('🚗 Joined driver room: driver_$currentDriverId');
          
          // Initialize listeners AFTER joining room
          _initSocketListeners();
        });
        
        await _loadSavedProgress();
        await _loadDriverData();
      }
    }
  } catch (e) {
    print('Error: $e');
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}

  void _extractDriverLocationFromUser(Map<String, dynamic> user) {
    try {
      if (user['location'] != null) {
        final location = user['location'];

        if (location is Map) {
          if (location['coordinates'] != null &&
              location['coordinates'] is List) {
            final coords = location['coordinates'];
            if (coords.length >= 2) {
              _driverLongitude = coords[0]?.toDouble();
              _driverLatitude = coords[1]?.toDouble();
              _driverLocation = LatLng(_driverLatitude!, _driverLongitude!);
              _driverAddress = location['address'] ??
                  '${_driverLatitude?.toStringAsFixed(6)}, ${_driverLongitude?.toStringAsFixed(6)}';
              print(
                  '📍 Driver location loaded: $_driverLatitude, $_driverLongitude');
            }
          } else if (location['rawCoordinates'] != null) {
            final raw = location['rawCoordinates'];
            if (raw is Map) {
              _driverLatitude = raw['latitude']?.toDouble();
              _driverLongitude = raw['longitude']?.toDouble();
              if (_driverLatitude != null && _driverLongitude != null) {
                _driverLocation =
                    LatLng(_driverLatitude!, _driverLongitude!);
                _driverAddress =
                    '${_driverLatitude?.toStringAsFixed(6)}, ${_driverLongitude?.toStringAsFixed(6)}';
              }
            }
          }
        }
      }

      if (_driverLocation == null) {
        print('⚠️ No driver location found, using default coordinates');
        _driverLatitude = 24.8607;
        _driverLongitude = 67.0011;
        _driverLocation = const LatLng(24.8607, 67.0011);
        _driverAddress = 'Karachi (Default Location)';
      }

      Future.delayed(const Duration(milliseconds: 500), () {
        if (_driverLocation != null && mounted) {
          try {
            _mapController.move(_driverLocation!, 14.0);
          } catch (e) {
            print('Map controller not ready: $e');
          }
        }
      });
    } catch (e) {
      print('Error extracting driver location: $e');
      _driverLatitude = 24.8607;
      _driverLongitude = 67.0011;
      _driverLocation = const LatLng(24.8607, 67.0011);
      _driverAddress = 'Karachi (Default)';
    }
  }

  Future<Map<String, dynamic>> _loadCurrentUserWithFallback() async {
    final apiResult = await AuthService.getCurrentUser();
    if (apiResult['success']) return apiResult;

    final storedResult = await AuthService.getStoredUser();
    if (storedResult['success']) return storedResult;

    return {'success': false, 'error': 'Failed to load user'};
  }

  Future<void> _loadSavedProgress() async {
    if (currentDriverId == null) return;

    try {
      final currentIncidentId =
          await StatePersistenceService.getCurrentIncident(currentDriverId!);

      if (currentIncidentId != null) {
        final progress = await StatePersistenceService.getDriverProgress(
            currentDriverId!, currentIncidentId);
        if (progress != null) {
          setState(() {
            _incidentProgress[currentIncidentId] =
                DriverIncidentProgress.fromMap(progress);
          });
        }
      }
    } catch (e) {
      print('Error loading saved progress: $e');
    }
  }

  Future<void> _loadDriverData() async {
    try {
      final incidentsResult = await DriverService.getMyAssignedIncidents();

      if (incidentsResult['success'] == true) {
        List<dynamic> incidentsList = incidentsResult['data'] ?? [];

        setState(() {
          pendingIncidents = incidentsList
              .where((item) {
                final incident = Incident.fromJson(item);
                return incident.driverStatus == 'pending_acceptance';
              })
              .map((item) => Incident.fromJson(item))
              .toList();

          activeIncidents = incidentsList
              .where((item) {
                final incident = Incident.fromJson(item);
                return incident.driverStatus == 'assigned' ||
                    incident.driverStatus == 'arrived' ||
                    incident.driverStatus == 'transporting' ||
                    incident.driverStatus == 'delivered';
              })
              .map((item) => Incident.fromJson(item))
              .toList();

          completedIncidents = incidentsList
              .where((item) {
                final incident = Incident.fromJson(item);
                return incident.driverStatus == 'completed';
              })
              .map((item) => Incident.fromJson(item))
              .toList();
        });

        _animController.forward(from: 0);
      }
    } catch (e) {
      print('Error loading driver data: $e');
    }
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _getFormattedDate() =>
      DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now());

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Logout', style: TextStyle(color: textDark)),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                const Text('Cancel', style: TextStyle(color: textMedium)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              AuthService.logout();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryRed,
              foregroundColor: white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: backgroundGrey,
        body: RefreshIndicator(
          color: primaryRed,
          backgroundColor: white,
          onRefresh: _loadDriverData,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              decelerationRate: ScrollDecelerationRate.fast,
            ),
            slivers: [
              _buildSliverAppBar(),
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    if (_showNewIncidentBanner && _newIncidentData != null)
                      _buildNewIncidentBanner(_newIncidentData!),
                    if (_showAssignmentBanner && _assignmentData != null)
                      _buildAssignmentBanner(_assignmentData!),
                  ],
                ),
              ),
              SliverToBoxAdapter(child: _buildDriverGreeting()),
              SliverToBoxAdapter(child: _buildStatsCard()),
              SliverToBoxAdapter(child: _buildMapSection()),
              SliverToBoxAdapter(child: _buildMapControls()),
              SliverToBoxAdapter(child: _buildQuickActions()),
              SliverToBoxAdapter(child: _buildTabSection()),
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      ),
    );
  }

  SliverAppBar _buildSliverAppBar() {
    return SliverAppBar(
      pinned: true,
      expandedHeight: 60,
      backgroundColor: primaryRed,
      elevation: 0,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          GestureDetector(
            onTap: _showLogoutDialog,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      currentUser?['name']?.isNotEmpty == true
                          ? currentUser!['name'][0].toUpperCase()
                          : 'D',
                      style: const TextStyle(
                        color: primaryRed,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (_, child) => Transform.scale(
                      scale: 1.0 + 0.1 * _pulseController.value,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: activeIncidents.isEmpty
                              ? successGreen
                              : warningOrange,
                          shape: BoxShape.circle,
                          border: Border.all(color: white, width: 2),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Driver Dashboard',
                  style: TextStyle(
                    color: white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${currentUser?['department'] ?? 'Department'}',
                  style: TextStyle(
                    color: white.withOpacity(0.8),
                    fontSize: 11,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded,
                    color: white, size: 26),
                onPressed: () => _showNotificationsDialog(),
              ),
              if (pendingIncidents.isNotEmpty)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: warningOrange,
                      shape: BoxShape.circle,
                      border: Border.all(color: white, width: 1.5),
                    ),
                    child: Text(
                      '${pendingIncidents.length}',
                      style: const TextStyle(
                        color: white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: white),
            onSelected: _handleMenuSelection,
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'stats',
                  child: Row(children: [
                    Icon(Icons.analytics_rounded,
                        size: 20, color: primaryRed),
                    SizedBox(width: 8),
                    Text('My Stats')
                  ])),
              const PopupMenuItem(
                  value: 'settings',
                  child: Row(children: [
                    Icon(Icons.settings_rounded,
                        size: 20, color: textMedium),
                    SizedBox(width: 8),
                    Text('Settings')
                  ])),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNewIncidentBanner(Map<String, dynamic> data) {
    final incident = data['incident'] as Incident;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: Colors.deepOrangeAccent,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.deepOrangeAccent.withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (_, __) => Transform.scale(
                    scale: 1.0 + 0.1 * _pulseController.value,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('🚨',
                          style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'NEW INCIDENT ASSIGNED TO YOU',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () =>
                      setState(() => _showNewIncidentBanner = false),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    child: const Icon(Icons.close,
                        color: Colors.white, size: 16),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.warning_amber_rounded,
                      color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        incident.category ?? 'Incident',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        incident.location.address ?? 'Location unknown',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ETA: ${data['eta']} min | Distance: ${data['distance']} km',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () =>
                        _handleIncidentResponse(incident, 'accept'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: successGreen,
                      foregroundColor: white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('ACCEPT',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        _handleIncidentResponse(incident, 'reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: white,
                      side: const BorderSide(color: Colors.white),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('REJECT',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().slideY(begin: -1, duration: 400.ms).fadeIn();
  }

  Widget _buildAssignmentBanner(Map<String, dynamic> data) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: successGreen,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: successGreen.withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child:
                const Icon(Icons.check_circle, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ASSIGNMENT CONFIRMED',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  data['message'] ?? 'You have accepted the incident',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () =>
                setState(() => _showAssignmentBanner = false),
          ),
        ],
      ),
    );
  }

  Future<void> _handleIncidentResponse(
      Incident incident, String response) async {
    setState(() {
      _showNewIncidentBanner = false;
    });

    if (response == 'accept') {
      try {
        final result = await DriverService.acceptIncident(incident.id);

        if (result['success']) {
          setState(() {
            _assignmentData = {
              'message': 'Incident accepted! Navigate to location.',
            };
            _showAssignmentBanner = true;
          });

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DriverIncidentDetailScreen(
                incident: incident,
                currentLocation: _currentLocation,
                onStatusUpdate: _updateIncidentStatus,
              ),
            ),
          );

          await _loadDriverData();
        } else {
          _showErrorSnackBar('Failed to accept incident');
        }
      } catch (e) {
        _showErrorSnackBar('Error: $e');
      }
    } else {
      try {
        await DriverService.rejectIncident(incident.id, 'Driver rejected');
        _showSuccessSnackBar('Incident rejected');
        await _loadDriverData();
      } catch (e) {
        _showErrorSnackBar('Error rejecting incident');
      }
    }
  }

  Widget _buildDriverGreeting() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_getGreeting(),
                    style:
                        const TextStyle(color: textMedium, fontSize: 14)),
                const SizedBox(height: 4),
                Text(
                  currentUser?['name'] ?? 'Driver',
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(_getFormattedDate(),
                    style:
                        const TextStyle(color: textLight, fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: activeIncidents.isEmpty
                  ? successGreen.withOpacity(0.1)
                  : warningOrange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              activeIncidents.isEmpty
                  ? Icons.check_circle
                  : Icons.local_shipping,
              color: activeIncidents.isEmpty ? successGreen : warningOrange,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        childAspectRatio: 1.0,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        children: [
          _buildStatCard('Pending', '${pendingIncidents.length}',
              Icons.pending_actions_rounded, warningOrange),
          _buildStatCard('Active', '${activeIncidents.length}',
              Icons.local_shipping_rounded, primaryRed),
          _buildStatCard('Completed', '${completedIncidents.length}',
              Icons.check_circle_rounded, successGreen),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 9,
              color: textLight,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ).animate().fadeIn(delay: const Duration(milliseconds: 100));
  }

  Widget _buildMapSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 250,
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              _currentLocation == null
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: primaryRed),
                    )
                  : FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        center: _currentLocation!,
                        zoom: 14.0,
                        maxZoom: 19.0,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                          subdomains: const ['a', 'b', 'c'],
                          userAgentPackageName:
                              'com.incident.reporting.app',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _currentLocation!,
                              width: 50,
                              height: 50,
                              child: Column(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: primaryRed,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: white, width: 2),
                                      boxShadow: [
                                        BoxShadow(
                                          color: primaryRed
                                              .withOpacity(0.4),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                        Icons.local_hospital_rounded,
                                        color: white,
                                        size: 18),
                                  ),
                                  Container(
                                    margin: const EdgeInsets.only(top: 2),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: successGreen,
                                      borderRadius:
                                          BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'YOU',
                                      style: TextStyle(
                                          color: white,
                                          fontSize: 7,
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...activeIncidents.map((incident) => Marker(
                                  point: _getLatLngFromIncident(incident),
                                  width: 50,
                                  height: 50,
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: warningOrange,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                              color: white, width: 2),
                                          boxShadow: [
                                            BoxShadow(
                                              color: warningOrange
                                                  .withOpacity(0.4),
                                              blurRadius: 8,
                                              offset: const Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                            Icons.warning_amber_rounded,
                                            color: white,
                                            size: 18),
                                      ),
                                      Container(
                                        margin:
                                            const EdgeInsets.only(top: 2),
                                        padding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: warningOrange,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'INC',
                                          style: TextStyle(
                                              color: white,
                                              fontSize: 7,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                )),
                          ],
                        ),
                      ],
                    ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: primaryRedLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.location_on_rounded,
                            color: primaryRed, size: 16),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Current Location',
                              style: TextStyle(
                                  color: textLight,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500),
                            ),
                            Text(
                              _exactAddress,
                              style: const TextStyle(
                                  color: textDark,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (_isGettingLocation)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: primaryRed),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMapControls() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildMapControlButton(
              Icons.zoom_in_rounded,
              'Zoom In',
              () => _mapController.move(
                  _mapController.center, _mapController.zoom + 1),
            ),
            _buildMapControlButton(
              Icons.zoom_out_rounded,
              'Zoom Out',
              () => _mapController.move(
                  _mapController.center, _mapController.zoom - 1),
            ),
            _buildMapControlButton(
              Icons.my_location_rounded,
              'My Location',
              () {
                if (_currentLocation != null) {
                  _mapController.move(_currentLocation!, 16.0);
                }
              },
            ),
            _buildMapControlButton(
              Icons.refresh_rounded,
              'Refresh',
              _getCurrentLocation,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapControlButton(
      IconData icon, String label, VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: primaryRedLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: primaryRed),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: textLight,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'QUICK ACTIONS',
              style: TextStyle(
                color: textLight,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    'Emergency',
                    Icons.warning_amber_rounded,
                    primaryRed,
                    () => _showEmergencyDialog(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionButton(
                    'Navigation',
                    Icons.navigation_rounded,
                    textMedium,
                    () => _openInMaps(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionButton(
                    'Support',
                    Icons.support_agent_rounded,
                    textMedium,
                    () => _showSupportDialog(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color == primaryRed ? primaryRedLight : backgroundGrey,
          borderRadius: BorderRadius.circular(12),
          border:
              color == primaryRed ? Border.all(color: primaryRed, width: 1) : null,
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              color: white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(child: _buildTabButton('Pending', pendingIncidents.length, 0)),
                Expanded(child: _buildTabButton('Active', activeIncidents.length, 1)),
                Expanded(child: _buildTabButton('Completed', completedIncidents.length, 2)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildTabContent(),
        ],
      ),
    );
  }

  Widget _buildTabButton(String label, int count, int index) {
    final isSelected = _currentTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? primaryRed : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? white : textMedium,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$count',
              style: TextStyle(
                color: isSelected ? white : textLight,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_currentTabIndex) {
      case 1:
        return _buildIncidentsList(activeIncidents, isActive: true);
      case 2:
        return _buildIncidentsList(completedIncidents, isActive: false);
      default:
        return _buildIncidentsList(pendingIncidents, isPending: true);
    }
  }

  Widget _buildIncidentsList(List<Incident> incidents,
      {bool isPending = false, bool isActive = false}) {
    if (incidents.isEmpty) {
      String message = isPending
          ? 'No pending incidents'
          : (isActive ? 'No active incidents' : 'No completed incidents');
      String subtitle = isPending
          ? 'New incidents will appear here'
          : (isActive
              ? 'Accept incidents to start working'
              : 'Your completed missions will appear here');

      return _buildEmptyState(
          message,
          subtitle,
          isPending
              ? Icons.pending_actions_rounded
              : (isActive
                  ? Icons.local_shipping_rounded
                  : Icons.check_circle_outline_rounded));
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: incidents.length,
      itemBuilder: (context, index) {
        final incident = incidents[index];
        return FadeTransition(
          opacity: _animController,
          child: GestureDetector(
            onTap: isPending
                ? null
                : () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DriverIncidentDetailScreen(
                          incident: incident,
                          currentLocation: _currentLocation,
                          onStatusUpdate: _updateIncidentStatus,
                        ),
                      ),
                    );
                  },
            child: DriverIncidentCard(
              incident: incident,
              isPending: isPending,
              isActive: isActive,
              // ✅ Pass countdown badge for pending incidents
              statusBadge: isPending ? _buildStatusBadge(incident) : null,
              onAccept: isPending
                  ? () => _handleIncidentResponse(incident, 'accept')
                  : null,
              onReject: isPending
                  ? () => _handleIncidentResponse(incident, 'reject')
                  : null,
              onNavigate: () => _openInMaps(
                destLat: _getLatLngFromIncident(incident).latitude,
                destLng: _getLatLngFromIncident(incident).longitude,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String title, String subtitle, IconData icon) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: primaryRedLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40, color: primaryRed),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: textDark,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(color: textLight, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _updateIncidentStatus(Incident incident, String status,
      {String? hospital}) async {
    try {
      await _loadDriverData();
    } catch (e) {
      print('Error updating status: $e');
    }
  }

  void _showNotificationsDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: primaryRedLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.notifications_rounded,
                  color: primaryRed, size: 20),
            ),
            const SizedBox(width: 12),
            const Text('Notifications',
                style: TextStyle(
                    color: textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              if (pendingIncidents.isNotEmpty)
                _buildNotifItem(
                  'New Incidents',
                  '${pendingIncidents.length} incidents waiting for response',
                  Icons.pending_actions_rounded,
                  warningOrange,
                ),
              if (activeIncidents.isNotEmpty)
                _buildNotifItem(
                  'Active Incidents',
                  '${activeIncidents.length} incidents in progress',
                  Icons.local_shipping_rounded,
                  primaryRed,
                ),
              _buildNotifItem(
                'System',
                'Dashboard synced',
                Icons.info_outline_rounded,
                textMedium,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close',
                style: TextStyle(
                    color: primaryRed, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildNotifItem(
      String title, String subtitle, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundGrey,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderLight),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: textDark,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
                Text(subtitle,
                    style:
                        const TextStyle(color: textLight, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEmergencyDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primaryRedLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: primaryRed, size: 20),
            ),
            const SizedBox(width: 12),
            const Text('Emergency Protocol',
                style: TextStyle(color: textDark, fontSize: 18)),
          ],
        ),
        content: const Text(
          'In case of emergency:\n\n1. Ensure your own safety first\n2. Contact dispatch immediately\n3. Follow department protocols\n4. Wait for further instructions',
          style: TextStyle(color: textMedium, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                const Text('Close', style: TextStyle(color: primaryRed)),
          ),
        ],
      ),
    );
  }

  void _showSupportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primaryRedLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.support_agent_rounded,
                  color: primaryRed, size: 20),
            ),
            const SizedBox(width: 12),
            const Text('Contact Support',
                style: TextStyle(color: textDark, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildContactItem('Dispatch', '1020', Icons.phone_rounded),
            const SizedBox(height: 12),
            _buildContactItem(
                'Emergency', '1122', Icons.warning_rounded),
            const SizedBox(height: 12),
            _buildContactItem(
                'Technical Support', 'help@irs.com', Icons.email_rounded),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child:
                const Text('Close', style: TextStyle(color: primaryRed)),
          ),
        ],
      ),
    );
  }

  Widget _buildContactItem(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundGrey,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primaryRedLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: primaryRed, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: textDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                Text(value,
                    style: const TextStyle(
                        color: primaryRed,
                        fontSize: 15,
                        fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _handleMenuSelection(String value) {
    switch (value) {
      case 'stats':
        _showStatsDialog();
        break;
      case 'settings':
        _showSettingsDialog();
        break;
    }
  }

  void _showStatsDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('My Statistics',
            style: TextStyle(color: textDark, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildStatRow(
                'Total Trips', '${completedIncidents.length}'),
            _buildStatRow('Active Trips', '${activeIncidents.length}'),
            _buildStatRow('Pending', '${pendingIncidents.length}'),
            _buildStatRow('Response Time',
                '${driverStats['avgResponseTime'] ?? '12'} min'),
            _buildStatRow(
                'Success Rate', '${driverStats['successRate'] ?? '96'}%'),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close',
                  style: TextStyle(color: primaryRed))),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: textMedium)),
          Text(value,
              style: const TextStyle(
                  color: textDark, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Settings'),
        content: const Text(
            'Driver settings will be available in the next update.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close',
                  style: TextStyle(color: primaryRed))),
        ],
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: white)),
        backgroundColor: primaryRed,
        behavior: SnackBarBehavior.floating,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: white)),
        backgroundColor: successGreen,
        behavior: SnackBarBehavior.floating,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

// ========================================================================
// DRIVER INCIDENT CARD
// ========================================================================

class DriverIncidentCard extends StatelessWidget {
  final Incident incident;
  final bool isPending;
  final bool isActive;
  final Widget? statusBadge; // ✅ countdown timer or static badge
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onNavigate;

  const DriverIncidentCard({
    super.key,
    required this.incident,
    required this.isPending,
    required this.isActive,
    this.statusBadge,
    this.onAccept,
    this.onReject,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (incident.photos.isNotEmpty) _buildImageSection(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryRedLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _getCategoryIcon(incident.category),
                        color: primaryRed,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            incident.category ?? 'Incident',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: textDark,
                            ),
                          ),
                          Text(
                            'ID: ${incident.id.substring(0, 8)}...',
                            style: const TextStyle(
                              color: textLight,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // ✅ Show countdown badge (or static pending badge) here
                    if (statusBadge != null) statusBadge!,
                    if (onNavigate != null)
                      IconButton(
                        icon: const Icon(Icons.navigation_rounded,
                            color: successGreen, size: 22),
                        onPressed: onNavigate,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildInfoRow(Icons.location_on_rounded,
                    incident.location.address ?? 'Location unknown'),
                const SizedBox(height: 8),
                _buildInfoRow(Icons.access_time_rounded,
                    _formatDateTime(incident.createdAt ?? DateTime.now())),
                const SizedBox(height: 8),
                _buildInfoRow(
                    Icons.priority_high_rounded,
                    'Priority: ${incident.priority ?? 'Medium'}',
                    color: _getPriorityColor(incident.priority)),
                if (isPending) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: onAccept,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: successGreen,
                            foregroundColor: white,
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('ACCEPT',
                              style:
                                  TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onReject,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryRed,
                            side: const BorderSide(color: primaryRed),
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('REJECT',
                              style:
                                  TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
                if (isActive)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: primaryRedLight,
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: primaryRed.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_rounded,
                            color: primaryRed, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Status: ${incident.driverStatus?.toUpperCase() ?? 'ASSIGNED'}',
                            style: const TextStyle(
                              color: primaryRed,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageSection() {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Image.network(
          _getImageUrl(incident.photos!.first),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: backgroundGrey,
            child: const Center(
              child: Icon(Icons.image_not_supported_rounded,
                  color: textLight, size: 40),
            ),
          ),
        ),
      ),
    );
  }

  String _getImageUrl(dynamic photo) {
    if (photo is Map) {
      final filename = photo['filename'];
      if (filename != null) {
        return '${ApiService.baseUrl}/api/upload/image/$filename';
      }
      final url = photo['url'];
      if (url != null) return url;
    }
    return '';
  }

  Widget _buildInfoRow(IconData icon, String text, {Color? color}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: textMedium),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: color ?? textDark,
            ),
          ),
        ),
      ],
    );
  }

  IconData _getCategoryIcon(String? category) {
    switch (category?.toLowerCase()) {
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

  Color _getPriorityColor(String? priority) {
    switch (priority?.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return primaryRed;
      case 'high':
        return warningOrange;
      case 'medium':
        return Colors.blue;
      default:
        return textMedium;
    }
  }

  static String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes} min ago';
    if (difference.inDays < 1) return '${difference.inHours} hours ago';
    return DateFormat('MMM d, h:mm a').format(dateTime);
  }
}

// ========================================================================
// DRIVER INCIDENT PROGRESS MODEL
// ========================================================================

class DriverIncidentProgress {
  final String incidentId;
  final bool hasArrived;
  final String? selectedHospital;
  final bool isTransporting;
  final DateTime? lastUpdated;

  DriverIncidentProgress({
    required this.incidentId,
    required this.hasArrived,
    this.selectedHospital,
    required this.isTransporting,
    this.lastUpdated,
  });

  Map<String, dynamic> toMap() {
    return {
      'incidentId': incidentId,
      'hasArrived': hasArrived,
      'selectedHospital': selectedHospital,
      'isTransporting': isTransporting,
      'lastUpdated': (lastUpdated ?? DateTime.now()).toIso8601String(),
    };
  }

  factory DriverIncidentProgress.fromMap(Map<String, dynamic> map) {
    return DriverIncidentProgress(
      incidentId: map['incidentId'] ?? '',
      hasArrived: map['hasArrived'] ?? false,
      selectedHospital: map['selectedHospital'],
      isTransporting: map['isTransporting'] ?? false,
      lastUpdated: map['lastUpdated'] != null
          ? DateTime.tryParse(map['lastUpdated'])
          : null,
    );
  }

  DriverIncidentProgress copyWith({
    String? incidentId,
    bool? hasArrived,
    String? selectedHospital,
    bool? isTransporting,
    DateTime? lastUpdated,
  }) {
    return DriverIncidentProgress(
      incidentId: incidentId ?? this.incidentId,
      hasArrived: hasArrived ?? this.hasArrived,
      selectedHospital: selectedHospital ?? this.selectedHospital,
      isTransporting: isTransporting ?? this.isTransporting,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}