import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:incident_reporting_app/screens/case_detail.dart';
import 'package:incident_reporting_app/services/auth_service.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/services/socket_service.dart';
import 'package:intl/intl.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:incident_reporting_app/provider/auth_provider.dart';
import 'package:provider/provider.dart';
// Note: Add google_maps_flutter to pubspec.yaml

class CitizenDashboardScreen extends StatefulWidget {
  const CitizenDashboardScreen({super.key});

  @override
  State<CitizenDashboardScreen> createState() => _CitizenDashboardScreenState();
}

class _CitizenDashboardScreenState extends State<CitizenDashboardScreen>
    with SingleTickerProviderStateMixin {
  // ─── Theme Constants (Unified Red & White) ────────────────────────────────
  static const Color primaryRed = Color(0xFFC62828);
  static const Color primaryRedLight = Color(0xFFFFEBEE);
  static const Color primaryRedExtraLight = Color(0xFFFFF5F5);
  static const Color white = Colors.white;
  static const Color backgroundGrey = Color(0xFFF5F5F5);
  static const Color textDark = Color(0xFF212121);
  static const Color textMedium = Color(0xFF757575);
  static const Color textLight = Color(0xFF9E9E9E);
  static const Color borderLight = Color(0xFFEEEEEE);
  static const Color successGreen = Color(0xFF2E7D32); // Keep only for admitted status

  // ─── State Variables ──────────────────────────────────────────────────────
  Map<String, dynamic>? _user;
  List<dynamic> _allCases = [];
  dynamic _activeCase; // Case in progress (if any)
  bool _isLoading = true;
  bool _isGridView = false;
  String _selectedFilter = 'All';
  final List<String> _filters = ['All', 'Pending', 'In Progress', 'Resolved'];
  
  // Animation
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  // Map Controller
  // GoogleMapController? _mapController;
  // final Set<Marker> _mapMarkers = {};
  // final Set<Polyline> _mapPolylines = {};
  // static const LatLng _defaultLocation = LatLng(24.8607, 67.0011); // Karachi
  // bool _isMapReady = false;

final MapController _mapController = MapController();
List<Marker> _mapMarkers = [];
List<Polyline> _mapPolylines = [];
static const LatLng _defaultLocation = LatLng(24.8607, 67.0011);

 @override
void initState() {
  super.initState();
  _animController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOutQuint);
  _loadUser();
  _loadCases();
  _initializeCitizenSocket(); // replaces SocketService.initialize() + _initSocketListeners()
}

  @override
void dispose() {
  SocketService.removeCitizenListeners();
  _mapController.dispose();
  _animController.dispose();
  super.dispose();
}

void _initSocketListeners() {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // Read directly from provider — no async needed
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    final userId = user?['_id'] ?? user?['id'];
    print('👤 Citizen userId: $userId');
    
    if (userId != null) {
      SocketService.joinCitizenRoom(userId.toString());
    } else {
      // Fallback: wait for provider to update
      Future.delayed(const Duration(milliseconds: 500), () {
        final retryAuth = context.read<AuthProvider>();
        final retryUser = retryAuth.user;
        final retryId = retryUser?['_id'] ?? retryUser?['id'];
        print('👤 Retry userId: $retryId');
        if (retryId != null && mounted) {
          SocketService.joinCitizenRoom(retryId.toString());
        }
      });
    }
  });

  SocketService.onIncidentRejected((data) {
    if (!mounted) return;
    _loadCases();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.cancel_rounded, color: Colors.white),
            SizedBox(width: 8),
            Expanded(child: Text('Your incident report was rejected')),
          ],
        ),
        backgroundColor: const Color(0xFFC62828),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  });




  SocketService.onIncidentApprovedForCitizen((_) {
    if (mounted) _loadCases();
  });
}

Future<void> _initializeCitizenSocket() async {
  SocketService.initialize();

  // Wait for user to load first
  final auth = context.read<AuthProvider>();
  final user = auth.user;
  final userId = user?['_id'] ?? user?['id'];

  print('👤 Citizen userId: $userId');

  if (userId != null) {
    SocketService.joinCitizenRoom(userId.toString());
  }

  // Register listeners after socket is ready
  SocketService.onIncidentRejected((data) {
    if (!mounted) return;
    _loadCases();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.cancel_rounded, color: Colors.white),
            SizedBox(width: 8),
            Expanded(
              child: Text('Your incident report was rejected by admin'),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFC62828),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  });

  SocketService.onIncidentApprovedForCitizen((data) {
    if (!mounted) return;
    _loadCases();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white),
            SizedBox(width: 8),
            Expanded(child: Text('Your incident has been approved!')),
          ],
        ),
        backgroundColor: Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 5),
      ),
    );
  });

  SocketService.onIncidentUpdated((data) {
    if (mounted) _loadCases();
  });

  // Add this inside your _initializeCitizenSocket() method
SocketService.onCaseDelivered((data) {
  if (!mounted) return;
  
  print('📦 Case delivered notification received: $data');
  
  // Show a prominent notification
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Colors.white, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Case Delivered Successfully!',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  data['message'] ?? 'Patient has been delivered to hospital',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
      backgroundColor: const Color(0xFF2E7D32), // Success green
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  );
  
  // Refresh the cases list to show updated status
  _loadCases();
});
}
  Future<void> _loadUser() async {
    // AuthProvider is already initialized on app start, no async call needed
    final auth = context.read<AuthProvider>();
    if (mounted) setState(() => _user = auth.user);
  }
  Future<void> _loadCases() async {
    setState(() => _isLoading = true);
    try {
      final result = await IncidentService.getIncidents(); // returns IncidentResponse

      if (mounted) {
        final incidents = result.data; // List<Incident>

        // Find first active case (firstWhere throws if not found — use try/catch)
        Incident? active;
        try {
          active = incidents.firstWhere(
            (i) => ['in progress', 'transporting', 'assigned', 'enroute']
                .contains(i.status.toLowerCase()),
          );
        } catch (_) {
          active = null;
        }

        setState(() {
          // toJson() so the rest of the UI (which reads c['status'], c['category'] etc.) keeps working
          _allCases = incidents.map((i) => i.toJson()).toList();
          _activeCase = active?.toJson();
          _isLoading = false;
        });

        _animController.forward(from: 0);

        if (_activeCase != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _setupJourneyMap());
        }
      }
    } catch (e) {
      print('💥 _loadCases error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }
  void _setupJourneyMap() {
  if (_activeCase == null) return;

  final incidentLoc = LatLng(
    _activeCase['location']?['coordinates']?[1] ?? 24.8607,
    _activeCase['location']?['coordinates']?[0] ?? 67.0011,
  );

  final ambulanceLoc = LatLng(
    incidentLoc.latitude + 0.01,
    incidentLoc.longitude + 0.005,
  );

  final hospitalLoc = LatLng(
    incidentLoc.latitude + 0.02,
    incidentLoc.longitude + 0.01,
  );

  final List<LatLng> routePoints = [
    incidentLoc,
    LatLng(incidentLoc.latitude + 0.005, incidentLoc.longitude + 0.002),
    LatLng(incidentLoc.latitude + 0.01,  incidentLoc.longitude + 0.004),
    LatLng(incidentLoc.latitude + 0.015, incidentLoc.longitude + 0.007),
    hospitalLoc,
  ];

  setState(() {
    _mapMarkers = [
      // 🔴 Incident
      Marker(
        point: incidentLoc,
        width: 40,
        height: 40,
        child: const Icon(Icons.location_on_rounded,
            color: Color(0xFFC62828), size: 36),
      ),
      // 🔵 Ambulance
      Marker(
        point: ambulanceLoc,
        width: 40,
        height: 40,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: Color(0xFF1565C0),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.local_hospital_rounded,
              color: Colors.white, size: 18),
        ),
      ),
      // 🟢 Hospital
      Marker(
        point: hospitalLoc,
        width: 40,
        height: 40,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: Color(0xFF2E7D32),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.local_hospital_rounded,
              color: Colors.white, size: 18),
        ),
      ),
    ];

    _mapPolylines = [
      Polyline(
        points: routePoints,
        color: const Color(0xFFC62828),
        strokeWidth: 4,
        isDotted: true,
      ),
    ];
  });

  // Animate camera to fit all points
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final bounds = LatLngBounds.fromPoints(routePoints);
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(50),
      ),
    );
  });
}

  void _fitCameraToRoute(List<LatLng> points) {
  if (points.isEmpty) return;

  final bounds = LatLngBounds.fromPoints(points);

  _mapController.fitCamera(
    CameraFit.bounds(
      bounds: LatLngBounds(
        LatLng(bounds.south - 0.01, bounds.west - 0.01),
        LatLng(bounds.north + 0.01, bounds.east + 0.01),
      ),
      padding: const EdgeInsets.all(50),
    ),
  );
}

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _getFormattedDate() {
    return DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now());
  }

  List<dynamic> _getFilteredCases() {
    if (_selectedFilter == 'All') return _allCases;
    return _allCases.where((c) {
      final status = (c['status'] ?? 'Pending').toLowerCase();
      final filter = _selectedFilter.toLowerCase();
      if (filter == 'in progress') {
        return ['in progress', 'transporting', 'assigned'].contains(status);
      }
      if (filter == 'resolved') {
        return ['resolved', 'admitted', 'delivered'].contains(status);
      }
      return status.contains(filter);
    }).toList();
  }

  int _getActiveCasesCount() {
    return _allCases.where((c) {
      final status = (c['status'] ?? '').toLowerCase();
      return ['in progress', 'transporting', 'assigned', 'enroute'].contains(status);
    }).length;
  }

  int _getResolvedCasesCount() {
    return _allCases.where((c) {
      final status = (c['status'] ?? '').toLowerCase();
      return ['resolved', 'admitted', 'delivered'].contains(status);
    }).length;
  }

  Future<void> _logout() async {
    await context.read<AuthProvider>().logout();
    // No Navigator call needed — AuthGate handles routing automatically
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Logout', style: TextStyle(color: textDark)),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: textMedium)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _logout();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryRed,
              foregroundColor: white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  // ─── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: primaryRed,
      statusBarIconBrightness: Brightness.light,
    ));

    return Scaffold(
      backgroundColor: backgroundGrey,
      body: RefreshIndicator(
        color: primaryRed,
        backgroundColor: white,
        onRefresh: _loadCases,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildAppBar(),
            SliverToBoxAdapter(child: _buildUserGreeting()),
            SliverToBoxAdapter(child: _buildMetricsCards()),
            if (_activeCase != null) ...[
              SliverToBoxAdapter(child: _buildActiveJourneyTracker()),
            ],
            SliverToBoxAdapter(child: _buildQuickActions()),
            SliverToBoxAdapter(child: _buildCasesHeader()),
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator(color: primaryRed)),
              )
            else
              _buildCasesList(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => NavigationService.navigateTo(RouteNames.userReportScreen),
        backgroundColor: primaryRed,
        child: const Icon(Icons.add_rounded, color: white),
      ),
    );
  }

  // ─── App Bar ───────────────────────────────────────────────────────────────
  // ─── App Bar ───────────────────────────────────────────────────────────────
SliverAppBar _buildAppBar() {
  return SliverAppBar(
    pinned: true,
    expandedHeight: 60,
    backgroundColor: primaryRed,
    elevation: 0,
    automaticallyImplyLeading: false,
    title: Row(
      children: [
        // Profile Avatar with Active Indicator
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
                    _user?['name']?.isNotEmpty == true 
                        ? _user!['name'][0].toUpperCase() 
                        : 'U',
                    style: const TextStyle(
                      color: primaryRed,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              // Active Status Indicator (green dot)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4CAF50), // Green
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: white,
                      width: 2,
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
              Text(
                'Citizen Dashboard',
                style: const TextStyle(
                  color: white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _user?['email'] ?? 'user@example.com',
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
        // Optional: Add notification bell or other icon if needed
        // Container(
        //   margin: const EdgeInsets.only(right: 4),
        //   child: IconButton(
        //     icon: const Icon(Icons.notifications_none_rounded, color: white),
        //     onPressed: () {},
        //   ),
        // ),
      ],
    ),
  );
}

  // ─── User Greeting ─────────────────────────────────────────────────────────
  Widget _buildUserGreeting() {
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
                Text(
                  _getGreeting(),
                  style: const TextStyle(
                    color: textMedium,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _user?['name'] ?? 'User',
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _getFormattedDate(),
                  style: TextStyle(
                    color: textLight,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primaryRedLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: primaryRed,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Metrics Cards ─────────────────────────────────────────────────────────
  Widget _buildMetricsCards() {
    final filteredCases = _getFilteredCases();
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildMetricCard(
            'Total Cases',
            '${_allCases.length}',
            Icons.folder_copy_rounded,
          ),
          const SizedBox(width: 12),
          _buildMetricCard(
            'Active',
            '${_getActiveCasesCount()}',
            Icons.sync_rounded,
          ),
          const SizedBox(width: 12),
          _buildMetricCard(
            'Resolved',
            '${_getResolvedCasesCount()}',
            Icons.check_circle_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primaryRedLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: primaryRed, size: 18),
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                color: textDark,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: textLight,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Active Journey Tracker (CRITICAL FEATURE) ────────────────────────────
  Widget _buildActiveJourneyTracker() {
    if (_activeCase == null) return const SizedBox.shrink();
    
    final status = _activeCase['status'] ?? 'In Progress';
    final hospital = _activeCase['hospital'] ?? 'City General Hospital';
    final eta = '8 mins'; // Mock ETA
    
    return Container(
      margin: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: primaryRed,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ACTIVE CASE TRACKING',
                        style: TextStyle(
                          color: white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Case #${_activeCase['id'] ?? 'INC001'}',
                        style: const TextStyle(
                          color: white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: successGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'ETA: $eta',
                        style: const TextStyle(
                          color: textDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          // Map View (Yango/InDrive Style)
          Container(
            height: 200,
            decoration: BoxDecoration(
              border: Border.all(color: borderLight),
            ),
            child: ClipRRect(
  borderRadius: BorderRadius.zero,
  child: FlutterMap(
    mapController: _mapController,
    options: const MapOptions(
      initialCenter: _defaultLocation,
      initialZoom: 13,
    ),
    children: [
      // OpenStreetMap tile layer — FREE, no API key
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.example.incident_reporting_app',
        maxZoom: 19,
      ),
      // Route polyline
      PolylineLayer(polylines: _mapPolylines),
      // Markers
      MarkerLayer(markers: _mapMarkers),
    ],
  ),
),
          ),
          
          // Journey Timeline
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'JOURNEY TIMELINE',
                  style: TextStyle(
                    color: textLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 16),
                _buildTimelineItem(
                  'Incident Reported',
                  _formatDate(_activeCase['createdAt']),
                  true,
                  isFirst: true,
                ),
                _buildTimelineItem(
                  'Responder Assigned',
                  '10:32 AM',
                  status != 'pending',
                ),
                _buildTimelineItem(
                  'En Route to Location',
                  '10:35 AM',
                  ['transporting', 'assigned', 'enroute'].contains(status.toLowerCase()),
                ),
                _buildTimelineItem(
                  'Patient Picked Up',
                  '10:42 AM',
                  ['transporting'].contains(status.toLowerCase()),
                ),
                _buildTimelineItem(
                  'Transporting to Hospital',
                  '10:48 AM',
                  status.toLowerCase() == 'transporting',
                ),
                _buildTimelineItem(
                  'Admitted to Hospital',
                  'Expected 11:00 AM',
                  status.toLowerCase() == 'admitted',
                  isLast: true,
                ),
              ],
            ),
          ),
          
          // Status Banner (if admitted)
          if (status.toLowerCase() == 'admitted')
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primaryRedLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryRed.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: primaryRed,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: white,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Case Resolved',
                          style: TextStyle(
                            color: textDark,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Patient admitted to $hospital',
                          style: const TextStyle(
                            color: textMedium,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CaseDetailScreen(incident: _activeCase),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: primaryRed,
                    ),
                    child: const Text('View Summary'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(String title, String time, bool isCompleted, {
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            if (!isFirst)
              Container(
                width: 2,
                height: 20,
                color: isCompleted ? primaryRed : borderLight,
              ),
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: isCompleted ? primaryRed : borderLight,
                shape: BoxShape.circle,
                border: isCompleted ? null : Border.all(color: textLight),
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 40,
                color: isCompleted ? primaryRed : borderLight,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: isFirst ? 0 : 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isCompleted ? textDark : textLight,
                    fontSize: 13,
                    fontWeight: isCompleted ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
                Text(
                  time,
                  style: TextStyle(
                    color: isCompleted ? textMedium : textLight,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── Quick Actions ─────────────────────────────────────────────────────────
  Widget _buildQuickActions() {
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
              _buildActionButton(
                icon: Icons.add_circle_rounded,
                label: 'Report',
                color: primaryRed,
                onTap: () => NavigationService.navigateTo(RouteNames.userReportScreen),
              ),
              const SizedBox(width: 12),
              _buildActionButton(
                icon: Icons.list_alt_rounded,
                label: 'My Cases',
                color: textMedium,
                onTap: () => _scrollToCases(),
              ),
              const SizedBox(width: 12),
              _buildActionButton(
                icon: Icons.contact_phone_rounded,
                label: 'Help',
                color: textMedium,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpScreen()),
                ),
              ),
              const SizedBox(width: 12),
              _buildActionButton(
                icon: Icons.map_rounded,
                label: 'Track',
                color: _activeCase != null ? primaryRed : textLight,
                onTap: _activeCase != null 
                    ? () => _scrollToTracker()
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: color == primaryRed 
                ? primaryRedLight 
                : backgroundGrey,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: color,
                size: 22,
              ),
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
      ),
    );
  }

  void _scrollToCases() {
    // Implement scroll to cases section
  }

  void _scrollToTracker() {
    // Implement scroll to tracker section
  }

  // ─── Cases Header ──────────────────────────────────────────────────────────
  Widget _buildCasesHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Text(
                'MY CASES',
                style: TextStyle(
                  color: textLight,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: primaryRedLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_getFilteredCases().length}',
                  style: const TextStyle(
                    color: primaryRed,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              // Filter Chip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderLight),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedFilter,
                    icon: const Icon(Icons.arrow_drop_down, size: 16, color: textMedium),
                    style: const TextStyle(fontSize: 12, color: textDark),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedFilter = value);
                      }
                    },
                    items: _filters.map((filter) {
                      return DropdownMenuItem(
                        value: filter,
                        child: Text(filter),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // View Toggle
              Container(
                decoration: BoxDecoration(
                  color: white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderLight),
                ),
                child: Row(
                  children: [
                    _buildViewToggleButton(Icons.grid_view_rounded, true),
                    _buildViewToggleButton(Icons.list_rounded, false),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildViewToggleButton(IconData icon, bool isGrid) {
    final isSelected = (isGrid && _isGridView) || (!isGrid && !_isGridView);
    
    return GestureDetector(
      onTap: () => setState(() => _isGridView = isGrid),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isSelected ? primaryRedLight : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(
          icon,
          size: 16,
          color: isSelected ? primaryRed : textMedium,
        ),
      ),
    );
  }

  // ─── Cases List/Grid ───────────────────────────────────────────────────────
  Widget _buildCasesList() {
    final filteredCases = _getFilteredCases();
    
    if (filteredCases.isEmpty) {
      return SliverToBoxAdapter(
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(40),
          decoration: BoxDecoration(
            color: white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Icon(
                Icons.inbox_rounded,
                size: 48,
                color: textLight.withOpacity(0.5),
              ),
              const SizedBox(height: 16),
              const Text(
                'No cases found',
                style: TextStyle(
                  color: textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap + to report a new incident',
                style: TextStyle(
                  color: textLight,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }
    
    if (_isGridView) {
      return SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.9,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => _buildCaseGridCard(filteredCases[index]),
            childCount: filteredCases.length,
          ),
        ),
      );
    }
    
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) => FadeTransition(
          opacity: _fadeAnim,
          child: _buildCaseListCard(filteredCases[index]),
        ),
        childCount: filteredCases.length,
      ),
    );
  }

  Widget _buildCaseListCard(Map<String, dynamic> incident) {
    final status = incident['status'] ?? 'Pending';
    final category = incident['category'] ?? 'Incident';
    final date = _formatDate(incident['createdAt']);
    final isActive = ['in progress', 'transporting', 'assigned'].contains(status.toLowerCase());
    
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CaseDetailScreen(incident: incident)),
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(16),
          border: isActive ? Border.all(color: primaryRed, width: 1.5) : null,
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
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primaryRedLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.warning_rounded,
                color: primaryRed,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category,
                    style: const TextStyle(
                      color: textDark,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    date,
                    style: TextStyle(
                      color: textLight,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: _getStatusColor(status),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: textLight,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaseGridCard(Map<String, dynamic> incident) {
    final status = incident['status'] ?? 'Pending';
    final category = incident['category'] ?? 'Incident';
    
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CaseDetailScreen(incident: incident)),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primaryRedLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.warning_rounded,
                color: primaryRed,
                size: 20,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              category,
              style: const TextStyle(
                color: textDark,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              _formatDate(incident['createdAt']),
              style: TextStyle(
                color: textLight,
                fontSize: 10,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _getStatusColor(status).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: _getStatusColor(status),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Helper Methods ────────────────────────────────────────────────────────
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'resolved':
      case 'admitted':
      case 'delivered':
        return successGreen;
      case 'in progress':
      case 'transporting':
      case 'assigned':
      case 'enroute':
        return primaryRed;
      case 'pending':
      default:
        return textMedium;
    }
  }

  String _formatDate(String? isoDate) {
    if (isoDate == null) return '—';
    try {
      return DateFormat('dd MMM yyyy · hh:mm a')
          .format(DateTime.parse(isoDate).toLocal());
    } catch (_) {
      return isoDate;
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  HELP SCREEN (Redesigned with Unified Theme)
// ═══════════════════════════════════════════════════════════════════════════════
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const Color primaryRed = Color(0xFFC62828);
  static const Color primaryRedLight = Color(0xFFFFEBEE);
  static const Color white = Colors.white;
  static const Color backgroundGrey = Color(0xFFF5F5F5);
  static const Color textDark = Color(0xFF212121);
  static const Color textMedium = Color(0xFF757575);
  static const Color textLight = Color(0xFF9E9E9E);
  static const Color borderLight = Color(0xFFEEEEEE);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundGrey,
      appBar: AppBar(
        backgroundColor: primaryRed,
        foregroundColor: white,
        elevation: 0,
        title: const Text(
          'Help & Support',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildEmergencyContacts(),
          const SizedBox(height: 20),
          _buildFrequentlyAskedQuestions(),
          const SizedBox(height: 20),
          _buildSafetyGuidelines(),
          const SizedBox(height: 20),
          _buildContactSupport(),
        ],
      ),
    );
  }

  Widget _buildEmergencyContacts() {
    final contacts = [
      {'name': 'Ambulance', 'number': '115', 'icon': Icons.local_hospital_rounded},
      {'name': 'Police', 'number': '15', 'icon': Icons.local_police_rounded},
      {'name': 'Fire Brigade', 'number': '16', 'icon': Icons.fire_truck_rounded},
      {'name': 'Rescue', 'number': '1122', 'icon': Icons.emergency_rounded},
    ];

    return Container(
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
            'EMERGENCY CONTACTS',
            style: TextStyle(
              color: textLight,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 16),
          ...contacts.map((c) => _buildContactTile(c)),
        ],
      ),
    );
  }

  Widget _buildContactTile(Map<String, dynamic> contact) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primaryRedLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(contact['icon'], color: primaryRed, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  contact['name'],
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  contact['number'],
                  style: const TextStyle(
                    color: primaryRed,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.phone_rounded,
              color: primaryRed,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFrequentlyAskedQuestions() {
    final faqs = [
      {
        'q': 'How do I report an incident?',
        'a': 'Tap the + button on dashboard, fill in the details, add photos, and submit.',
      },
      {
        'q': 'Can I track my case?',
        'a': 'Yes, active cases appear at the top of dashboard with live tracking map.',
      },
      {
        'q': 'What if my location is wrong?',
        'a': 'Use the refresh location button on the report screen to update GPS.',
      },
      {
        'q': 'How will I know when help arrives?',
        'a': 'You\'ll receive real-time updates and can track responder on the map.',
      },
    ];

    return Container(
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
            'FREQUENTLY ASKED QUESTIONS',
            style: TextStyle(
              color: textLight,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 16),
          ...faqs.map((faq) => _buildFaqTile(faq)),
        ],
      ),
    );
  }

  Widget _buildFaqTile(Map<String, String> faq) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundGrey,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: primaryRed,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  faq['q']!,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text(
              faq['a']!,
              style: TextStyle(
                color: textMedium,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSafetyGuidelines() {
    final guidelines = [
      {'icon': Icons.safety_check_rounded, 'text': 'Stay at a safe distance from incident'},
      {'icon': Icons.people_rounded, 'text': 'Clear the area for emergency vehicles'},
      {'icon': Icons.camera_alt_rounded, 'text': 'Take clear photos from multiple angles'},
      {'icon': Icons.description_rounded, 'text': 'Provide accurate description of situation'},
    ];

    return Container(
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
            'SAFETY GUIDELINES',
            style: TextStyle(
              color: textLight,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 16),
          ...guidelines.map((g) => _buildGuidelineItem(g)),
        ],
      ),
    );
  }

  Widget _buildGuidelineItem(Map<String, dynamic> guideline) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: primaryRedLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(guideline['icon'], color: primaryRed, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              guideline['text'],
              style: const TextStyle(
                color: textDark,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactSupport() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: primaryRed,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          // ignore: prefer_const_constructors
          Expanded(
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Need more help?',
                  style: TextStyle(
                    color: white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Contact our support team',
                  style: TextStyle(
                    color: white,
                    fontSize: 13,
                    // opacity: 0.9,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.support_agent_rounded,
              color: primaryRed,
              size: 24,
            ),
          ),
        ],
      ),
    );
  }
}