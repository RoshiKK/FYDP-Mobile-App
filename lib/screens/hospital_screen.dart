import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';
import 'package:lottie/lottie.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/services/hospital_service.dart';
import 'package:incident_reporting_app/services/dashboard_service.dart';
import 'package:incident_reporting_app/services/auth_service.dart';
import 'package:incident_reporting_app/widgets/incident_card.dart';

class MainHospitalScreen extends StatefulWidget {
  const MainHospitalScreen({super.key});

  @override
  State<MainHospitalScreen> createState() => _MainHospitalScreenState();
}

class _MainHospitalScreenState extends State<MainHospitalScreen>
    with TickerProviderStateMixin {
  late AnimationController _refreshController;
  late AnimationController _pulseController;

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

  // Computed getters for statistics
  int get incomingCases => incomingIncidents.length;
  int get admittedCases => admittedIncidents.length;
  int get dischargedCases => dischargedIncidents.length;
  int get totalCases => incomingCases + admittedCases + dischargedCases;
  List<dynamic> get hospitalStatsList => hospitalStats['hospitalStats'] ?? [];
  String get displayHospitalName =>
      _hospitalName ?? hospitalStats['hospitalName'] ?? 'Hospital';

  // Add these new getters for the dashboard data
  int get incomingCasesFromStats => hospitalStats['incomingCases'] ?? 0;
  int get receivedCasesFromStats => hospitalStats['receivedCases'] ?? 0;
  List<dynamic> get incomingIncidentsList =>
      hospitalStats['incomingIncidents'] ?? [];

  @override
  void initState() {
    super.initState();
    _refreshController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();

    _initializeHospitalData();
  }

  Future<void> _initializeHospitalData() async {
    print('🏥 Initializing hospital data...');

    // STEP 1: Debug current situation
    print('=== STEP 1: Debugging current situation ===');
    await HospitalService.debugHospitalQuery();

    // STEP 2: Fix existing data
    print('=== STEP 2: Fixing hospital status ===');
    await HospitalService.fixHospitalStatus();

    // STEP 3: Load current user (renumbered)
    print('=== STEP 3: Loading current user ===');
    await _loadCurrentUser();

    // STEP 4: Load the actual data (renumbered)
    print('=== STEP 4: Loading hospital data ===');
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
      print('📊 PROCESSED INCIDENTS DATA TYPE: ${incidentsData.runtimeType}');
      
      setState(() {
        if (incidentsData is Map) {
          // FIXED: Direct access to the arrays
          final incoming = incidentsData['incoming'] ?? [];
          final admitted = incidentsData['admitted'] ?? [];
          final discharged = incidentsData['discharged'] ?? [];

          print('📊 Raw counts - Incoming: ${incoming.length}, Admitted: ${admitted.length}, Discharged: ${discharged.length}');

          incomingIncidents = (incoming as List)
              .map((item) => Incident.fromJson(item))
              .toList();
          admittedIncidents = (admitted as List)
              .map((item) => Incident.fromJson(item))
              .toList();
          dischargedIncidents = (discharged as List)
              .map((item) => Incident.fromJson(item))
              .toList();

          print('✅ Fixed: Incoming=${incomingIncidents.length}, Admitted=${admittedIncidents.length}, Discharged=${dischargedIncidents.length}');
        } else {
          print('❌ Incidents data is not a Map: ${incidentsData.runtimeType}');
          // Fallback to empty lists
          incomingIncidents = [];
          admittedIncidents = [];
          dischargedIncidents = [];
        }
      });
    } else {
      print('❌ Failed to get hospital incidents: ${incidentsResult['error']}');
    }

    // Load dashboard stats
    final statsResult = await DashboardService.getHospitalStats();
    if (statsResult['success']) {
      setState(() {
        hospitalStats = statsResult['data'] ?? {};
        print('📊 Dashboard stats loaded');
      });
    }
  } catch (e) {
    print('❌ Error loading hospital data: $e');
    print('❌ Stack trace: ${e.toString()}');
  } finally {
    setState(() => _isLoading = false);
  }
}

  @override
  void dispose() {
    _refreshController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: _buildAppBar(context),
        body: _isLoading ? _buildShimmerLoading() : _buildBody(),
        floatingActionButton: _buildFloatingActionButton(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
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
          'Hospital Dashboard',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          displayHospitalName,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 12,
          ),
        ),
      ],
    ),
    actions: [
      Stack(
        children: [
          IconButton(
            icon: const Icon(Icons.notifications, color: Colors.black87),
            onPressed: () => _showNotificationsDialog(context),
          ),
          if (incomingCases > 0)
            Positioned(
              right: 8,
              top: 8,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                constraints: const BoxConstraints(
                  minWidth: 16,
                  minHeight: 16,
                ),
                child: Text(
                  '$incomingCases',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
      IconButton(
        icon: const Icon(Icons.settings, color: Colors.black87),
        onPressed: () => _showSettingsDialog(),
      ),
    ],
    bottom: TabBar(
      isScrollable: true, // ← ADD THIS: Allows horizontal scrolling for tabs
      labelPadding: const EdgeInsets.symmetric(horizontal: 8), // ← Reduce padding
      onTap: (index) => setState(() => _selectedTabIndex = index),
      labelColor: Colors.blue[600]!,
      unselectedLabelColor: Colors.grey[600],
      indicatorColor: Colors.blue[600]!,
      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), // ← Smaller font
      unselectedLabelStyle: const TextStyle(fontSize: 12), // ← Smaller font
      tabs: [
        Tab(
          child: Row(
            mainAxisSize: MainAxisSize.min, // ← Ensure minimal size
            children: [
              const Text('Incoming'),
              if (incomingIncidents.isNotEmpty) ...[
                const SizedBox(width: 4), // ← Reduced spacing
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), // ← Smaller padding
                  decoration: BoxDecoration(
                    color: Colors.orange[600],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${incomingIncidents.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8, // ← Smaller font
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Tab(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Admitted'),
              if (admittedIncidents.isNotEmpty) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blue[600],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${admittedIncidents.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Tab(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Discharged'),
              if (dischargedIncidents.isNotEmpty) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green[600],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${dischargedIncidents.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

  Widget _buildBody() {
    return Column(
      children: [
        // Statistics Section - Fixed height to prevent overflow
        SizedBox(
          height: 180, // Fixed height
          child: _buildStatisticsSection(),
        ),

        // Search and Filter Bar
        _buildSearchFilterBar(),

        // Main Content - Use Expanded with proper constraints
        Expanded(
          child: TabBarView(
            children: [
              _buildIncomingTab(),
              _buildAdmittedTab(),
              _buildDischargedTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSearchFilterBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search patients...',
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.search, color: Colors.grey[500]),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onChanged: (value) {
                  setState(() => _searchQuery = value);
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          PopupMenuButton<String>(
            icon: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: const Icon(Icons.filter_list, size: 20),
            ),
            onSelected: (value) {
              setState(() => _selectedFilter = value);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'all', child: Text('All Patients')),
              const PopupMenuItem(value: 'urgent', child: Text('Urgent')),
              const PopupMenuItem(value: 'stable', child: Text('Stable')),
              const PopupMenuItem(value: 'critical', child: Text('Critical')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hospital Overview',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          // Use actual data from both local state and API
          SizedBox(
            height: 100,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildStatCard(
                    'Total Today',
                    totalCases.toString(),
                    Icons.local_hospital,
                    Colors.blue,
                  ),
                  const SizedBox(width: 12),
                  _buildStatCard(
                    'Incoming',
                    incomingCases.toString(), // Use local data
                    Icons.emergency,
                    Colors.orange,
                  ),
                  const SizedBox(width: 12),
                  _buildStatCard(
                    'Admitted',
                    admittedCases.toString(),
                    Icons.people,
                    Colors.purple,
                  ),
                  const SizedBox(width: 12),
                  _buildStatCard(
                    'Discharged',
                    dischargedCases.toString(),
                    Icons.check_circle,
                    Colors.green,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color) {
    return Container(
      width: 120, // Fixed width to prevent overflow
      padding: const EdgeInsets.all(12),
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
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ).animate().fadeIn(delay: const Duration(milliseconds: 100));
  }

  Widget _buildIncomingTab() {
    final filteredIncidents = _searchQuery.isEmpty
        ? incomingIncidents
        : incomingIncidents
            .where((incident) =>
                incident.description
                        ?.toLowerCase()
                        .contains(_searchQuery.toLowerCase()) ==
                    true ||
                incident.id
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()) ||
                (incident.reportedBy
                        ?.toString()
                        .toLowerCase()
                        
                        .contains(_searchQuery.toLowerCase()) ??
                    false))
            .toList();

    return _buildIncidentsList(
      filteredIncidents,
      'No incoming patients',
      'Patients arriving from ambulance services will appear here',
      Icons.airport_shuttle,
      showAdmitActions: true,
    );
  }

  Widget _buildAdmittedTab() {
    final filteredIncidents = _searchQuery.isEmpty
        ? admittedIncidents
        : admittedIncidents
            .where((incident) =>
                incident.description
                        ?.toLowerCase()
                        .contains(_searchQuery.toLowerCase()) ==
                    true ||
                incident.id
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()) ||
                (incident.reportedBy
                        ?.toString()
                        .toLowerCase()
                        .contains(_searchQuery.toLowerCase()) ??
                    false))
            .toList();

    return _buildIncidentsList(
      filteredIncidents,
      'No admitted patients',
      'Patients currently admitted will appear here',
      Icons.medical_services,
      showDischargeActions: true,
    );
  }

  Widget _buildDischargedTab() {
    final filteredIncidents = _searchQuery.isEmpty
        ? dischargedIncidents
        : dischargedIncidents
            .where((incident) =>
                incident.description
                        ?.toLowerCase()
                        .contains(_searchQuery.toLowerCase()) ==
                    true ||
                incident.id
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()) ||
                (incident.reportedBy
                        ?.toString().toLowerCase()
                        .contains(_searchQuery.toLowerCase()) ??
                    false))
            .toList();

    return _buildIncidentsList(
      filteredIncidents,
      'No discharged patients',
      'Discharged patients will appear here',
      Icons.check_circle_outline,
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
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildHospitalIncidentCard(
            incident,
            showAdmitActions: showAdmitActions,
            showDischargeActions: showDischargeActions,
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
          // Header with patient info
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Patient avatar
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _getPatientStatusColor(incident).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person,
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
                        'Patient ${incident.id.substring(0, 8)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        incident.description ?? 'Medical emergency',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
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
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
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
                                fontSize: 10,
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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPatientDetail(
                    'Arrival Time', _formatDateTime(incident.updatedAt ?? incident.createdAt ?? DateTime.now())),
                const SizedBox(height: 8),
                if (incident.location != null)
                  _buildPatientDetail('From Location', incident.location.toString()),
                const SizedBox(height: 8),
                if (incident.assignedTo!= null)
                  _buildPatientDetail(
                      'Ambulance Driver', _getDriverName(incident)),
                const SizedBox(height: 8),
                if (incident.patientStatus?.condition != null)
                  _buildPatientDetail(
                      'Condition', incident.patientStatus!.condition),
              ],
            ),
          ),

          // Actions for incoming patients (Admit)
          if (showAdmitActions && incident.hospitalStatus == 'incoming')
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
                        side: BorderSide(color: Colors.blue[400]!),
                      ),
                      icon: Icon(Icons.visibility,
                          size: 18, color: Colors.blue[600]),
                      label: Text(
                        'Details',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.blue[600],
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
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.medical_services, size: 18),
                      label: const Text(
                        'Admit',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      onPressed: () => _admitPatient(incident),
                    ),
                  ),
                ],
              ),
            ),

          // Actions for admitted patients (Discharge)
          if (showDischargeActions && incident.hospitalStatus == 'admitted')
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
                        side: BorderSide(color: Colors.blue[400]!),
                      ),
                      icon: Icon(Icons.visibility,
                          size: 18, color: Colors.blue[600]),
                      label: Text(
                        'Details',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.blue[600],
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
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.exit_to_app, size: 18),
                      label: const Text(
                        'Discharge',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      onPressed: () => _dischargePatient(incident),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ).animate().fadeIn().slideX(begin: -0.1, end: 0);
  }

  Widget _buildPatientDetail(String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(Icons.info_outline, size: 14, color: Colors.grey[600]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(String title, String subtitle, IconData icon) {
  return SingleChildScrollView(
    child: Container(
      constraints: BoxConstraints(
        minHeight: MediaQuery.of(context).size.height * 0.4,
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min, // ← CRITICAL: This prevents overflow
            children: [
              Icon(
                icon,
                size: 80, // Reduced size
                color: Colors.grey[300],
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16, // Reduced font size
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13, // Reduced font size
                  color: Colors.grey[500],
                ),
                textAlign: TextAlign.center,
                maxLines: 3, // Limit lines
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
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
              color: Colors.white,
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
    backgroundColor: Colors.blue[600],
    elevation: 1,
    mini: true, // makes the FAB small and circular
    child: RotationTransition(
      turns: _refreshController,
      child: const Icon(Icons.refresh, color: Colors.white, size: 18),
    ),
    shape: const CircleBorder(), // ensures perfect circle
  );
}

  // Action Methods
  void _refreshData() {
    setState(() => _isLoading = true);
    _refreshController.repeat();

    _loadHospitalData().then((_) {
      _refreshController.stop();
      _refreshController.reset();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text(
                  'Hospital data refreshed successfully',
                  style: TextStyle(fontSize: 14),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    });
  }

  void _admitPatient(Incident incident) async {
    try {
      final result = await HospitalService.updateHospitalWorkflowStatus(
        incident.id,
        'admitted',
        medicalNotes: 'Patient admitted to hospital',
        treatment: 'Initial assessment and admission',
        doctor: 'Dr. ${_hospitalName ?? 'Hospital'}',
        bedNumber:
            '${(admittedIncidents.length + 1).toString().padLeft(2, '0')}',
      );

      if (result['success']) {
        // Refresh data
        await _loadHospitalData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Patient ${incident.id.substring(0, 8)} admitted successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${result['error']}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error admitting patient: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _dischargePatient(Incident incident) async {
    try {
      final result = await HospitalService.updateHospitalWorkflowStatus(
        incident.id,
        'discharged',
        medicalNotes: 'Patient discharged after treatment',
        treatment: 'Completed treatment and recovery',
        doctor: 'Dr. ${_hospitalName ?? 'Hospital'}',
      );

      if (result['success']) {
        // Refresh data
        await _loadHospitalData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Patient ${incident.id.substring(0, 8)} discharged successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${result['error']}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error discharging patient: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _viewPatientDetails(Incident incident) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue[100],
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.medical_services,
                  color: Colors.blue[600], size: 20),
            ),
            const SizedBox(width: 12),
            const Text(
              'Patient Details',
              style: TextStyle(fontSize: 18),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Patient ID', incident.id),
              _buildDetailRow('Condition',
                  incident.patientStatus?.condition ?? 'Not specified'),
              _buildDetailRow('Arrival Time', _formatDateTime(incident.createdAt ?? DateTime.now())),
              _buildDetailRow('Location', incident.location as String),
              _buildDetailRow('Priority', incident.priority ?? 'Medium'),
              _buildDetailRow('Status', incident.hospitalStatus ?? 'Pending'),
              if (incident.assignedTo != null)
                _buildDetailRow('Ambulance Driver', _getDriverName(incident)),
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
                color: Colors.red[600],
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
                backgroundColor: Colors.green,
              ),
              child: const Text(
                'Admit Patient',
                style: TextStyle(color: Colors.white),
              ),
            ),
          if (incident.hospitalStatus == 'admitted')
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _dischargePatient(incident);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
              ),
              child: const Text(
                'Discharge Patient',
                style: TextStyle(color: Colors.white),
              ),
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
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.black87,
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
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue[100],
                shape: BoxShape.circle,
              ),
              child:
                  Icon(Icons.notifications, color: Colors.blue[600], size: 20),
            ),
            const SizedBox(width: 12),
            const Text(
              'Notifications',
              style: TextStyle(fontSize: 18),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildNotificationItem(
                'New Patient Arrival',
                'Patient from accident case is arriving in 5 minutes',
                Icons.emergency,
                Colors.orange,
                '5 min ago',
              ),
              _buildNotificationItem(
                'Bed Available',
                'ICU bed #12 is now available',
                Icons.airline_seat_individual_suite,
                Colors.green,
                '15 min ago',
              ),
              _buildNotificationItem(
                'Medication Alert',
                'Patient in room 204 requires medication',
                Icons.medication,
                Colors.red,
                '30 min ago',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: TextStyle(
                color: Colors.blue[600],
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationItem(
    String title,
    String subtitle,
    IconData icon,
    Color color,
    String time,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  time,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hospital Settings'),
        content: const Text(
            'Hospital settings configuration will be available in the next update.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // Utility Methods
  Color _getPatientStatusColor(Incident incident) {
    switch (incident.hospitalStatus?.toLowerCase()) {
      case 'incoming':
        return Colors.orange;
      case 'admitted':
        return Colors.blue;
      case 'discharged':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
        return Colors.red;
      case 'high':
        return Colors.orange;
      case 'medium':
        return Colors.yellow[700]!;
      case 'low':
        return Colors.green;
      default:
        return Colors.blue;
    }
  }

  String _getDriverName(Incident incident) {
  final driver = incident.assignedTo;
  if (driver != null) {
    return driver.driverName; // Use the property directly from the AssignedTo model
  }
  return 'Not assigned'; // Return default value if null
}
  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hours ago';
    } else {
      return '${difference.inDays} days ago';
    }
  }
}
