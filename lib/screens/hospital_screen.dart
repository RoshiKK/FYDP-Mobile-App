import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:incident_reporting_app/screens/hospital_tracking_screen.dart';
import 'package:shimmer/shimmer.dart';
import 'package:intl/intl.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/services/hospital_service.dart';
import 'package:incident_reporting_app/services/dashboard_service.dart';
import 'package:incident_reporting_app/services/auth_service.dart';
import 'package:incident_reporting_app/services/socket_service.dart';

// ─── Theme Constants (Unified Red & White — same as Admin/Department) ─────────
const Color primaryRed = Color(0xFFC62828);
const Color primaryRedLight = Color(0xFFFFEBEE);
const Color white = Colors.white;
const Color backgroundGrey = Color(0xFFF5F5F5);
const Color textDark = Color(0xFF212121);
const Color textMedium = Color(0xFF757575);
const Color textLight = Color(0xFF9E9E9E);
const Color borderLight = Color(0xFFEEEEEE);
const Color successGreen = Color(0xFF2E7D32);
const Color warningOrange = Color(0xFFE65100);

class MainHospitalScreen extends StatefulWidget {
  const MainHospitalScreen({super.key});

  @override
  State<MainHospitalScreen> createState() => _MainHospitalScreenState();
}

class _MainHospitalScreenState extends State<MainHospitalScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _animController;

  bool _isLoading = true;
  int _selectedTabIndex = 0;
  String _searchQuery = '';
  String _selectedFilter = 'all';
  List<String> _selectedIncidents = [];

  List<Incident> incomingIncidents = [];
  List<Incident> admittedIncidents = [];
  List<Incident> dischargedIncidents = [];
  Map<String, dynamic> hospitalStats = {};
  Map<String, dynamic>? currentUser;
  String? _hospitalName;
  
  // Hospital request state
  bool _showRequestBanner = false;
  Map<String, dynamic>? _pendingRequest;
  List<Map<String, dynamic>> pendingRequests = [];

  // Computed getters
  int get incomingCases => incomingIncidents.length;
  int get admittedCases => admittedIncidents.length;
  int get dischargedCases => dischargedIncidents.length;
  int get totalCases => incomingCases + admittedCases + dischargedCases;
  int get availableBeds => hospitalStats['availableBeds'] ?? 45;
  int get occupiedBeds => hospitalStats['occupiedBeds'] ?? 78;
  int get totalBeds => availableBeds + occupiedBeds;
  bool get hasAlerts => incomingCases > 3;
  int get pendingRequestsCount => pendingRequests.length;

  String get displayHospitalName =>
      _hospitalName ?? hospitalStats['hospitalName'] ?? 'Hospital';

  @override
  void initState() {
    super.initState();
    
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: primaryRed,
      statusBarIconBrightness: Brightness.light,
    ));

    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

  _initializeHospitalData(); // this handles everything in correct order
  }

  void _initSocketListeners() {
    SocketService.onIncidentUpdated((data) {
      print('🏥 Incident updated: $data');
      if (mounted) _loadHospitalData();
    });

    SocketService.onDriverAssigned((data) {
      print('🚑 Driver assigned to incident: $data');
      if (mounted) _loadHospitalData();
    });

    SocketService.onHospitalRequest((data) {
      print('🏥 NEW HOSPITAL REQUEST!');
      print('📦 Request data: $data');
      if (!mounted) return;
      
      setState(() {
        _showRequestBanner = true;
        _pendingRequest = data;
        pendingRequests.insert(0, data);
      });
      
      _triggerVibration(type: 'heavy');
    });

    SocketService.onHospitalResponse((data) {
      print('🏥 Hospital response received: $data');
      if (!mounted) return;
      _loadHospitalData();
      _loadPendingRequests();
    });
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
      }
    } catch (e) {
      print('Vibration error: $e');
    }
  }

Future<void> _initializeHospitalData() async {
  print('🏥 Initializing hospital data...');
  
  // Step 1: Load user FIRST — fully awaited
  final userData = await _loadCurrentUser();
  
  final hospitalId = userData?['_id']?.toString() 
                  ?? userData?['id']?.toString();
  
  print('🏥 Hospital user ID after load: $hospitalId');
  
  if (hospitalId == null || hospitalId.isEmpty) {
    print('❌ No hospital ID found. userData: $userData');
  } else {
    // Step 2: Store the ID so it auto-joins on connect (and reconnect)
    // This works whether socket is already connected or not
    SocketService.joinHospitalRoom(hospitalId);
    
    // Step 3: If socket already connected, the join was emitted immediately
    // If not connected yet, onConnect handler will emit it automatically
    print('🏥 joinHospitalRoom called with: $hospitalId');
  }

  // Step 4: Initialize socket only if not already done
  SocketService.initialize();

  _initSocketListeners();

  await HospitalService.fixHospitalStatus();
  await _loadHospitalData();
  await _loadPendingRequests();
}

  Future<Map<String, dynamic>?> _loadCurrentUser() async {
  try {
    final storedResult = await AuthService.getStoredUser();
    if (storedResult['success'] == true) {
      final userData = storedResult['data'];
      setState(() {
        currentUser = userData;
        _hospitalName = userData?['hospital'];
      });
      print('👤 Hospital user loaded from storage:');
      print('   _id: ${userData?['_id']}');
      print('   id: ${userData?['id']}');
      print('   hospital: ${userData?['hospital']}');
      return userData;
    }
    print('❌ No stored user data found');
  } catch (e) {
    print('❌ Error loading current user: $e');
  }
  return null;
}

 Future<void> _loadPendingRequests() async {
  try {
    final result = await HospitalService.getPendingRequests();
    print('📥 Pending requests raw result: $result');
    
    if (result['success'] == true) {
      // Handle both array and object response formats
      final rawData = result['data'];
      List<Map<String, dynamic>> requests = [];
      
      if (rawData is List) {
        requests = List<Map<String, dynamic>>.from(rawData);
      } else if (rawData is Map && rawData['data'] is List) {
        requests = List<Map<String, dynamic>>.from(rawData['data']);
      }
      
      setState(() {
        pendingRequests = requests;
        _showRequestBanner = pendingRequests.isNotEmpty;
        if (pendingRequests.isNotEmpty) {
          _pendingRequest = pendingRequests.first;
        }
      });
      
      print('✅ Pending requests loaded: ${pendingRequests.length}');
    }
  } catch (e) {
    print('❌ Error loading pending requests: $e');
  }
}

  Future<void> _loadHospitalData() async {
    setState(() => _isLoading = true);
    try {
      final incidentsResult = await HospitalService.getHospitalIncidents();
      if (incidentsResult['success']) {
        dynamic incidentsData = incidentsResult['data'];
        setState(() {
          if (incidentsData is Map) {
            incomingIncidents = ((incidentsData['incoming'] ?? []) as List)
                .map((item) => Incident.fromJson(item))
                .toList();
            admittedIncidents = ((incidentsData['admitted'] ?? []) as List)
                .map((item) => Incident.fromJson(item))
                .toList();
            dischargedIncidents = ((incidentsData['discharged'] ?? []) as List)
                .map((item) => Incident.fromJson(item))
                .toList();
          }
        });
      }

      final statsResult = await DashboardService.getHospitalStats();
      if (statsResult['success']) {
        setState(() {
          hospitalStats = statsResult['data'] ?? {};
        });
      }
      
      _animController.forward(from: 0);
    } catch (e) {
      print('❌ Error loading hospital data: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _respondToRequest(
  String incidentId,
  String response, {
  String? reason,
}) async {
  // Store request data BEFORE removing from list
  final requestData = pendingRequests.firstWhere(
    (r) => r['incidentId']?.toString() == incidentId,
    orElse: () => _pendingRequest ?? {},
  );

  try {
    final result = await HospitalService.respondToHospitalRequest(
      incidentId,
      response,
      reason: response == 'rejected' ? reason : null,
    );

    if (result['success']) {
      setState(() {
        pendingRequests.removeWhere(
          (r) => r['incidentId']?.toString() == incidentId,
        );
        if (pendingRequests.isEmpty) {
          _showRequestBanner = false;
          _pendingRequest = null;
        } else {
          _pendingRequest = pendingRequests.first;
        }
      });

      if (response == 'accepted') {
        _showSnack('✅ Patient accepted! Driver is on the way.', successGreen);
        await _loadHospitalData();

        // ✅ OPEN LIVE TRACKING SCREEN
        if (mounted && requestData.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => HospitalTrackingScreen(
                requestData: requestData,
                incidentId: incidentId,
              ),
            ),
          ).then((_) => _loadHospitalData()); // refresh when returning
        }
      } else {
        _showSnack('Request rejected', primaryRed);
        await _loadHospitalData();
      }
    } else {
      _showSnack('Error: ${result['error']}', primaryRed);
    }
  } catch (e) {
    _showSnack('Error: $e', primaryRed);
  }
}

  @override
  void dispose() {
    _pulseController.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: backgroundGrey,
        appBar: _buildAppBar(),
        body: _isLoading ? _buildShimmerLoading() : _buildBody(),
        floatingActionButton: _buildFloatingActionButton(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      elevation: 0,
      backgroundColor: primaryRed,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: white),
        onPressed: () =>
            NavigationService.navigateWithReplacement(RouteNames.roleSelection),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hospital Dashboard',
            style: TextStyle(
              color: white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            displayHospitalName,
            style: TextStyle(
              color: white.withOpacity(0.9),
              fontSize: 11,
            ),
          ),
        ],
      ),
      actions: [
        Stack(
          children: [
            IconButton(
              icon: const Icon(Icons.notifications_none_rounded,
                  color: white, size: 26),
              onPressed: () => _showNotificationsDialog(),
            ),
            if (pendingRequestsCount > 0)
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
                    '$pendingRequestsCount',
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
                value: 'analytics',
                child: Row(children: [
                  Icon(Icons.analytics_rounded, size: 20, color: primaryRed),
                  SizedBox(width: 8),
                  Text('Analytics')
                ])),
            const PopupMenuItem(
                value: 'export',
                child: Row(children: [
                  Icon(Icons.download_rounded, size: 20, color: successGreen),
                  SizedBox(width: 8),
                  Text('Export Data')
                ])),
            const PopupMenuItem(
                value: 'settings',
                child: Row(children: [
                  Icon(Icons.settings_rounded, size: 20, color: textMedium),
                  SizedBox(width: 8),
                  Text('Settings')
                ])),
          ],
        ),
      ],
      // bottom: TabBar(
      //   onTap: (index) => setState(() => _selectedTabIndex = index),
      //   labelColor: white,
      //   unselectedLabelColor: white.withOpacity(0.7),
      //   indicatorColor: white,
      //   indicatorWeight: 3,
      //   labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      //   tabs: [
      //     Tab(
      //       child: Row(
      //         mainAxisSize: MainAxisSize.min,
      //         children: [
      //           const Text('Incoming'),
      //           const SizedBox(width: 6),
      //           Container(
      //             padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      //             decoration: BoxDecoration(
      //               color: white.withOpacity(0.2),
      //               borderRadius: BorderRadius.circular(10),
      //             ),
      //             child: Text(
      //               '${incomingIncidents.length}',
      //               style: const TextStyle(
      //                 color: white,
      //                 fontSize: 10,
      //                 fontWeight: FontWeight.bold,
      //               ),
      //             ),
      //           ),
      //         ],
      //       ),
      //     ),
      //     Tab(
      //       child: Row(
      //         mainAxisSize: MainAxisSize.min,
      //         children: [
      //           const Text('Admitted'),
      //           const SizedBox(width: 6),
      //           Container(
      //             padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      //             decoration: BoxDecoration(
      //               color: white.withOpacity(0.2),
      //               borderRadius: BorderRadius.circular(10),
      //             ),
      //             child: Text(
      //               '${admittedIncidents.length}',
      //               style: const TextStyle(
      //                 color: white,
      //                 fontSize: 10,
      //                 fontWeight: FontWeight.bold,
      //               ),
      //             ),
      //           ),
      //         ],
      //       ),
      //     ),
      //     Tab(
      //       child: Row(
      //         mainAxisSize: MainAxisSize.min,
      //         children: [
      //           const Text('Discharged'),
      //           const SizedBox(width: 6),
      //           Container(
      //             padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      //             decoration: BoxDecoration(
      //               color: white.withOpacity(0.2),
      //               borderRadius: BorderRadius.circular(10),
      //             ),
      //             child: Text(
      //               '${dischargedIncidents.length}',
      //               style: const TextStyle(
      //                 color: white,
      //                 fontSize: 10,
      //                 fontWeight: FontWeight.bold,
      //               ),
      //             ),
      //           ),
      //         ],
      //       ),
      //     ),
        // ],
      );
    
  }

  Widget _buildBody() {
    return RefreshIndicator(
      color: primaryRed,
      backgroundColor: white,
      onRefresh: () async {
        await _loadHospitalData();
        await _loadPendingRequests();
      },
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          decelerationRate: ScrollDecelerationRate.fast,
        ),
        slivers: [
          SliverToBoxAdapter(child: _buildHospitalGreeting()),
          if (_showRequestBanner && _pendingRequest != null)
            SliverToBoxAdapter(child: _buildRequestBanner(_pendingRequest!)),
          SliverToBoxAdapter(child: _buildStatisticsSection()),
          SliverToBoxAdapter(child: _buildQuickActions()),
          SliverToBoxAdapter(child: _buildSearchFilterBar()),
          SliverToBoxAdapter(child: _buildTabSelector()),
          if (_isLoading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(color: primaryRed)),
            )
          else
            SliverToBoxAdapter(child: _buildTabContent()),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }

  Widget _buildRequestBanner(Map<String, dynamic> request) {
    return GestureDetector(
      onTap: () => _showHospitalRequestDialog(request),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: warningOrange,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: warningOrange.withOpacity(0.4),
              blurRadius: 15,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (_, __) => Transform.scale(
                scale: 1.0 + 0.15 * _pulseController.value,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.emergency_rounded, color: white, size: 22),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🚑 NEW PATIENT REQUEST',
                      style: TextStyle(
                          color: white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          letterSpacing: 0.3)),
                  const SizedBox(height: 3),
                  Text(
                    'Driver: ${request['driverName']} · ETA: ${request['eta']} min',
                    style: TextStyle(color: white.withOpacity(0.9), fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('RESPOND',
                  style: TextStyle(
                      color: warningOrange,
                      fontWeight: FontWeight.bold,
                      fontSize: 11)),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => setState(() => _showRequestBanner = false),
              child: const Icon(Icons.close_rounded, color: white, size: 18),
            ),
          ],
        ),
      ).animate().slideY(begin: -1, duration: 400.ms).fadeIn(),
    );
  }

  void _showHospitalRequestDialog(Map<String, dynamic> request) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primaryRedLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.emergency, color: primaryRed, size: 20),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Incoming Patient Request',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textDark),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Driver', request['driverName'] ?? 'Unknown'),
              const SizedBox(height: 8),
              _buildDetailRow('Priority', request['priority'] ?? 'Medium',
                  color: _getPriorityColor(request['priority'] ?? 'medium')),
              const SizedBox(height: 8),
              _buildDetailRow('ETA', '${request['eta']} minutes'),
              const SizedBox(height: 8),
              _buildDetailRow('Distance', '${request['distance']} km'),
              const SizedBox(height: 8),
              _buildDetailRow('Condition', request['patientCondition'] ?? 'Not specified'),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: backgroundGrey,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Location', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(request['location']?['address'] ?? 'Unknown'),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _respondToRequest(request['incidentId'], 'rejected', 
                  reason: 'Hospital at capacity');
            },
            style: TextButton.styleFrom(
              foregroundColor: primaryRed,
            ),
            child: const Text('REJECT', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _showAcceptDialog(request);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: successGreen,
              foregroundColor: white,
            ),
            child: const Text('ACCEPT', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showAcceptDialog(Map<String, dynamic> request) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: successGreen.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle, color: successGreen, size: 20),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Accept Patient',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textDark),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Accept patient from ${request['driverName']}?',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'ETA: ${request['eta']} minutes',
              style: TextStyle(color: textMedium),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: textMedium)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _respondToRequest(request['incidentId'], 'accepted');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: successGreen,
              foregroundColor: white,
            ),
            child: const Text('ACCEPT', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: textLight, fontSize: 13)),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: color ?? textDark,
                fontSize: 13,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHospitalGreeting() {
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
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_getGreeting(),
                    style: const TextStyle(color: textMedium, fontSize: 14)),
                const SizedBox(height: 4),
                const Text('Hospital Operations',
                    style: TextStyle(
                        color: textDark,
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(_getFormattedDate(),
                    style: const TextStyle(color: textLight, fontSize: 12)),
              ],
            ),
          ),
          if (hasAlerts)
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) => Transform.scale(
                scale: 1.0 + 0.08 * _pulseController.value,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: primaryRedLight,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.warning_amber_rounded,
                      color: primaryRed, size: 28),
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primaryRedLight,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.local_hospital_rounded,
                  color: primaryRed, size: 28),
            ),
        ],
      ),
    );
  }

 Widget _buildStatisticsSection() {
  // Calculate dynamic card width based on screen size
  final screenWidth = MediaQuery.of(context).size.width;
  final cardWidth = (screenWidth - 52) / 4; // 16 padding left/right + 20 spacing
  
  return Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'HOSPITAL OVERVIEW',
          style: TextStyle(
            color: textLight,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        // FIXED: Responsive grid with flexible cards
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - 30) / 4; // 3 gaps of 10px
            return Row(
              children: [
                _buildResponsiveStatCard('Total', totalCases.toString(),
                    Icons.people_rounded, primaryRed, width: cardWidth),
                const SizedBox(width: 10),
                _buildResponsiveStatCard('Incoming', incomingCases.toString(),
                    Icons.emergency_rounded, warningOrange, width: cardWidth),
                const SizedBox(width: 10),
                _buildResponsiveStatCard('Admitted', admittedCases.toString(),
                    Icons.medical_services_rounded, Colors.blue, width: cardWidth),
                const SizedBox(width: 10),
                _buildResponsiveStatCard('Discharged', dischargedCases.toString(),
                    Icons.check_circle_rounded, successGreen, width: cardWidth),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        _buildBedAvailabilityCard(),
      ],
    ),
  );
}

Widget _buildResponsiveStatCard(
    String title, String value, IconData icon, Color color, {required double width}) {
  return SizedBox(
    width: width,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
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
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(height: 4),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
  );
}

  Widget _buildBedAvailabilityCard() {
    final occupancyRate = totalBeds > 0 ? (occupiedBeds / totalBeds * 100).round() : 0;
    
    return Container(
      padding: const EdgeInsets.all(16),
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
          const Text(
            'BED AVAILABILITY',
            style: TextStyle(
              color: textLight,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBedStat('Available', availableBeds.toString(),
                  successGreen, Icons.bed_rounded),
              _buildBedStat('Occupied', occupiedBeds.toString(),
                  primaryRed, Icons.person_rounded),
              _buildBedStat('Total', totalBeds.toString(),
                  textDark, Icons.hotel_rounded),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: occupiedBeds / (totalBeds > 0 ? totalBeds : 1),
            backgroundColor: primaryRedLight,
            valueColor: AlwaysStoppedAnimation<Color>(
              occupancyRate > 85 ? warningOrange : successGreen,
            ),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 8),
          Text(
            '$occupancyRate% Occupancy Rate',
            style: TextStyle(
              color: occupancyRate > 85 ? warningOrange : successGreen,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBedStat(String label, String value, Color color, IconData icon) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: textLight,
          ),
        ),
      ],
    );
  }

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
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('QUICK ACTIONS',
              style: TextStyle(
                  color: textLight,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5)),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildActionButton(
                icon: Icons.emergency_rounded,
                label: 'Incoming',
                count: incomingCases,
                isActive: _selectedTabIndex == 0,
                onTap: () => _tabController?.animateTo(0),
              ),
              const SizedBox(width: 12),
              _buildActionButton(
                icon: Icons.medical_services_rounded,
                label: 'Admitted',
                count: admittedCases,
                isActive: _selectedTabIndex == 1,
                onTap: () => _tabController?.animateTo(1),
              ),
              const SizedBox(width: 12),
              _buildActionButton(
                icon: Icons.check_circle_rounded,
                label: 'Discharged',
                count: dischargedCases,
                isActive: _selectedTabIndex == 2,
                onTap: () => _tabController?.animateTo(2),
              ),
              const SizedBox(width: 12),
              _buildActionButton(
                icon: Icons.analytics_rounded,
                label: 'Stats',
                count: null,
                isActive: false,
                onTap: () => _showAnalyticsDialog(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  TabController? get _tabController => DefaultTabController.of(context);

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    int? count,
    required bool isActive,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? primaryRedLight : backgroundGrey,
            borderRadius: BorderRadius.circular(12),
            border: isActive ? Border.all(color: primaryRed, width: 1) : null,
          ),
          child: Column(
            children: [
              Icon(icon,
                  color: isActive ? primaryRed : textMedium, size: 22),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      color: isActive ? primaryRed : textMedium,
                      fontSize: 10,
                      fontWeight: FontWeight.w600)),
              if (count != null)
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: isActive ? primaryRed : textLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$count',
                    style: const TextStyle(
                      color: white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchFilterBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: backgroundGrey,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderLight),
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search patients...',
                  hintStyle:
                      const TextStyle(color: textLight, fontSize: 13),
                  border: InputBorder.none,
                  prefixIcon: const Icon(Icons.search_rounded,
                      color: textLight, size: 20),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16),
                ),
                style: const TextStyle(fontSize: 13, color: textDark),
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
            ),
          ),
          const SizedBox(width: 12),
          PopupMenuButton<String>(
            icon: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: backgroundGrey,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderLight),
              ),
              child: const Icon(Icons.filter_list_rounded,
                  size: 20, color: textDark),
            ),
            onSelected: (value) => setState(() => _selectedFilter = value),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'all', child: Text('All')),
              const PopupMenuItem(value: 'urgent', child: Text('Urgent')),
              const PopupMenuItem(value: 'stable', child: Text('Stable')),
              const PopupMenuItem(value: 'critical', child: Text('Critical')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabSelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Text(
            _selectedTabIndex == 0
                ? 'INCOMING PATIENTS'
                : _selectedTabIndex == 1
                    ? 'ADMITTED PATIENTS'
                    : 'DISCHARGED PATIENTS',
            style: const TextStyle(
                color: textLight,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: primaryRedLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _selectedTabIndex == 0
                  ? '${incomingIncidents.length}'
                  : _selectedTabIndex == 1
                      ? '${admittedIncidents.length}'
                      : '${dischargedIncidents.length}',
              style: const TextStyle(
                  color: primaryRed,
                  fontSize: 10,
                  fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_selectedTabIndex) {
      case 1:
        return _buildAdmittedTab();
      case 2:
        return _buildDischargedTab();
      default:
        return _buildIncomingTab();
    }
  }

  Widget _buildIncomingTab() {
    final filtered = _searchQuery.isEmpty
        ? incomingIncidents
        : incomingIncidents.where((i) =>
            i.description?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
            i.id.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

    return _buildIncidentsList(filtered, showAdmitActions: true, emptyMessage: 'No incoming patients');
  }

  Widget _buildAdmittedTab() {
    final filtered = _searchQuery.isEmpty
        ? admittedIncidents
        : admittedIncidents.where((i) =>
            i.description?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
            i.id.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

    return _buildIncidentsList(filtered, showDischargeActions: true, emptyMessage: 'No admitted patients');
  }

  Widget _buildDischargedTab() {
    final filtered = _searchQuery.isEmpty
        ? dischargedIncidents
        : dischargedIncidents.where((i) =>
            i.description?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
            i.id.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

    return _buildIncidentsList(filtered, emptyMessage: 'No discharged patients');
  }

  Widget _buildIncidentsList(List<Incident> incidents,
      {bool showAdmitActions = false, bool showDischargeActions = false, required String emptyMessage}) {
    if (incidents.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 100),
            Icon(Icons.inbox_rounded, size: 80, color: textLight),
            const SizedBox(height: 16),
            Text(emptyMessage,
                style: const TextStyle(color: textLight, fontSize: 16)),
            const SizedBox(height: 8),
            Text('New entries will appear here',
                style: TextStyle(color: textLight.withOpacity(0.7), fontSize: 13)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: incidents.length,
      itemBuilder: (context, index) {
        final incident = incidents[index];
        final isSelected = _selectedIncidents.contains(incident.id);
        final hasPendingRequest = pendingRequests.any((r) => r['incidentId'] == incident.id);
        
        return Column(
          children: [
            if (index > 0) const SizedBox(height: 12),
            FadeTransition(
              opacity: _animController,
              child: GestureDetector(
                onLongPress: () => _toggleIncidentSelection(incident.id),
                child: Stack(
                  children: [
                    _buildHospitalIncidentCard(
                      incident,
                      showAdmitActions: showAdmitActions,
                      showDischargeActions: showDischargeActions,
                      hasPendingRequest: hasPendingRequest,
                    ),
                    if (isSelected)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                              color: primaryRed, shape: BoxShape.circle),
                          child: const Icon(Icons.check_rounded,
                              color: white, size: 14),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHospitalIncidentCard(
    Incident incident, {
    bool showAdmitActions = false,
    bool showDischargeActions = false,
    bool hasPendingRequest = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with status
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _getPatientStatusColor(incident).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.person_rounded,
                    color: _getPatientStatusColor(incident),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Patient #${incident.id.substring(0, 8)}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: _getPriorityColor(
                                      incident.priority ?? 'medium')
                                  .withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _getPriorityColor(
                                    incident.priority ?? 'medium'),
                              ),
                            ),
                            child: Text(
                              (incident.priority ?? 'medium').toUpperCase(),
                              style: TextStyle(
                                color: _getPriorityColor(
                                    incident.priority ?? 'medium'),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: _getPatientStatusColor(incident)
                                  .withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _getPatientStatusColor(incident),
                              ),
                            ),
                            child: Text(
                              incident.hospitalStatus?.toUpperCase() ??
                                  'PENDING',
                              style: TextStyle(
                                color: _getPatientStatusColor(incident),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (hasPendingRequest)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: warningOrange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: warningOrange),
                              ),
                              child: const Text(
                                'REQUEST',
                                style: TextStyle(
                                  color: warningOrange,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Patient details
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(height: 16),
                _buildInfoRow(Icons.access_time_rounded,
                    'Arrival: ${_formatDateTime(incident.createdAt ?? DateTime.now())}'),
                const SizedBox(height: 8),
                _buildInfoRow(Icons.location_on_rounded,
                    incident.location?.address ?? 'Location unknown'),
                const SizedBox(height: 8),
                if (incident.assignedTo?.driverName != null)
                  _buildInfoRow(Icons.directions_car_rounded,
                      'Driver: ${incident.assignedTo!.driverName}'),
                if (incident.patientStatus?.condition != null)
                  _buildInfoRow(Icons.medical_information_rounded,
                      'Condition: ${incident.patientStatus!.condition}'),
                if (incident.description != null && incident.description!.isNotEmpty)
                  _buildInfoRow(Icons.description_rounded,
                      incident.description!),
              ],
            ),
          ),

          // Action buttons
          if (showAdmitActions || showDischargeActions)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: const BorderSide(color: primaryRed),
                      ),
                      icon: Icon(Icons.visibility, size: 18, color: primaryRed),
                      label: Text(
                        'Details',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: primaryRed,
                          fontSize: 13,
                        ),
                      ),
                      onPressed: () => _viewPatientDetails(incident),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: showAdmitActions
                            ? successGreen
                            : warningOrange,
                        foregroundColor: white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(
                        showAdmitActions
                            ? Icons.medical_services_rounded
                            : Icons.exit_to_app_rounded,
                        size: 18,
                      ),
                      label: Text(
                        showAdmitActions ? 'Admit' : 'Discharge',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      onPressed: showAdmitActions
                          ? () => _admitPatient(incident)
                          : () => _dischargePatient(incident),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: textLight),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: textDark,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 3,
      itemBuilder: (context, index) {
        return Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: white,
              borderRadius: BorderRadius.circular(16),
            ),
            height: 200,
          ),
        );
      },
    );
  }

  Widget _buildFloatingActionButton() {
    return FloatingActionButton(
      onPressed: () {
        setState(() => _isLoading = true);
        _pulseController.repeat();
        Future.wait([_loadHospitalData(), _loadPendingRequests()]).then((_) {
          _pulseController.stop();
          _pulseController.reset();
          _showSnack('Dashboard refreshed', successGreen);
        });
      },
      backgroundColor: primaryRed,
      elevation: 2,
      child: RotationTransition(
        turns: _pulseController,
        child: const Icon(Icons.refresh, color: white, size: 24),
      ),
    );
  }

  void _admitPatient(Incident incident) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: successGreen.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(Icons.medical_services_rounded, color: successGreen, size: 20),
          ),
          const SizedBox(width: 12),
          const Text('Admit Patient', style: TextStyle(color: textDark, fontSize: 18, fontWeight: FontWeight.bold)),
        ]),
        content: const Text('Assign bed and admit this patient?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: successGreen),
            child: const Text('Admit'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    
    try {
      await HospitalService.updateHospitalWorkflowStatus(
        incident.id, 'admitted',
        medicalNotes: 'Patient admitted',
        doctor: 'Dr. ${_hospitalName ?? 'Hospital'}',
        bedNumber: 'BED-${(admittedIncidents.length + 1).toString().padLeft(2, '0')}',
      );
      await _loadHospitalData();
      _showSnack('✅ Patient admitted successfully', successGreen);
    } catch (e) {
      _showSnack('Error: $e', primaryRed);
    }
  }

  void _dischargePatient(Incident incident) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: warningOrange.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(Icons.exit_to_app_rounded, color: warningOrange, size: 20),
          ),
          const SizedBox(width: 12),
          const Text('Discharge Patient', style: TextStyle(color: textDark, fontSize: 18, fontWeight: FontWeight.bold)),
        ]),
        content: const Text('Confirm patient discharge?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: warningOrange),
            child: const Text('Discharge'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    
    try {
      await HospitalService.updateHospitalWorkflowStatus(incident.id, 'discharged');
      await _loadHospitalData();
      _showSnack('✅ Patient discharged successfully', successGreen);
    } catch (e) {
      _showSnack('Error: $e', primaryRed);
    }
  }

  void _viewPatientDetails(Incident incident) {
    final pendingRequest = pendingRequests.firstWhere(
      (r) => r['incidentId'] == incident.id,
      orElse: () => <String, dynamic>{},
    );
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(color: primaryRedLight, shape: BoxShape.circle),
            child: const Icon(Icons.info_rounded, color: primaryRed, size: 20),
          ),
          const SizedBox(width: 12),
          const Text('Patient Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textDark)),
        ]),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Patient ID', incident.id),
              _buildDetailRow('Status', incident.hospitalStatus ?? 'Pending'),
              _buildDetailRow('Priority', incident.priority ?? 'Medium'),
              _buildDetailRow('Arrival', _formatDateTime(incident.createdAt ?? DateTime.now())),
              _buildDetailRow('Location', incident.location?.address ?? 'Unknown'),
              if (incident.assignedTo?.driverName != null)
                _buildDetailRow('Driver', incident.assignedTo!.driverName!),
              if (incident.patientStatus?.condition != null)
                _buildDetailRow('Condition', incident.patientStatus!.condition!),
              if (pendingRequest.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: warningOrange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: warningOrange),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('PENDING REQUEST', style: TextStyle(fontWeight: FontWeight.bold, color: warningOrange)),
                      const SizedBox(height: 8),
                      Text('Driver: ${pendingRequest['driverName'] ?? 'Unknown'}'),
                      Text('ETA: ${pendingRequest['eta'] ?? '?'} minutes'),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          if (pendingRequest.isNotEmpty)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _showHospitalRequestDialog(pendingRequest);
              },
              style: ElevatedButton.styleFrom(backgroundColor: warningOrange),
              child: const Text('Respond'),
            ),
          if (incident.hospitalStatus == 'incoming' && pendingRequest.isEmpty)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _admitPatient(incident);
              },
              style: ElevatedButton.styleFrom(backgroundColor: successGreen),
              child: const Text('Admit'),
            ),
          if (incident.hospitalStatus == 'admitted')
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _dischargePatient(incident);
              },
              style: ElevatedButton.styleFrom(backgroundColor: warningOrange),
              child: const Text('Discharge'),
            ),
        ],
      ),
    );
  }

  void _toggleIncidentSelection(String id) {
    setState(() {
      if (_selectedIncidents.contains(id)) {
        _selectedIncidents.remove(id);
      } else {
        _selectedIncidents.add(id);
      }
    });
  }

  void _showNotificationsDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(color: primaryRedLight, shape: BoxShape.circle),
            child: const Icon(Icons.notifications_rounded, color: primaryRed, size: 20),
          ),
          const SizedBox(width: 12),
          const Text('Notifications', style: TextStyle(color: textDark, fontSize: 18, fontWeight: FontWeight.bold)),
        ]),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pendingRequests.isNotEmpty)
                ...pendingRequests.map((request) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: warningOrange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: warningOrange),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.emergency, color: warningOrange),
                    title: Text('Request from ${request['driverName']}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('ETA: ${request['eta']} min'),
                    trailing: TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _showHospitalRequestDialog(request);
                      },
                      child: const Text('Respond'),
                    ),
                  ),
                )),
              _buildNotifItem('Incoming Patients', '$incomingCases patients arriving soon',
                  Icons.emergency_rounded, warningOrange),
              _buildNotifItem('Bed Status', '$availableBeds beds available',
                  Icons.bed_rounded, successGreen),
              _buildNotifItem('Daily Summary', '$admittedCases admitted, $dischargedCases discharged today',
                  Icons.summarize_rounded, Colors.blue),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context),
              child: const Text('Close', style: TextStyle(color: primaryRed, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _buildNotifItem(String title, String subtitle, IconData icon, Color color) {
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
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: textDark, fontWeight: FontWeight.w600, fontSize: 13)),
                Text(subtitle, style: const TextStyle(color: textLight, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAnalyticsDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hospital Analytics', style: TextStyle(color: textDark, fontSize: 18, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildAnalyticsRow('Total Patients', '$totalCases'),
            _buildAnalyticsRow('Incoming', '$incomingCases'),
            _buildAnalyticsRow('Admitted', '$admittedCases'),
            _buildAnalyticsRow('Discharged', '$dischargedCases'),
            _buildAnalyticsRow('Pending Requests', '${pendingRequests.length}'),
            _buildAnalyticsRow('Available Beds', '$availableBeds'),
            _buildAnalyticsRow('Occupancy Rate', '${totalBeds > 0 ? (occupiedBeds / totalBeds * 100).round() : 0}%'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close', style: TextStyle(color: primaryRed))),
        ],
      ),
    );
  }

  Widget _buildAnalyticsRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: textMedium)),
          Text(value, style: const TextStyle(color: textDark, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  void _handleMenuSelection(String value) {
    switch (value) {
      case 'analytics': _showAnalyticsDialog(); break;
      case 'export': _showSnack('Export feature coming soon', primaryRed); break;
      case 'settings':
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Settings'),
            content: const Text('Hospital settings will be available in the next update.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close', style: TextStyle(color: primaryRed)))],
          ),
        );
        break;
    }
  }

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message, style: const TextStyle(color: white)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  Color _getPatientStatusColor(Incident incident) {
    switch (incident.hospitalStatus?.toLowerCase()) {
      case 'incoming': return warningOrange;
      case 'admitted': return Colors.blue;
      case 'discharged': return successGreen;
      default: return textLight;
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent': case 'critical': return primaryRed;
      case 'high': return warningOrange;
      case 'medium': return Colors.blue;
      default: return textLight;
    }
  }

  String _getGreeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _getFormattedDate() => DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now());

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes} min ago';
    if (difference.inDays < 1) return '${difference.inHours} hours ago';
    return DateFormat('MMM d, h:mm a').format(dateTime);
  }
}