import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';
import 'package:lottie/lottie.dart';
import 'package:intl/intl.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/services/hospital_service.dart';
import 'package:incident_reporting_app/services/dashboard_service.dart';
import 'package:incident_reporting_app/services/auth_service.dart';
import 'package:incident_reporting_app/services/socket_service.dart';
import 'package:incident_reporting_app/widgets/incident_card.dart';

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

  List<Incident> incomingIncidents = [];
  List<Incident> admittedIncidents = [];
  List<Incident> dischargedIncidents = [];
  Map<String, dynamic> hospitalStats = {};
  Map<String, dynamic>? currentUser;
  String? _hospitalName;

  // Computed getters
  int get incomingCases => incomingIncidents.length;
  int get admittedCases => admittedIncidents.length;
  int get dischargedCases => dischargedIncidents.length;
  int get totalCases => incomingCases + admittedCases + dischargedCases;
  int get availableBeds => hospitalStats['availableBeds'] ?? 45;
  int get occupiedBeds => hospitalStats['occupiedBeds'] ?? 78;
  int get totalBeds => availableBeds + occupiedBeds;
  bool get hasAlerts => incomingCases > 3;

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

    _initializeHospitalData();
    _initSocketListeners();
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
  }

  Future<void> _initializeHospitalData() async {
    print('🏥 Initializing hospital data...');
    
    await HospitalService.fixHospitalStatus();
    await _loadCurrentUser();
    await _loadHospitalData();

    print('✅ Hospital data initialization complete');
  }

  Future<void> _loadCurrentUser() async {
    try {
      final userResult = await AuthService.getCurrentUser();
      if (userResult['success']) {
        setState(() {
          currentUser = userResult['data'];
          _hospitalName = currentUser?['hospital'];
        });
        print('👤 Current hospital: $_hospitalName');
      }
    } catch (e) {
      print('❌ Error loading current user: $e');
    }
  }

  Future<void> _loadHospitalData() async {
    setState(() => _isLoading = true);

    try {
      print('🏥 Loading hospital data...');
      final incidentsResult = await HospitalService.getHospitalIncidents();

      if (incidentsResult['success']) {
        dynamic incidentsData = incidentsResult['data'];
        
        setState(() {
          if (incidentsData is Map) {
            final incoming = incidentsData['incoming'] ?? [];
            final admitted = incidentsData['admitted'] ?? [];
            final discharged = incidentsData['discharged'] ?? [];

            incomingIncidents = (incoming as List)
                .map((item) => Incident.fromJson(item))
                .toList();
            admittedIncidents = (admitted as List)
                .map((item) => Incident.fromJson(item))
                .toList();
            dischargedIncidents = (discharged as List)
                .map((item) => Incident.fromJson(item))
                .toList();

            print('✅ Loaded: Incoming=${incomingIncidents.length}, Admitted=${admittedIncidents.length}, Discharged=${dischargedIncidents.length}');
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
        appBar: _buildAppBar(context),
        body: _isLoading ? _buildShimmerLoading() : _buildBody(),
        floatingActionButton: _buildFloatingActionButton(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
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
              onPressed: () => _showNotificationsDialog(context),
            ),
            if (incomingCases > 0)
              Positioned(
                right: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: warningOrange,
                    shape: BoxShape.circle,
                    border: Border.all(color: white, width: 1.5),
                  ),
                  child: Text(
                    '$incomingCases',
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
      bottom: TabBar(
        onTap: (index) => setState(() => _selectedTabIndex = index),
        labelColor: white,
        unselectedLabelColor: white.withOpacity(0.7),
        indicatorColor: white,
        indicatorWeight: 3,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        tabs: [
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Incoming'),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${incomingIncidents.length}',
                    style: const TextStyle(
                      color: white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Admitted'),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${admittedIncidents.length}',
                    style: const TextStyle(
                      color: white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Discharged'),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${dischargedIncidents.length}',
                    style: const TextStyle(
                      color: white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return RefreshIndicator(
      color: primaryRed,
      backgroundColor: white,
      onRefresh: _loadHospitalData,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          decelerationRate: ScrollDecelerationRate.fast,
        ),
        slivers: [
          SliverToBoxAdapter(child: _buildHospitalGreeting()),
          SliverToBoxAdapter(child: _buildStatisticsSection()),
          SliverToBoxAdapter(child: _buildQuickActions()),
          SliverToBoxAdapter(child: _buildSearchFilterBar()),
          SliverToBoxAdapter(child: _buildTabSelector()),
          SliverFillRemaining(
            child: TabBarView(
              children: [
                _buildIncomingTab(),
                _buildAdmittedTab(),
                _buildDischargedTab(),
              ],
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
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
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 4,
            childAspectRatio: 0.9,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            children: [
              _buildStatCard('Total', totalCases.toString(),
                  Icons.people_rounded, primaryRed),
              _buildStatCard('Incoming', incomingCases.toString(),
                  Icons.emergency_rounded, warningOrange),
              _buildStatCard('Admitted', admittedCases.toString(),
                  Icons.medical_services_rounded, Colors.blue),
              _buildStatCard('Discharged', dischargedCases.toString(),
                  Icons.check_circle_rounded, successGreen),
            ],
          ),
          const SizedBox(height: 12),
          _buildBedAvailabilityCard(),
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

  Widget _buildIncomingTab() {
    final filteredIncidents = _searchQuery.isEmpty
        ? incomingIncidents
        : incomingIncidents.where((incident) =>
            incident.description?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
            incident.id.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

    return _buildIncidentsList(
      filteredIncidents,
      'No incoming patients',
      'Patients arriving from ambulance services will appear here',
      Icons.emergency_rounded,
      showAdmitActions: true,
    );
  }

  Widget _buildAdmittedTab() {
    final filteredIncidents = _searchQuery.isEmpty
        ? admittedIncidents
        : admittedIncidents.where((incident) =>
            incident.description?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
            incident.id.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

    return _buildIncidentsList(
      filteredIncidents,
      'No admitted patients',
      'Currently admitted patients will appear here',
      Icons.medical_services_rounded,
      showDischargeActions: true,
    );
  }

  Widget _buildDischargedTab() {
    final filteredIncidents = _searchQuery.isEmpty
        ? dischargedIncidents
        : dischargedIncidents.where((incident) =>
            incident.description?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
            incident.id.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

    return _buildIncidentsList(
      filteredIncidents,
      'No discharged patients',
      'Discharged patients will appear here',
      Icons.check_circle_outline_rounded,
    );
  }

  Widget _buildIncidentsList(
    List<Incident> incidents,
    String emptyTitle,
    String emptySubtitle,
    IconData emptyIcon, {
    bool showAdmitActions = false,
    bool showDischargeActions = false,
  }) {
    if (incidents.isEmpty) {
      return _buildEmptyState(emptyTitle, emptySubtitle, emptyIcon);
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: incidents.length,
      itemBuilder: (context, index) {
        final incident = incidents[index];
        return FadeTransition(
          opacity: _animController,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildHospitalIncidentCard(
              incident,
              showAdmitActions: showAdmitActions,
              showDischargeActions: showDischargeActions,
            ),
          ),
        );
      },
    );
  }

  Widget _buildHospitalIncidentCard(
    Incident incident, {
    bool showAdmitActions = false,
    bool showDischargeActions = false,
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
                      Row(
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
                          const SizedBox(width: 8),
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
                    'Arrival: ${_formatDateTime(incident.createdAt ?? DateTime.now())}',
                    textLight),
                const SizedBox(height: 8),
                _buildInfoRow(Icons.location_on_rounded,
                    incident.location?.address ?? 'Location unknown',
                    textLight),
                const SizedBox(height: 8),
                if (incident.assignedTo?.driverName != null)
                  _buildInfoRow(Icons.directions_car_rounded,
                      'Driver: ${incident.assignedTo!.driverName}', textLight),
                if (incident.patientStatus?.condition != null)
                  _buildInfoRow(Icons.medical_information_rounded,
                      'Condition: ${incident.patientStatus!.condition}',
                      textLight),
                if (incident.description != null && incident.description!.isNotEmpty)
                  _buildInfoRow(Icons.description_rounded,
                      incident.description!, textLight),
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

  Widget _buildInfoRow(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, size: 14, color: textLight),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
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

  Widget _buildEmptyState(String title, String subtitle, IconData icon) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
          color: white, borderRadius: BorderRadius.circular(20)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
                color: primaryRedLight, shape: BoxShape.circle),
            child: Icon(icon, size: 40, color: primaryRed.withOpacity(0.5)),
          ),
          const SizedBox(height: 16),
          Text(title,
              style: const TextStyle(
                  color: textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(subtitle,
              style: const TextStyle(color: textLight, fontSize: 13),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
        ],
      ),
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
      onPressed: _refreshData,
      backgroundColor: primaryRed,
      elevation: 2,
      child: RotationTransition(
        turns: _pulseController,
        child: const Icon(Icons.refresh, color: white, size: 24),
      ),
    );
  }

  void _refreshData() {
    setState(() => _isLoading = true);
    _pulseController.repeat();

    _loadHospitalData().then((_) {
      _pulseController.stop();
      _pulseController.reset();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text(
                  'Dashboard refreshed successfully',
                  style: TextStyle(fontSize: 14),
                ),
              ],
            ),
            backgroundColor: successGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    });
  }

  // ─── Action Methods ───────────────────────────────────────────────────────

  void _admitPatient(Incident incident) async {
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
              child: Icon(Icons.medical_services_rounded,
                  color: successGreen, size: 20),
            ),
            const SizedBox(width: 12),
            const Text('Admit Patient',
                style: TextStyle(color: textDark, fontSize: 18)),
          ],
        ),
        content: const Text(
          'Assign bed and admit this patient?',
          style: TextStyle(color: textMedium),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: textMedium)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                final result = await HospitalService.updateHospitalWorkflowStatus(
                  incident.id,
                  'admitted',
                  medicalNotes: 'Patient admitted to hospital',
                  treatment: 'Initial assessment',
                  doctor: 'Dr. ${_hospitalName ?? 'Hospital'}',
                  bedNumber: 'BED-${(admittedIncidents.length + 1).toString().padLeft(2, '0')}',
                );

                if (result['success']) {
                  await _loadHospitalData();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('✅ Patient admitted successfully'),
                        backgroundColor: successGreen,
                      ),
                    );
                  }
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: primaryRed,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: successGreen,
              foregroundColor: white,
            ),
            child: const Text('Admit'),
          ),
        ],
      ),
    );
  }

  void _dischargePatient(Incident incident) async {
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
                color: warningOrange.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.exit_to_app_rounded,
                  color: warningOrange, size: 20),
            ),
            const SizedBox(width: 12),
            const Text('Discharge Patient',
                style: TextStyle(color: textDark, fontSize: 18)),
          ],
        ),
        content: const Text(
          'Confirm patient discharge?',
          style: TextStyle(color: textMedium),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: textMedium)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                final result = await HospitalService.updateHospitalWorkflowStatus(
                  incident.id,
                  'discharged',
                  medicalNotes: 'Patient discharged after treatment',
                  treatment: 'Completed treatment',
                  doctor: 'Dr. ${_hospitalName ?? 'Hospital'}',
                );

                if (result['success']) {
                  await _loadHospitalData();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('✅ Patient discharged successfully'),
                        backgroundColor: successGreen,
                      ),
                    );
                  }
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: primaryRed,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: warningOrange,
              foregroundColor: white,
            ),
            child: const Text('Discharge'),
          ),
        ],
      ),
    );
  }

  void _viewPatientDetails(Incident incident) {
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
                color: primaryRedLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.info_rounded,
                  color: primaryRed, size: 20),
            ),
            const SizedBox(width: 12),
            const Text(
              'Patient Details',
              style: TextStyle(fontSize: 18, color: textDark),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Patient ID', incident.id),
              _buildDetailRow('Status', incident.hospitalStatus ?? 'Pending'),
              _buildDetailRow('Priority', incident.priority ?? 'Medium'),
              _buildDetailRow('Arrival Time', _formatDateTime(incident.createdAt ?? DateTime.now())),
              _buildDetailRow('Location', incident.location?.address ?? 'Unknown'),
              if (incident.assignedTo?.driverName != null)
                _buildDetailRow('Ambulance Driver', incident.assignedTo!.driverName!),
              if (incident.patientStatus?.condition != null)
                _buildDetailRow('Condition', incident.patientStatus!.condition!),
              if (incident.description != null)
                _buildDetailRow('Description', incident.description!),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: TextStyle(
                color: primaryRed,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          if (incident.hospitalStatus == 'incoming')
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _admitPatient(incident);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: successGreen,
              ),
              child: const Text('Admit Patient'),
            ),
          if (incident.hospitalStatus == 'admitted')
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _dischargePatient(incident);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: warningOrange,
              ),
              child: const Text('Discharge Patient'),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: textLight,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              color: textDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showNotificationsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
                color: primaryRedLight, shape: BoxShape.circle),
            child: const Icon(Icons.notifications_rounded,
                color: primaryRed, size: 20),
          ),
          const SizedBox(width: 12),
          const Text('Notifications',
              style: TextStyle(
                  color: textDark,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
        ]),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildNotifItem('Incoming Patients',
                  '$incomingCases patients arriving soon',
                  Icons.emergency_rounded, warningOrange),
              _buildNotifItem('Bed Status',
                  '$availableBeds beds available',
                  Icons.bed_rounded, successGreen),
              _buildNotifItem('Daily Summary',
                  '$admittedCases admitted, $dischargedCases discharged today',
                  Icons.summarize_rounded, Colors.blue),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close',
                  style: TextStyle(
                      color: primaryRed, fontWeight: FontWeight.w600))),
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
                    style: const TextStyle(color: textLight, fontSize: 11)),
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
        title: const Text('Hospital Analytics',
            style: TextStyle(
                color: textDark,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildAnalyticsRow('Total Patients', '$totalCases'),
            _buildAnalyticsRow('Incoming', '$incomingCases'),
            _buildAnalyticsRow('Admitted', '$admittedCases'),
            _buildAnalyticsRow('Discharged', '$dischargedCases'),
            _buildAnalyticsRow('Available Beds', '$availableBeds'),
            _buildAnalyticsRow('Occupancy Rate', '${totalBeds > 0 ? (occupiedBeds / totalBeds * 100).round() : 0}%'),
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

  Widget _buildAnalyticsRow(String label, String value) {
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

  void _handleMenuSelection(String value) {
    switch (value) {
      case 'analytics':
        _showAnalyticsDialog();
        break;
      case 'export':
        _showSnack('Export feature coming soon', primaryRed);
        break;
      case 'settings':
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            title: const Text('Settings'),
            content: const Text(
                'Hospital settings will be available in the next update.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close',
                      style: TextStyle(color: primaryRed))),
            ],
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

  // ─── Utility Methods ──────────────────────────────────────────────────────

  Color _getPatientStatusColor(Incident incident) {
    switch (incident.hospitalStatus?.toLowerCase()) {
      case 'incoming':
        return warningOrange;
      case 'admitted':
        return Colors.blue;
      case 'discharged':
        return successGreen;
      default:
        return textLight;
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return primaryRed;
      case 'high':
        return warningOrange;
      case 'medium':
        return Colors.blue;
      default:
        return textLight;
    }
  }

  String _getGreeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _getFormattedDate() =>
      DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now());

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours} hours ago';
    } else {
      return DateFormat('MMM d, h:mm a').format(dateTime);
    }
  }
}