import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/services/api_service.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:incident_reporting_app/services/dashboard_service.dart';
import 'package:incident_reporting_app/services/auth_service.dart';
import 'package:incident_reporting_app/services/state_persistence_service.dart';
import 'package:incident_reporting_app/services/driver_service.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';

class DriverScreen extends StatefulWidget {
  const DriverScreen({super.key});

  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  bool _isLoading = false;
  int _currentTabIndex = 0;
  String? _selectedHospital;

  Map<String, dynamic> driverStats = {};
  List<Incident> assignedIncidents = [];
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

  // Track progress state for each incident
  final Map<String, DriverIncidentProgress> _incidentProgress = {};

  // Color constants
  static const Color red700 = Color(0xFFD32F2F);
  static const Color red900 = Color(0xFFB71C1C);
  static const Color blue300 = Color(0xFF64B5F6);
  static const Color blue700 = Color(0xFF1976D2);
  static const Color blue900 = Color(0xFF0D47A1);
  static const Color orange700 = Color(0xFFF57C00);
  static const Color orange900 = Color(0xFFE65100);
  static const Color purple300 = Color(0xFFBA68C8);
  static const Color green300 = Color(0xFF81C784);
  static const Color green700 = Color(0xFF388E3C);
  static const Color green900 = Color(0xFF1B5E20);

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();

    _mapController = MapController();

    _initializeDriverData();

    // Get location after a small delay
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _getCurrentLocation();
    });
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
          _mapController.move(_currentLocation!, 14.0);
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

  Future<void> _openInMaps() async {
    if (_latitude == null || _longitude == null) return;

    final url =
        'https://www.google.com/maps/search/?api=1&query=$_latitude,$_longitude';
    final uri = Uri.parse(url);

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _showErrorSnackBar('Could not open maps');
    }
  }

  Future<void> _openIncidentInMaps(Incident incident) async {
    double? lat;
    double? lng;

    // Extract coordinates from incident
    if (incident.location != null) {
      // Parse location string if it contains coordinates
      final locationStr = incident.location;
      final coords = _parseCoordinatesFromString(locationStr);
      if (coords != null) {
        lat = coords.$1;
        lng = coords.$2;
      }
    }

    if (lat != null && lng != null && _latitude != null && _longitude != null) {
      final url =
          'https://www.google.com/maps/dir/?api=1&origin=$_latitude,$_longitude&destination=$lat,$lng&travelmode=driving';
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    }
  }

  (double, double)? _parseCoordinatesFromString(String locationStr) {
    // Try to parse coordinates from string like "lat, lng" or "latitude: x, longitude: y"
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

  @override
  void dispose() {
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _initializeDriverData() async {
    setState(() => _isLoading = true);

    try {
      await AuthService.debugTokenStatus();

      final userResult = await _loadCurrentUserWithFallback();

      if (userResult['success']) {
        final user = userResult['data'];
        setState(() {
          currentUser = user;
          currentDriverId = user['_id'] ?? user['id'] ?? user['userId'];
        });

        if (currentDriverId == null) {
          print('❌ CRITICAL: Could not extract driver ID from user data');
          currentDriverId = _extractDriverIdFromUserData(user);
        }

        if (currentDriverId != null) {
          print(
              '👤 Current driver loaded: ${currentUser?['name']} - ID: $currentDriverId');
          await _loadSavedProgress();
        } else {
          _showErrorSnackBar(
              'Could not identify driver account. Please logout and login again.');
          return;
        }
      } else {
        print('❌ Failed to load current user: ${userResult['error']}');
        await _tryStoredUserFallback();
      }

      if (currentDriverId != null) {
        await _loadDriverData();
      } else {
        _showErrorSnackBar(
            'Unable to load driver information. Please try logging out and back in.');
        setState(() => _isLoading = false);
        return;
      }
    } catch (e) {
      print('Error initializing driver data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _tryStoredUserFallback() async {
    try {
      final storedUserResult = await AuthService.getStoredUser();
      if (storedUserResult['success']) {
        final storedUser = storedUserResult['data'];
        setState(() {
          currentUser = storedUser;
          currentDriverId =
              storedUser['_id'] ?? storedUser['id'] ?? storedUser['userId'];
        });

        if (currentDriverId != null) {
          print('🔄 Using stored user data as fallback');
          print(
              '👤 Stored user: ${currentUser?['name']} - ID: $currentDriverId');
        }
      }
    } catch (e) {
      print('❌ Error using stored user fallback: $e');
    }
  }

  Future<Map<String, dynamic>> _loadCurrentUserWithFallback() async {
    final apiResult = await AuthService.getCurrentUser();

    if (apiResult['success']) {
      return apiResult;
    }

    print('❌ API user load failed: ${apiResult['error']}');

    final storedResult = await AuthService.getStoredUser();
    if (storedResult['success']) {
      print('✅ Using stored user data as fallback');
      return storedResult;
    }

    final token = await AuthService.getCurrentToken();
    if (token != null) {
      try {
        final parts = token.split('.');
        if (parts.length > 1) {
          final payload = json.decode(utf8.decode(base64Url.decode(parts[1])));
          final minimalUser = {
            'email': payload['email'] ?? 'driver@unknown.com',
            'role': payload['role'] ?? 'driver',
            'name': 'Driver User',
            'department': 'Emergency Services'
          };
          return {'success': true, 'data': minimalUser};
        }
      } catch (e) {
        print('❌ Error parsing token: $e');
      }
    }

    return {'success': false, 'error': 'All user loading methods failed'};
  }

  String? _extractDriverIdFromUserData(Map<String, dynamic> user) {
    for (var key in user.keys) {
      final value = user[key];
      if (value is String && value.length == 24) {
        print('🎯 Found potential ID in field "$key": $value');
        return value;
      }
    }

    final email = user['email'];
    if (email != null) {
      print('⚠️ Using email as fallback ID: $email');
      return email;
    }

    return null;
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
          print('💾 Loaded saved progress for incident: $currentIncidentId');
        }
      }
    } catch (e) {
      print('❌ Error loading saved progress: $e');
    }
  }

  Future<void> _loadDriverData() async {
    setState(() => _isLoading = true);

    try {
      final incidentsResult = await DriverService.getMyAssignedIncidents();

      if (incidentsResult['success'] == true) {
        List<dynamic> incidentsList = incidentsResult['data'] ?? [];

        setState(() {
          assignedIncidents = incidentsList
              .where((item) {
                final incident = Incident.fromJson(item);
                return incident.status == 'assigned' ||
                    incident.status == 'in_progress';
              })
              .map((item) => Incident.fromJson(item))
              .toList();

          completedIncidents = incidentsList
              .where((item) {
                final incident = Incident.fromJson(item);
                return incident.status == 'completed';
              })
              .map((item) => Incident.fromJson(item))
              .toList();
        });

        print(
            '✅ Driver data loaded: ${assignedIncidents.length} assigned, ${completedIncidents.length} completed');
      }
    } catch (e) {
      print('❌ Error loading driver data: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Widget _buildGlassContainer(
      {required Widget child, Color borderColor = Colors.white30}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: const ColorFilter.mode(Colors.transparent, BlendMode.srcOver),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(),
      body: _isLoading ? _buildShimmerLoading() : _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.white,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.black87),
        onPressed: () =>
            NavigationService.navigateWithReplacement(RouteNames.roleSelection),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Driver Dashboard',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            '${currentUser?['department'] ?? 'Department'} • ${currentUser?['name'] ?? 'Driver'}',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
          ),
        ],
      ),
      actions: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: assignedIncidents.isEmpty
                ? Colors.green[50]
                : Colors.orange[50],
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: assignedIncidents.isEmpty ? Colors.green : Colors.orange,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: 1.0 + 0.2 * _pulseController.value,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: assignedIncidents.isEmpty
                            ? Colors.green
                            : Colors.orange,
                        shape: BoxShape.circle,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
              Text(
                assignedIncidents.isEmpty ? 'AVAILABLE' : 'BUSY',
                style: TextStyle(
                  color: assignedIncidents.isEmpty
                      ? Colors.green[800]
                      : Colors.orange[800],
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.notifications, color: Colors.black87),
          onPressed: () => _showNotifications(),
        ),
        IconButton(
          icon: const Icon(Icons.refresh, color: Colors.black87),
          onPressed: _refreshData,
        ),
      ],
    );
  }

  Widget _buildBody() {
    return RefreshIndicator(
      onRefresh: () async {
        await _loadDriverData();
        await _getCurrentLocation();
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            _buildDriverStatsCard(),
            const SizedBox(height: 16),
            _buildMapSection(),
            const SizedBox(height: 16),
            _buildMapControls(),
            const SizedBox(height: 16),
            _buildQuickActions(),
            const SizedBox(height: 16),
            _buildTabSection(),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _buildDriverStatsCard() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red[600]!, Colors.red[400]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Today\'s Performance',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.star, color: Colors.amber, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '${driverStats['successRate'] ?? '96'}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  'Completed',
                  '${driverStats['completedToday'] ?? 0}',
                  Icons.check_circle,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Colors.white.withOpacity(0.3),
              ),
              Expanded(
                child: _buildStatItem(
                  'Active',
                  '${assignedIncidents.length}',
                  Icons.local_shipping,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Colors.white.withOpacity(0.3),
              ),
              Expanded(
                child: _buildStatItem(
                  'Avg Time',
                  driverStats['avgResponseTime'] ?? '12 min',
                  Icons.timer,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.9),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildMapSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: _buildGlassContainer(
        borderColor: Colors.green,
        child: Container(
          height: 250,
          width: double.infinity,
          child: Stack(
            children: [
              // Map Background
              Positioned.fill(
                child: _currentLocation == null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const CircularProgressIndicator(
                                color: Colors.green),
                            const SizedBox(height: 12),
                            Text(
                              'Loading map...',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      )
                    : FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          center: _currentLocation!,
                          zoom: 14.0,
                          interactiveFlags: InteractiveFlag.all,
                          maxZoom: 19.0,
                          minZoom: 3.0,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                            subdomains: const ['a', 'b', 'c'],
                            userAgentPackageName: 'com.incident.reporting.app',
                            maxZoom: 19,
                            backgroundColor: Colors.grey[100],
                          ),
                          // Driver's current location marker (ambulance)
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: _currentLocation!,
                                width: 60,
                                height: 60,
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.local_hospital,
                                      color: Colors.red,
                                      size: 35,
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                Colors.black.withOpacity(0.2),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        'You',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red[700],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          // Incident markers
                          MarkerLayer(
                            markers: [
                              for (var incident in assignedIncidents)
                                Marker(
                                  point: _getLatLngFromIncident(incident),
                                  width: 50,
                                  height: 50,
                                  child: GestureDetector(
                                    onTap: () => _showIncidentDetails(incident),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.warning_amber,
                                          color: Colors.orange,
                                          size: 30,
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 4, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withOpacity(0.2),
                                                blurRadius: 4,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Text(
                                            'Incident',
                                            style: TextStyle(
                                              fontSize: 8,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.orange[700],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
              ),
              // Map overlay for loading indicator
              if (_currentLocation == null)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withOpacity(0.5),
                    child: const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.green),
                        strokeWidth: 2.5,
                      ),
                    ),
                  ),
                ),
              // Location info overlay
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on,
                          color: Colors.green, size: 16),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _exactAddress,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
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

  LatLng _getLatLngFromIncident(Incident incident) {
    // Try to parse coordinates from incident location
    final coords = _parseCoordinatesFromString(incident.location);
    if (coords != null) {
      return LatLng(coords.$1, coords.$2);
    }

    // Fallback to current location or default
    return _currentLocation ??
        const LatLng(24.8607, 67.0011); // Karachi coordinates
  }

  void _showIncidentDetails(Incident incident) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Incident Details',
          style: TextStyle(color: Colors.red[700]),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Location: ${incident.exactAddress ?? incident.location}'),
            const SizedBox(height: 8),
            Text('Status: ${incident.driverStatus ?? 'assigned'}'),
            const SizedBox(height: 8),
            Text('Priority: ${incident.priority ?? 'High'}'),
            const SizedBox(height: 8),
            if (incident.patientStatus != null)
              Text('Patient: ${incident.patientStatus}'),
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
              _openIncidentInMaps(incident);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            child: const Text('Navigate'),
          ),
        ],
      ),
    );
  }

  Widget _buildMapControls() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          _buildMapControlButton(
            Icons.zoom_in,
            'Zoom In',
            () => _mapController.move(
                _mapController.center, _mapController.zoom + 1),
            Colors.green,
          ),
          _buildMapControlButton(
            Icons.zoom_out,
            'Zoom Out',
            () => _mapController.move(
                _mapController.center, _mapController.zoom - 1),
            Colors.green,
          ),
          _buildMapControlButton(
            Icons.my_location,
            'My Location',
            () {
              if (_currentLocation != null) {
                _mapController.move(_currentLocation!, 16.0);
              }
            },
            Colors.blue,
          ),
          _buildMapControlButton(
            Icons.refresh,
            'Refresh',
            _getCurrentLocation,
            Colors.orange,
          ),
          _buildMapControlButton(
            Icons.map_outlined,
            'Open Maps',
            _openInMaps,
            Colors.purple,
          ),
        ],
      ),
    );
  }

  Widget _buildMapControlButton(
      IconData icon, String label, VoidCallback onPressed, Color color) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.2),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.4)),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.2),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  'Emergency',
                  Icons.warning_amber,
                  Colors.red,
                  () => _handleEmergency(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  'Navigation',
                  Icons.navigation,
                  Colors.blue,
                  () => _openInMaps(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  'Support',
                  Icons.support_agent,
                  Colors.green,
                  () => _contactSupport(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: Colors.grey[800],
                fontSize: 12,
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
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildTabButton(
                    'Assigned',
                    assignedIncidents.length,
                    0,
                  ),
                ),
                Expanded(
                  child: _buildTabButton(
                    'Completed',
                    completedIncidents.length,
                    1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _currentTabIndex == 0
              ? _buildAssignedIncidentsList()
              : _buildCompletedIncidentsList(),
        ],
      ),
    );
  }

  Widget _buildTabButton(String label, int count, int index) {
    final isSelected = _currentTabIndex == index;
    return InkWell(
      onTap: () => setState(() => _currentTabIndex = index),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? Colors.red[600] : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey[600],
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$count',
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey[500],
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssignedIncidentsList() {
    if (assignedIncidents.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(Icons.assignment, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No assigned incidents',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'You will see incidents here when they are assigned to you',
              style: TextStyle(color: Colors.grey[500], fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _refreshData,
              child: const Text('Refresh'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: assignedIncidents.map((incident) {
        final progress = _incidentProgress[incident.id] ??
            DriverIncidentProgress(
              incidentId: incident.id,
              hasArrived: false,
              selectedHospital: null,
              isTransporting: false,
            );

        return ModernIncidentCard(
          incident: incident,
          progress: progress,
          isCompleted: false,
          onStatusUpdate: (status, hospital) =>
              _updateIncidentStatus(incident, status, hospital),
          onProgressUpdate: _updateIncidentProgress,
          onNavigate: () => _openIncidentInMaps(incident),
        );
      }).toList(),
    );
  }

  Widget _buildCompletedIncidentsList() {
    if (completedIncidents.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(Icons.check_circle, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No completed incidents',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    return Column(
      children: completedIncidents.map((incident) {
        return ModernIncidentCard(
          incident: incident,
          progress: DriverIncidentProgress(
            incidentId: incident.id,
            hasArrived: true,
            selectedHospital:
                incident.patientStatus?.hospital ?? 'Jinnah Hospital',
            isTransporting: false,
          ),
          isCompleted: true,
          onStatusUpdate: null,
          onProgressUpdate: _updateIncidentProgress,
          onNavigate: () => _openIncidentInMaps(incident),
        );
      }).toList(),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 3,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          height: 200,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
        );
      },
    );
  }

  void _updateIncidentProgress(
      String incidentId, DriverIncidentProgress progress) async {
    setState(() {
      _incidentProgress[incidentId] = progress;
    });

    if (currentDriverId != null) {
      await StatePersistenceService.saveDriverProgress(
          currentDriverId!, incidentId, progress.toMap());

      if (progress.hasArrived || progress.isTransporting) {
        await StatePersistenceService.saveCurrentIncident(
            currentDriverId!, incidentId);
      }

      print('💾 Saved progress for incident: $incidentId');
    }
  }

  void _updateIncidentStatus(
      Incident incident, String status, String? hospital) async {
    try {
      print('🚑 Updating incident status: ${incident.id}');
      print('📊 Status: $status');
      print('🏥 Hospital: $hospital');

      String actualHospital = hospital ?? 'Jinnah Hospital';
      String patientCondition = 'Patient being transported';

      if (hospital == 'Hospital') {
        actualHospital = 'Jinnah Hospital';
      }

      final result = await DriverService.updateIncidentStatus(
        incident.id,
        status,
        actualHospital,
        patientCondition,
      );

      if (result['success']) {
        await _loadDriverData();
        await _getCurrentLocation(); // Refresh location

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status updated to ${status.replaceAll('_', ' ')}'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${result['error']}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showNotifications() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Notifications'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (assignedIncidents.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.assignment, color: Colors.orange),
                title: const Text('New Assignment'),
                subtitle:
                    Text('${assignedIncidents.length} incidents assigned'),
              ),
            ListTile(
              leading: const Icon(Icons.info, color: Colors.blue),
              title: const Text('System Update'),
              subtitle: const Text('Dashboard refreshed successfully'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _handleEmergency() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Emergency Protocol'),
        content: const Text(
            'Emergency protocols and procedures would be displayed here.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openNavigation() {
    _openInMaps();
  }

  void _contactSupport() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Contact Support'),
        content:
            const Text('Support contact information would be displayed here.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _refreshData() {
    setState(() => _isLoading = true);
    Future.wait([
      _loadDriverData(),
      _getCurrentLocation(),
    ]).then((_) {
      setState(() => _isLoading = false);
      _showSuccessSnackBar('Data refreshed successfully');
    });
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }
}

class DriverIncidentProgress {
  final String incidentId;
  final bool hasArrived;
  final String? selectedHospital;
  final bool isTransporting;

  DriverIncidentProgress({
    required this.incidentId,
    required this.hasArrived,
    required this.selectedHospital,
    required this.isTransporting,
  });

  Map<String, dynamic> toMap() {
    return {
      'incidentId': incidentId,
      'hasArrived': hasArrived,
      'selectedHospital': selectedHospital,
      'isTransporting': isTransporting,
      'lastUpdated': DateTime.now().toIso8601String(),
    };
  }

  factory DriverIncidentProgress.fromMap(Map<String, dynamic> map) {
    return DriverIncidentProgress(
      incidentId: map['incidentId'] ?? '',
      hasArrived: map['hasArrived'] ?? false,
      selectedHospital: map['selectedHospital'],
      isTransporting: map['isTransporting'] ?? false,
    );
  }

  DriverIncidentProgress copyWith({
    String? incidentId,
    bool? hasArrived,
    String? selectedHospital,
    bool? isTransporting,
  }) {
    return DriverIncidentProgress(
      incidentId: incidentId ?? this.incidentId,
      hasArrived: hasArrived ?? this.hasArrived,
      selectedHospital: selectedHospital ?? this.selectedHospital,
      isTransporting: isTransporting ?? this.isTransporting,
    );
  }
}

class ModernIncidentCard extends StatefulWidget {
  final Incident incident;
  final DriverIncidentProgress progress;
  final bool isCompleted;
  final Function(String, String?)? onStatusUpdate;
  final Function(String, DriverIncidentProgress)? onProgressUpdate;
  final VoidCallback? onNavigate;

  const ModernIncidentCard({
    super.key,
    required this.incident,
    required this.progress,
    required this.isCompleted,
    this.onStatusUpdate,
    this.onProgressUpdate,
    this.onNavigate,
  });

  @override
  State<ModernIncidentCard> createState() => _ModernIncidentCardState();
}

class _ModernIncidentCardState extends State<ModernIncidentCard> {
  late DriverIncidentProgress _currentProgress;
  String? _selectedHospital;

  @override
  void initState() {
    super.initState();
    _currentProgress = widget.progress;
    _selectedHospital = _currentProgress.selectedHospital;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image section
          _buildImageSection(),
          // Content section
          _buildContentSection(),
        ],
      ),
    );
  }

  Widget _buildImageSection() {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: _buildIncidentImage(),
      ),
    );
  }

  Widget _buildIncidentImage() {
    if (widget.incident.photos != null && widget.incident.photos!.isNotEmpty) {
      dynamic photo = widget.incident.photos!.first;
      String? imageUrl;
      String? filename;

      if (photo is Map) {
        filename = photo['filename'];
        imageUrl = photo['url'] ?? photo['imageUrl'];
      } else if (photo is String) {
        if (photo.startsWith('http') || photo.contains('/')) {
          imageUrl = photo;
        } else {
          filename = photo;
        }
      }

      if (filename != null && filename.isNotEmpty) {
        String cleanFilename = filename;
        if (cleanFilename.startsWith('/')) {
          cleanFilename = cleanFilename.substring(1);
        }

        final baseUrl = ApiService.baseUrl;

        final possibleUrls = [
          '$baseUrl/api/upload/image/$cleanFilename',
          '$baseUrl/api/uploads/image/$cleanFilename',
          cleanFilename.startsWith('http') ? cleanFilename : null,
        ].where((url) => url != null).cast<String>().toList();

        for (final url in possibleUrls) {
          try {
            return Image.network(
              url,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Center(
                  child: CircularProgressIndicator(
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded /
                            loadingProgress.expectedTotalBytes!
                        : null,
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                print('❌ Failed to load image from $url: $error');
                return Container(); // Return empty to try next URL
              },
            );
          } catch (e) {
            continue;
          }
        }
      }

      if (imageUrl != null && imageUrl.isNotEmpty) {
        return Image.network(
          imageUrl,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Center(
              child: CircularProgressIndicator(
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                        loadingProgress.expectedTotalBytes!
                    : null,
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            print('❌ Failed to load direct image URL: $imageUrl');
            return _buildDefaultImage();
          },
        );
      }
    }

    return _buildDefaultImage();
  }

  Widget _buildDefaultImage() {
    return Container(
      color: Colors.grey[200],
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.image_not_supported,
              color: Colors.grey[400],
              size: 50,
            ),
            const SizedBox(height: 8),
            Text(
              'No Image Available',
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentSection() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Department with navigate button
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.local_hospital,
                    size: 16, color: Colors.blue[700]),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.incident.assignedDepartment ?? 'Unknown Department',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              if (widget.onNavigate != null)
                IconButton(
                  icon: Icon(Icons.navigation,
                      color: Colors.green[700], size: 20),
                  onPressed: widget.onNavigate,
                  tooltip: 'Navigate to incident',
                ),
            ],
          ),
          const SizedBox(height: 12),
          // Location
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child:
                    Icon(Icons.location_on, size: 16, color: Colors.red[700]),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.incident.location.address ?? 'Location not available',
                  style: TextStyle(
                    color: Colors.grey[700],
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Time
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.access_time,
                    size: 16, color: Colors.orange[700]),
              ),
              const SizedBox(width: 8),
              Text(
                _formatDateTime(widget.incident.createdAt ?? DateTime.now()),
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Actions
          widget.isCompleted ? _buildCompletedActions() : _buildActiveActions(),
        ],
      ),
    );
  }

  Widget _buildActiveActions() {
    if (widget.incident.driverStatus == 'assigned') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () {
            widget.onStatusUpdate?.call('arrived', null);
          },
          icon: const Icon(Icons.location_on),
          label: const Text('Mark as Arrived'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange[600],
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    if (widget.incident.driverStatus == 'arrived') {
      return Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                _showPickupOptionsDialog(
                    context, widget.incident, widget.onStatusUpdate);
              },
              icon: const Icon(Icons.personal_injury),
              label: const Text('Pick Patient'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[600],
                foregroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildHospitalSelector(),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _selectedHospital != null
                  ? () {
                      widget.onStatusUpdate
                          ?.call('transporting', _selectedHospital);
                    }
                  : null,
              icon: const Icon(Icons.local_shipping),
              label: const Text('Start Transport'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[600],
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    if (widget.incident.driverStatus == 'transporting') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () {
            widget.onStatusUpdate?.call('delivered', _selectedHospital);
          },
          icon: const Icon(Icons.medical_services),
          label: const Text('Delivered to Hospital'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green[600],
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    if (widget.incident.driverStatus == 'delivered') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () {
            widget.onStatusUpdate?.call('completed', _selectedHospital);
          },
          icon: const Icon(Icons.check_circle),
          label: const Text('Complete Mission'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.purple[600],
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    return Container();
  }

  Widget _buildCompletedActions() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green[200]!),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: Colors.green[600], size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Completed • ${_currentProgress.selectedHospital ?? "Hospital"}',
              style: TextStyle(
                color: Colors.green[700],
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHospitalSelector() {
    final hospitals = [
      'Jinnah Hospital',
      'Aga Khan Hospital',
      'Civil Hospital',
      'Indus Hospital',
      'South City Hospital'
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Select Hospital',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedHospital,
              isExpanded: true,
              icon: const Icon(Icons.arrow_drop_down),
              hint: const Text('Choose hospital...'),
              items: hospitals.map((String hospital) {
                return DropdownMenuItem<String>(
                  value: hospital,
                  child: Text(hospital),
                );
              }).toList(),
              onChanged: (String? newValue) {
                setState(() {
                  _selectedHospital = newValue;
                  _currentProgress = _currentProgress.copyWith(
                    selectedHospital: newValue,
                  );
                });
                widget.onProgressUpdate
                    ?.call(widget.incident.id, _currentProgress);
              },
            ),
          ),
        ),
      ],
    );
  }

  void _showPickupOptionsDialog(BuildContext context, Incident incident,
      Function(String, String?)? onStatusUpdate) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Patient Pickup Status'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.check_circle, color: Colors.green),
              title: const Text('Patient Picked Up'),
              subtitle: const Text('Patient is in the ambulance'),
              onTap: () {
                Navigator.pop(context);
                onStatusUpdate?.call('transporting', _selectedHospital);
              },
            ),
            ListTile(
              leading: const Icon(Icons.people, color: Colors.orange),
              title: const Text('Patient Taken by Someone'),
              subtitle: const Text('Family or another service took patient'),
              onTap: () {
                Navigator.pop(context);
                _showNotesDialog(context, incident, 'taken_by_someone');
              },
            ),
            ListTile(
              leading: const Icon(Icons.warning, color: Colors.red),
              title: const Text('Patient Expired'),
              subtitle: const Text('Patient passed away at scene'),
              onTap: () {
                Navigator.pop(context);
                _showNotesDialog(context, incident, 'expired');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showNotesDialog(
      BuildContext context, Incident incident, String status) {
    TextEditingController controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(status == 'taken_by_someone'
            ? 'Patient Taken by Someone'
            : 'Patient Expired'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: status == 'taken_by_someone'
                ? 'Who took the patient?'
                : 'Please provide details...',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(status == 'taken_by_someone'
                      ? 'Patient marked as taken by someone'
                      : 'Patient marked as expired'),
                ),
              );
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    try {
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inMinutes < 1) {
        return 'Just now';
      } else if (difference.inHours < 1) {
        return '${difference.inMinutes} min ago';
      } else if (difference.inDays < 1) {
        return '${difference.inHours} hours ago';
      } else {
        return '${difference.inDays} days ago';
      }
    } catch (e) {
      return 'Unknown time';
    }
  }
}
