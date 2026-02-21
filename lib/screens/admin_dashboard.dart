import 'dart:async';
import 'package:flutter/material.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:incident_reporting_app/widgets/incident_card.dart';
import 'package:shimmer/shimmer.dart';
import 'package:lottie/lottie.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:incident_reporting_app/services/admin_service.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with TickerProviderStateMixin {
  late AnimationController _refreshController;
  late AnimationController _pulseController;

  bool _isLoading = true;
  int _selectedTabIndex = 0;
  String _searchQuery = '';
  String _selectedFilter = 'all';
  List<String> _selectedIncidents = [];

  // Real data from backend
  List<Incident> pendingIncidents = [];
  List<Incident> processedIncidents = [];
  List<Incident> allIncidents = [];
  Map<String, dynamic> dashboardStats = {};
  Map<String, dynamic> adminDashboardData = {};
  Map<String, dynamic> systemAnalytics = {};
  List<dynamic> userStats = [];
  List<dynamic> categoryStats = [];
  List<dynamic> departmentStats = [];

  // Computed getters for statistics
  int get totalReports => dashboardStats['totalIncidents'] ?? 0;
  int get pendingReview => dashboardStats['pendingIncidents'] ?? 0;
  int get approvedReports => dashboardStats['approvedIncidents'] ?? 0;
  int get completedReports => dashboardStats['completedIncidents'] ?? 0;
  int get rejectedReports =>
      totalReports - (pendingReview + approvedReports + completedReports);
  double get avgResponseTime =>
      (dashboardStats['avgResponseTime'] ?? 0).toDouble();
  bool get hasAlerts => pendingReview > 5;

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

    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);

    try {
      // Load admin dashboard data
      final dashboardResult = await AdminService.getAdminDashboard();

      if (dashboardResult['success']) {
        final data = dashboardResult['data'];
        print('📊 Dashboard data received: $data');

        setState(() {
          adminDashboardData = data;
          dashboardStats = data['overview'] ?? {};
          userStats = data['userStats'] ?? [];
          categoryStats = data['categoryStats'] ?? [];
          departmentStats = data['departmentStats'] ?? [];

          // Process recent incidents
          if (data['recentIncidents'] != null) {
            final recentIncidents = (data['recentIncidents'] as List)
                .map((item) => Incident.fromJson(item))
                .toList();

            // Separate pending and processed incidents
            pendingIncidents = recentIncidents
                .where((incident) => incident.status == 'pending')
                .toList();
            processedIncidents = recentIncidents
                .where((incident) => incident.status != 'pending')
                .toList();
            allIncidents = recentIncidents;

            print(
                '📝 Incidents loaded - Pending: ${pendingIncidents.length}, Processed: ${processedIncidents.length}');
          }
        });
      } else {
        print('❌ Failed to load dashboard: ${dashboardResult['error']}');
      }

      // Also load incidents separately for the incidents list
      await _loadIncidentsWithFilters();
    } catch (e) {
      print('💥 Error loading admin dashboard data: $e');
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

  Future<void> _loadIncidentsWithFilters() async {
    try {
      print(
          '🔍 Loading incidents with filters - Status: $_selectedFilter, Search: $_searchQuery');

      final result = await AdminService.getAdminIncidents(
        status: _selectedFilter == 'all' ? null : _selectedFilter,
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
      );

      if (result['success']) {
        final responseData = result['data'];
        final incidents = (responseData['data'] as List)
            .map((item) => Incident.fromJson(item))
            .toList();

        print('✅ Loaded ${incidents.length} incidents from API');

        setState(() {
          // Update all incidents lists
          pendingIncidents = incidents
              .where((incident) => incident.status == 'pending')
              .toList();
          processedIncidents = incidents
              .where((incident) => incident.status != 'pending')
              .toList();
          allIncidents = incidents;
        });
      } else {
        print('❌ Failed to load incidents: ${result['error']}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load incidents: ${result['error']}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('💥 Error loading filtered incidents: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading incidents: $e'),
          backgroundColor: Colors.red,
        ),
      );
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
      length: 2,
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
            'Admin Control Center',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'Incident Management System',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
          ),
        ],
      ),
      actions: [
        // Bulk selection indicator
        if (_selectedIncidents.isNotEmpty)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.blue),
            ),
            child: Text(
              '${_selectedIncidents.length} selected',
              style: TextStyle(
                color: Colors.blue[800],
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        Stack(
          children: [
            IconButton(
              icon: const Icon(Icons.notifications, color: Colors.black87),
              onPressed: () => _showNotificationsDialog(context),
            ),
            if (pendingReview > 0)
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
                    '$pendingReview',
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
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: Colors.black87),
          onSelected: (value) => _handleMenuSelection(value),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'analytics',
              child: Row(
                children: [
                  Icon(Icons.analytics, size: 20),
                  SizedBox(width: 8),
                  Text('View Analytics'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'export',
              child: Row(
                children: [
                  Icon(Icons.download, size: 20),
                  SizedBox(width: 8),
                  Text('Export Data'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'settings',
              child: Row(
                children: [
                  Icon(Icons.settings, size: 20),
                  SizedBox(width: 8),
                  Text('System Settings'),
                ],
              ),
            ),
          ],
        ),
      ],
      bottom: TabBar(
        onTap: (index) => setState(() => _selectedTabIndex = index),
        labelColor: Colors.red[600],
        unselectedLabelColor: Colors.grey[600],
        indicatorColor: Colors.red[600],
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        tabs: [
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Pending'),
                if (pendingIncidents.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.red[600],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${pendingIncidents.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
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
                const Text('Processed'),
                if (processedIncidents.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green[600],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${processedIncidents.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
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
        // Search and Filter Bar
        _buildSearchFilterBar(),

        // Main Content
        Expanded(
          child: TabBarView(
            children: [
              _buildPendingTab(),
              _buildProcessedTab(),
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
                  hintText: 'Search incidents...',
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.search, color: Colors.grey[500]),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onChanged: (value) {
                  setState(() => _searchQuery = value);
                  _debounceSearch();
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
              _loadIncidentsWithFilters();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'all', child: Text('All Incidents')),
              const PopupMenuItem(value: 'pending', child: Text('Pending')),
              const PopupMenuItem(value: 'approved', child: Text('Approved')),
              const PopupMenuItem(value: 'assigned', child: Text('Assigned')),
              const PopupMenuItem(value: 'completed', child: Text('Completed')),
              const PopupMenuItem(value: 'rejected', child: Text('Rejected')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPendingTab() {
    final filteredIncidents = _searchQuery.isEmpty
        ? pendingIncidents
        : pendingIncidents
            .where((incident) =>
                incident.description
                        ?.toLowerCase()
                        .contains(_searchQuery.toLowerCase()) ==
                    true ||
                incident.id
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()) ||
                incident.location.toString().toLowerCase()
                    .contains(_searchQuery.toLowerCase()))
            .toList();

    return SingleChildScrollView(
      child: Column(
        children: [
          // Alert Banner for high pending incidents
          if (hasAlerts)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.red[100]!, Colors.red[50]!],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.red[200]!),
              ),
              child: Row(
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: 1.0 + 0.1 * _pulseController.value,
                        child: Icon(
                          Icons.warning,
                          color: Colors.red[600],
                          size: 28,
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'High Priority Alert',
                          style: TextStyle(
                            color: Colors.red[800],
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$pendingReview incidents awaiting review. Immediate action required.',
                          style: TextStyle(
                            color: Colors.red[700],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward, color: Colors.red[600], size: 20),
                ],
              ),
            ).animate().fadeIn().slide(),

          // Bulk Actions Bar
          if (_selectedIncidents.isNotEmpty) _buildBulkActionsBar(),

          // Statistics Section
          _buildStatisticsSection(),
          const SizedBox(height: 16),

          // Pending Incidents List
          _buildPendingIncidentsList(filteredIncidents),
        ],
      ),
    );
  }

  Widget _buildProcessedTab() {
    final filteredIncidents = _searchQuery.isEmpty
        ? processedIncidents
        : processedIncidents
            .where((incident) =>
                incident.description
                        ?.toLowerCase()
                        .contains(_searchQuery.toLowerCase()) ==
                    true ||
                incident.id
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()) ||
                incident.location.toString()
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()))
            .toList();

    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 16),
          _buildProcessedStatistics(),
          const SizedBox(height: 16),
          _buildProcessedIncidentsList(filteredIncidents),
        ],
      ),
    );
  }

  Widget _buildBulkActionsBar() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Row(
        children: [
          Icon(Icons.checklist, color: Colors.blue[600], size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_selectedIncidents.length} incidents selected',
                  style: TextStyle(
                    color: Colors.blue[800],
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose an action to perform on all selected incidents',
                  style: TextStyle(
                    color: Colors.blue[600],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue[600],
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Bulk Actions',
                style: TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
            onSelected: (action) => _handleBulkAction(action),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'approve',
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 18),
                    SizedBox(width: 8),
                    Text('Approve Selected'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'reject',
                child: Row(
                  children: [
                    Icon(Icons.cancel, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text('Reject Selected'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'assign',
                child: Row(
                  children: [
                    Icon(Icons.assignment, color: Colors.blue, size: 18),
                    SizedBox(width: 8),
                    Text('Assign Department'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    Icon(Icons.clear_all, color: Colors.grey, size: 18),
                    SizedBox(width: 8),
                    Text('Clear Selection'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dashboard Overview',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 1.4,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              _buildStatCard(
                'Total Reports',
                totalReports.toString(),
                Icons.description,
                Colors.blue,
              ),
              _buildStatCard(
                'Pending Review',
                pendingReview.toString(),
                Icons.pending_actions,
                Colors.orange,
              ),
              _buildStatCard(
                'Approved',
                approvedReports.toString(),
                Icons.check_circle,
                Colors.green,
              ),
              _buildStatCard(
                'Completed',
                completedReports.toString(),
                Icons.done_all,
                Colors.purple,
              ),
            ],
          ),

          // Additional metrics
          const SizedBox(height: 16),
          _buildAdditionalMetrics(),
        ],
      ),
    );
  }

  Widget _buildProcessedStatistics() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Processing Summary',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 1.4,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              _buildStatCard(
                'Approved',
                approvedReports.toString(),
                Icons.check_circle,
                Colors.green,
              ),
              _buildStatCard(
                'Completed',
                completedReports.toString(),
                Icons.done_all,
                Colors.purple,
              ),
              _buildStatCard(
                'Rejected',
                rejectedReports.toString(),
                Icons.cancel,
                Colors.red,
              ),
              _buildStatCard(
                'Avg Response',
                '${avgResponseTime.toStringAsFixed(1)}m',
                Icons.timer,
                Colors.blue,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalMetrics() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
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
            'Performance Metrics',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMetricItem('Response Time',
                  '${avgResponseTime.toStringAsFixed(1)}m', Icons.timer),
              _buildMetricItem('Success Rate', '${_calculateSuccessRate()}%',
                  Icons.trending_up),
              _buildMetricItem(
                  'Active Users', '${_getActiveUsers()}', Icons.people),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.blue[600], size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color) {
    return Container(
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

  Widget _buildPendingIncidentsList(List<Incident> incidents) {
    if (incidents.isEmpty) {
      return _buildEmptyState(
        'No pending incidents',
        'All incidents have been reviewed and processed',
        Icons.check_circle_outline,
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: incidents.length,
      itemBuilder: (context, index) {
        final incident = incidents[index];
        final isSelected = _selectedIncidents.contains(incident.id);

        return Column(
          children: [
            if (index > 0) const SizedBox(height: 12),
            GestureDetector(
              onLongPress: () => _toggleIncidentSelection(incident.id),
              child: Stack(
                children: [
                  IncidentCard(
                    incident: incident,
                    isPending: true,
                    isAdminView: true,
                    onApprove: () => _approveIncident(incident),
                    onReject: () => _rejectIncident(incident),
                    onAssignDepartment: () => _showDepartmentDialog(incident),
                  ),
                  if (isSelected)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildProcessedIncidentsList(List<Incident> incidents) {
    if (incidents.isEmpty) {
      return _buildEmptyState(
        'No processed incidents',
        'Processed incidents will appear here',
        Icons.history,
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: incidents.length,
      itemBuilder: (context, index) {
        final incident = incidents[index];
        return Column(
          children: [
            if (index > 0) const SizedBox(height: 12),
            IncidentCard(
              incident: incident,
              isPending: false,
              isAdminView: true,
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState(String title, String subtitle, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Lottie.asset(
              'assets/animations/empty.json',
              width: 200,
              height: 200,
              repeat: true,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
          ],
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
    return FloatingActionButton.extended(
      onPressed: () => _refreshData(),
      backgroundColor: Colors.red[600],
      elevation: 4,
      icon: RotationTransition(
        turns: _refreshController,
        child: const Icon(Icons.refresh, color: Colors.white, size: 20),
      ),
      label: const Text(
        'Refresh',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );
  }

  // Action Methods
  void _refreshData() {
    setState(() => _isLoading = true);
    _refreshController.repeat();

    _loadDashboardData().then((_) {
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
                  'Dashboard refreshed successfully',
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

  void _approveIncident(Incident incident) async {
    // Show department selection dialog first
    final department = await _showDepartmentSelectionDialog();
    if (department == null) return; // User cancelled

    try {
      print(
          '✅ Approving incident: ${incident.id} with department: $department');

      final result = await AdminService.approveIncident(incident.id,
          department: department);

      if (result['success']) {
        // Refresh the entire dashboard data to get updated stats
        await _loadDashboardData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Incident ${incident.id} approved and assigned to $department'),
              backgroundColor: Colors.green,
            ),
          );
        }

        print('✅ Incident ${incident.id} approved successfully');
      } else {
        print('❌ Failed to approve incident: ${result['error']}');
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
      print('💥 Error approving incident: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error approving incident: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _rejectIncident(Incident incident) async {
    final reason = await _showRejectionReasonDialog();
    if (reason == null || reason.isEmpty) return;

    try {
      print('❌ Rejecting incident: ${incident.id}');

      final result = await AdminService.rejectIncident(incident.id, reason);

      if (result['success']) {
        // Refresh the entire dashboard data to get updated stats
        await _loadDashboardData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Incident ${incident.id} rejected successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }

        print('✅ Incident ${incident.id} rejected successfully');
      } else {
        print('❌ Failed to reject incident: ${result['error']}');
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
      print('💥 Error rejecting incident: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error rejecting incident: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String?> _showDepartmentSelectionDialog() {
    final departments = ['Edhi Foundation', 'Chippa Ambulance'];

    return showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assign Department'),
        content: const Text(
            'Select which ambulance service to assign this incident to:'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ...departments
              .map((dept) => ElevatedButton(
                    onPressed: () => Navigator.pop(context, dept),
                    child: Text(dept),
                  ))
              .toList(),
        ],
      ),
    );
  }

  Future<String?> _showRejectionReasonDialog() async {
    final TextEditingController reasonController = TextEditingController();

    return showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Rejection Reason'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Please provide a reason for rejecting this incident:'),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Enter reason for rejection...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, reasonController.text),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }

  void _showDepartmentDialog(Incident incident) {
    final departments = [
      'Edhi Foundation',
      'Chippa Ambulance',
      'Medical Emergency'
    ];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Assign Department',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Select department for incident ${incident.id}:',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              ...departments.map((dept) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.blue[100],
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.local_hospital,
                          color: Colors.blue[700],
                          size: 20,
                        ),
                      ),
                      title: Text(
                        dept,
                        style: const TextStyle(fontSize: 14),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      onTap: () {
                        Navigator.pop(context);
                        _assignToDepartment(incident, dept);
                      },
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }

void _assignToDepartment(Incident incident, String department) async {
    try {
      print('🏢 Assigning incident ${incident.id} to $department');

      final result =
          await AdminService.bulkAssignDepartment([incident.id], department);

      if (result['success']) {
        setState(() {
          // Update the incident status
          final index = pendingIncidents.indexWhere((i) => i.id == incident.id);
          if (index != -1) {
            // Using the static copyWith from IncidentService
            pendingIncidents[index] = IncidentService.copyWith(
              incident,
              status: 'assigned',
            );
          }
          _selectedIncidents.remove(incident.id);
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Incident ${incident.id} assigned to $department',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.blue,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          );
        }

        print('✅ Incident ${incident.id} assigned to $department successfully');
      } else {
        print('❌ Failed to assign department: ${result['error']}');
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
      print('💥 Error assigning department: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error assigning department: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  void _toggleIncidentSelection(String incidentId) {
    setState(() {
      if (_selectedIncidents.contains(incidentId)) {
        _selectedIncidents.remove(incidentId);
      } else {
        _selectedIncidents.add(incidentId);
      }
    });
  }

  void _handleBulkAction(String action) async {
    if (_selectedIncidents.isEmpty) return;

    print(
        '🔄 Processing bulk action: $action for ${_selectedIncidents.length} incidents');

    try {
      switch (action) {
        case 'approve':
          final department = await _showDepartmentSelectionDialog();
          if (department != null) {
            final result = await AdminService.bulkApproveIncidents(
                _selectedIncidents,
                department: department);
            if (result['success']) {
              _handleBulkActionSuccess('approved and assigned to $department');
            } else {
              _showBulkActionError(result['error']);
            }
          }
          break;

        case 'reject':
          final reason = await _showRejectionReasonDialog();
          if (reason != null && reason.isNotEmpty) {
            final result = await AdminService.bulkRejectIncidents(
                _selectedIncidents, reason);
            if (result['success']) {
              _handleBulkActionSuccess('rejected');
            } else {
              _showBulkActionError(result['error']);
            }
          }
          break;

        case 'assign':
          final department = await _showBulkDepartmentDialog();
          if (department != null) {
            final result = await AdminService.bulkAssignDepartment(
                _selectedIncidents, department);
            if (result['success']) {
              _handleBulkActionSuccess('assigned to $department');
            } else {
              _showBulkActionError(result['error']);
            }
          }
          break;

        case 'clear':
          setState(() => _selectedIncidents.clear());
          break;
      }
    } catch (e) {
      print('💥 Error in bulk action: $e');
      _showBulkActionError(e.toString());
    }
  }

  void _handleBulkActionSuccess(String action) {
    // Refresh the data to get updated incidents
    _loadDashboardData();

    setState(() {
      _selectedIncidents.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text('Successfully $action ${_selectedIncidents.length} incidents'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _showBulkActionError(String error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Bulk action failed: $error'),
        backgroundColor: Colors.red,
      ),
    );
  }

  Future<String?> _showBulkDepartmentDialog() async {
    final departments = [
      'Rescue 1122',
      'Fire Brigade',
      'Medical Emergency',
      'Traffic Police',
      'Bomb Disposal',
      'K-Electric',
    ];

    return showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assign Department to Selected Incidents'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: departments
                .map((dept) => ListTile(
                      title: Text(dept),
                      onTap: () => Navigator.pop(context, dept),
                    ))
                .toList(),
          ),
        ),
      ),
    );
  }

  void _showSuccessDialog(
      String title, String message, IconData icon, Color color) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 40),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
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
                color: Colors.red[100],
                shape: BoxShape.circle,
              ),
              child:
                  Icon(Icons.notifications, color: Colors.red[600], size: 20),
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
                'High Priority Incidents',
                '$pendingReview incidents require immediate attention',
                Icons.warning,
                Colors.red,
                'Just now',
              ),
              _buildNotificationItem(
                'System Update',
                'Dashboard data refreshed successfully',
                Icons.update,
                Colors.blue,
                '5 min ago',
              ),
              _buildNotificationItem(
                'New Reports',
                '${pendingIncidents.length} new incident reports submitted',
                Icons.description,
                Colors.orange,
                '15 min ago',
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
                color: Colors.red[600],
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
      String title, String subtitle, IconData icon, Color color, String time) {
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

  void _handleMenuSelection(String value) {
    switch (value) {
      case 'analytics':
        _showAnalyticsDialog();
        break;
      case 'export':
        _exportData();
        break;
      case 'settings':
        _showSystemSettings();
        break;
    }
  }

  void _showAnalyticsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('System Analytics'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAnalyticsItem('Total Incidents', totalReports.toString()),
              _buildAnalyticsItem('Pending Review', pendingReview.toString()),
              _buildAnalyticsItem('Avg Response Time',
                  '${avgResponseTime.toStringAsFixed(1)} minutes'),
              _buildAnalyticsItem(
                  'Success Rate', '${_calculateSuccessRate()}%'),
              _buildAnalyticsItem(
                  'Active Departments', '${departmentStats.length}'),
            ],
          ),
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

  Widget _buildAnalyticsItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  void _exportData() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Export feature coming soon...'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  void _showSystemSettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('System Settings'),
        content: const Text(
            'System settings configuration will be available in the next update.'),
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
  int _calculateSuccessRate() {
    if (totalReports == 0) return 0;
    double successRate = (completedReports / totalReports) * 100;
    return successRate.round();
  }

  int _getActiveUsers() {
    if (userStats.isEmpty) return 0;
    return userStats.fold<int>(
        0, (sum, stat) => sum + ((stat['active'] ?? 0) as int));
  }

  Timer? _debounceTimer;
  void _debounceSearch() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _loadIncidentsWithFilters();
    });
  }
}
