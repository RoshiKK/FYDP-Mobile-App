import 'package:flutter/material.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:shimmer/shimmer.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:incident_reporting_app/services/dashboard_service.dart';
import 'package:incident_reporting_app/services/user_service.dart';
import 'package:incident_reporting_app/services/auth_service.dart';

class DepartmentDashboard extends StatefulWidget {
  final String? departmentName;

  const DepartmentDashboard({
    super.key,
    this.departmentName,
  });

  @override
  State<DepartmentDashboard> createState() => _DepartmentDashboardState();
}

class _DepartmentDashboardState extends State<DepartmentDashboard>
    with TickerProviderStateMixin {
  late AnimationController _refreshController;
  late AnimationController _pulseController;

  bool _isLoading = false;
  int _selectedTabIndex = 0;

  List<Incident> activeIncidents = [];
  List<Map<String, dynamic>> drivers = [];
  Map<String, dynamic> departmentStats = {};
  String _actualDepartmentName = 'Loading...';

  int get totalToday => departmentStats['totalAssigned'] ?? 0;
  int get pendingAssignment => activeIncidents
      .where((i) => i.status == 'pending' || i.status == 'assigned')
      .length;
  int get inProgress =>
      activeIncidents.where((i) => i.status == 'in_progress').length;
  int get completed => departmentStats['completedToday'] ?? 0;
  int get avgResponseTime => 12;
  int get activeDrivers =>
      drivers.where((d) => d['status'] != 'OFFLINE').length;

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

  // FIX: Properly load user department
  _loadUserDepartmentWithVerification();
}

// NEW: Enhanced method to load user department
Future<void> _loadUserDepartmentWithVerification() async {
  try {
    print('🔍 Loading department with verification...');
    
    // First, get current user
    final userResult = await AuthService.getCurrentUser();
    
    if (userResult['success']) {
      final user = userResult['data'];
      
      // DEBUG: Log all user information
      print('👤 FULL USER DATA:');
      print('   Name: ${user['name']}');
      print('   Email: ${user['email']}');
      print('   Role: ${user['role']}');
      print('   Department from API: ${user['department']}');
      print('   Hospital: ${user['hospital']}');
      print('   All fields: ${user.keys.toList()}');
      
      // Get department - try multiple field names
      String? apiDepartment = user['department'];
      
      // FIXED: Use the correct department based on email
      final email = user['email']?.toString().toLowerCase() ?? '';
      
      // CRITICAL FIX: Determine department from email first
      if (email.contains('chippa')) {
        apiDepartment = 'Chippa Ambulance';
        print('📧 Department determined from email (Chippa): $apiDepartment');
      } else if (email.contains('edhi')) {
        apiDepartment = 'Edhi Foundation';
        print('📧 Department determined from email (Edhi): $apiDepartment');
      }
      // Only use API department if email detection fails
      else if (apiDepartment == null || apiDepartment.isEmpty) {
        print('⚠️ Department from API is empty, using email detection');
        
        if (email.contains('chippa')) {
          apiDepartment = 'Chippa Ambulance';
          print('🔧 Auto-detected from email: $apiDepartment');
        } else if (email.contains('edhi')) {
          apiDepartment = 'Edhi Foundation';
          print('🔧 Auto-detected from email: $apiDepartment');
        } else {
          apiDepartment = 'Emergency Department'; // Default fallback
        }
      }
      
      // FIXED: Use department from email detection, not widget parameter
      final finalDepartment = apiDepartment ?? 'Emergency Department';
      
      setState(() {
        _actualDepartmentName = finalDepartment;
      });
      
      print('✅ FINAL DEPARTMENT SET TO: "$_actualDepartmentName"');
      print('📧 User email: $email');
      
      // Now load data with the correct department
      await _loadDashboardData();
      
    } else {
      print('❌ Failed to load user data: ${userResult['error']}');
      
      // FIXED: Fallback based on login email
      // Try to get stored user data
      final storedResult = await AuthService.getStoredUser();
      if (storedResult['success']) {
        final storedUser = storedResult['data'];
        final storedEmail = storedUser['email']?.toString().toLowerCase() ?? '';
        
        String fallbackDepartment = 'Emergency Department';
        
        if (storedEmail.contains('chippa')) {
          fallbackDepartment = 'Chippa Ambulance';
        } else if (storedEmail.contains('edhi')) {
          fallbackDepartment = 'Edhi Foundation';
        }
        
        setState(() {
          _actualDepartmentName = fallbackDepartment;
        });
        
        print('📧 Fallback from stored email: $storedEmail');
        print('🏢 Fallback department: $fallbackDepartment');
      } else {
        // Ultimate fallback - should not happen with successful login
        setState(() {
          _actualDepartmentName = 'Emergency Department';
        });
        print('🚨 Emergency fallback to: "$_actualDepartmentName"');
      }
      
      await _loadDashboardData();
    }
  } catch (e) {
    print('💥 Error loading user department: $e');
    
    // Ultimate fallback based on URL/route parameter if available
    setState(() {
      _actualDepartmentName = widget.departmentName ?? 'Emergency Department';
    });
    
    print('🚨 Emergency fallback to: "$_actualDepartmentName"');
    
    await _loadDashboardData();
  }
}

  Future<void> _loadUserDepartment() async {
    // Get the actual department from the current user
    final userResult = await AuthService.getCurrentUser();
    if (userResult['success']) {
      final user = userResult['data'];
      setState(() {
        _actualDepartmentName =
            user['department'] ?? widget.departmentName ?? 'Edhi Foundation';
      });
      print('🏢 Actual user department: $_actualDepartmentName');

      // Now load data with correct department
      _loadDashboardData();
    } else {
      // Fallback to widget department name or default
      setState(() {
        _actualDepartmentName = widget.departmentName ?? 'Edhi Foundation';
      });
      _loadDashboardData();
    }
  }

  Future<void> _loadDashboardData() async {
    if (_actualDepartmentName.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      // Load all incidents and filter by department
      final incidentResponse = await IncidentService.getIncidents();
      
      if (incidentResponse.success) {
        final allIncidents = incidentResponse.data;

        print('All incidents loaded: ${allIncidents.length}');
        print('Department filter: $_actualDepartmentName');

        setState(() {
          // FIXED: Only show incidents that are assigned to this department AND not completed
          // AND don't have a driver assigned yet (available for assignment)
          activeIncidents = allIncidents.where((incident) {
            // Get assigned department from the assignedTo object
            final assignedDept = incident.assignedTo?.department;
            final isAssignedToDepartment = assignedDept == _actualDepartmentName;

            // Only show pending and assigned incidents WITHOUT drivers
            final hasNoDriver = incident.assignedTo?.driver == null || 
                                incident.assignedTo?.driver?.isEmpty == true;
            
            // Check if incident is available for driver assignment
            final isAvailableForAssignment = 
                (incident.status == 'assigned' || incident.status == 'pending') && 
                hasNoDriver &&
                incident.driverStatus != 'assigned' &&
                incident.driverStatus != 'transporting' &&
                incident.driverStatus != 'completed';

            final shouldShow = isAssignedToDepartment && isAvailableForAssignment;

            if (shouldShow) {
              print('🎯 AVAILABLE FOR ASSIGNMENT: ${incident.id} - Dept: $assignedDept - Status: ${incident.status} - Driver Status: ${incident.driverStatus} - Has Driver: ${!hasNoDriver}');
            }

            return shouldShow;
          }).toList();
          
          print('✅ Found ${activeIncidents.length} incidents available for driver assignment');
        });
      } else {
        print('❌ Failed to load incidents');
        setState(() {
          activeIncidents = [];
        });
      }

      // Load drivers with proper error handling and filtering
      await _loadDriversForDepartment();

      // Load department stats
      final statsResult = await DashboardService.getDepartmentDashboard();
      if (statsResult['success'] == true) {
        setState(() {
          departmentStats = statsResult['data'] ?? {};
        });
      }
    } catch (e) {
      print('❌ Error loading department data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }
// NEW METHOD: Properly load drivers for the department
  Future<void> _loadDriversForDepartment() async {
  try {
    print('🚗 Loading drivers for ACTUAL department: "$_actualDepartmentName"');
    
    // First, get all users
    final usersResult = await UserService.getUsers();
    
    if (usersResult['success'] == true) {
      List<dynamic> allUsers = [];
      
      // Handle response formats
      if (usersResult['data'] is List) {
        allUsers = usersResult['data'];
      } else if (usersResult['data'] is Map && 
                 usersResult['data']['data'] is List) {
        allUsers = usersResult['data']['data'];
      }
      
      print('📊 Total users in system: ${allUsers.length}');
      
      // FIX: Better department matching
      final departmentDrivers = allUsers.where((user) {
        if (user is! Map<String, dynamic>) return false;
        
        final userRole = user['role']?.toString().toLowerCase();
        final userDept = user['department']?.toString();
        final userStatus = user['status']?.toString().toLowerCase();
        
        // Check if user is a driver
        if (userRole != 'driver') {
          return false;
        }
        
        // Check department match with flexible comparison
        bool isInDepartment = false;
        
        if (userDept != null) {
          // Normalize department names
          final userDeptLower = userDept.toLowerCase();
          final actualDeptLower = _actualDepartmentName.toLowerCase();
          
          // Check for direct match
          if (userDeptLower == actualDeptLower) {
            isInDepartment = true;
          }
          // Check for partial match (e.g., "chippa" in "Chippa Ambulance")
          else if (actualDeptLower.contains('chippa') && userDeptLower.contains('chippa')) {
            isInDepartment = true;
          }
          else if (actualDeptLower.contains('edhi') && userDeptLower.contains('edhi')) {
            isInDepartment = true;
          }
        }
        
        // Check if active
        final isActive = userStatus == 'active' || userStatus == null;
        
        if (isInDepartment && isActive) {
          print('✅ Found matching driver: ${user['name']}');
          print('   - Driver Dept: "$userDept"');
          print('   - Actual Dept: "$_actualDepartmentName"');
        }
        
        return isInDepartment && isActive;
      }).toList();
      
      print('✅ Found ${departmentDrivers.length} drivers for "$_actualDepartmentName"');
      
      // Transform to consistent format
      final transformedDrivers = departmentDrivers.map((driver) {
        final driverMap = driver as Map<String, dynamic>;
        
        // Get department name - use the actual department for consistency
        String driverDept = _actualDepartmentName;
        if (driverMap['department'] != null) {
          // Use driver's department but normalize it
          final dept = driverMap['department'].toString();
          if (dept.toLowerCase().contains('chippa')) {
            driverDept = 'Chippa Ambulance';
          } else if (dept.toLowerCase().contains('edhi')) {
            driverDept = 'Edhi Foundation';
          } else {
            driverDept = dept;
          }
        }
        
        return {
          '_id': driverMap['_id']?.toString() ?? '',
          'id': driverMap['_id']?.toString() ?? '',
          'userId': driverMap['_id']?.toString() ?? '',
          'name': driverMap['name']?.toString() ?? 'Unknown Driver',
          'email': driverMap['email']?.toString() ?? '',
          'phone': driverMap['phone']?.toString() ?? 'No phone',
          'role': 'driver',
          'department': driverDept, // Use normalized department
          'ambulanceService': driverDept, // Same as department
          'drivingLicense': driverMap['drivingLicense']?.toString() ?? '',
          'status': driverMap['status']?.toString() ?? 'active',
        };
      }).toList();
      
      setState(() {
        drivers = List<Map<String, dynamic>>.from(transformedDrivers);
      });
      
      // Debug output
      print('📋 FINAL DRIVER LIST for "$_actualDepartmentName":');
      drivers.forEach((driver) {
        print('   🚗 ${driver['name']} - ${driver['department']} - ${driver['status']}');
      });
      
    } else {
      print('❌ Failed to load users: ${usersResult['error']}');
      setState(() {
        drivers = [];
      });
    }
  } catch (e) {
    print('💥 Error loading drivers: $e');
    setState(() {
      drivers = [];
    });
  }
}

// Add these helper methods to the _DepartmentDashboardState class:

  bool _isDepartmentMatch(String assignedDept, String userDept) {
    // Exact match
    if (assignedDept.toLowerCase() == userDept.toLowerCase()) return true;

    // Common department mappings
    final departmentMappings = {
      'edhi foundation': ['emergency department', 'edhi', 'ambulance service'],
      'chippa ambulance': [
        'emergency department',
        'chippa',
        'ambulance service'
      ],
      'emergency department': [
        'edhi foundation',
        'chippa ambulance',
        'ambulance service'
      ],
    };

    final assignedLower = assignedDept.toLowerCase();
    final userLower = userDept.toLowerCase();

    // Check if departments are related
    if (departmentMappings.containsKey(assignedLower)) {
      return departmentMappings[assignedLower]!.contains(userLower);
    }

    return false;
  }

  bool _isRelatedDepartment(String assignedDept, String userDept) {
    // Consider all ambulance services as related to emergency department
    final ambulanceServices = [
      'edhi foundation',
      'chippa ambulance',
      'rescue 1122'
    ];
    final assignedLower = assignedDept.toLowerCase();
    final userLower = userDept.toLowerCase();

    if (userLower == 'emergency department') {
      return ambulanceServices.contains(assignedLower);
    }

    return false;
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
        body: _isLoading
            ? _buildShimmerLoading()
            : TabBarView(
                children: [
                  _buildActiveIncidentsTab(),
                  _buildDriverManagementTab(),
                  _buildPerformanceTab(),
                ],
              ),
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
            'Department Dashboard',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            _actualDepartmentName,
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
            if (pendingAssignment > 0)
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
                    '$pendingAssignment',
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
          onPressed: () {},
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
                const Text('Active'),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.red[600],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${activeIncidents.length}',
                    style: const TextStyle(
                      color: Colors.white,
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
                const Text('Drivers'),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blue[600],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$activeDrivers',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Tab(text: 'Performance'),
        ],
      ),
    );
  }

  Widget _buildActiveIncidentsTab() {
    return SingleChildScrollView(
      child: Column(
        children: [
          if (pendingAssignment > 0)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange[100]!, Colors.orange[50]!],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.orange[200]!),
              ),
              child: Row(
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: 1.0 + 0.1 * _pulseController.value,
                        child: Icon(
                          Icons.warning_amber,
                          color: Colors.orange[700],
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
                          'Urgent Assignments',
                          style: TextStyle(
                            color: Colors.orange[800],
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$pendingAssignment incident(s) need driver assignment',
                          style: TextStyle(
                            color: Colors.orange[700],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward,
                      color: Colors.orange[700], size: 20),
                ],
              ),
            ).animate().fadeIn().slide(),
          _buildStatisticsSection(),
          const SizedBox(height: 16),
          _buildActiveIncidentsList(),
        ],
      ),
    );
  }

  Widget _buildDriverManagementTab() {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 16),
          _buildDriverStatistics(),
          const SizedBox(height: 16),
          _buildDriverManagementList(),
        ],
      ),
    );
  }

  Widget _buildPerformanceTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Performance Analytics',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          _buildPerformanceCards(),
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
            'Department Overview',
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
            crossAxisCount: 3,
            childAspectRatio: 1.0,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            children: [
              _buildStatCard('Total Today', totalToday.toString(),
                  Icons.description, Colors.blue),
              _buildStatCard('Pending', pendingAssignment.toString(),
                  Icons.pending_actions, Colors.orange),
              _buildStatCard('In Progress', inProgress.toString(),
                  Icons.trending_up, Colors.purple),
              _buildStatCard('Completed', completed.toString(),
                  Icons.check_circle, Colors.green),
              _buildStatCard(
                  'Avg Time', '${avgResponseTime}m', Icons.timer, Colors.red),
              _buildStatCard('Drivers', activeDrivers.toString(),
                  Icons.local_shipping, Colors.teal),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDriverStatistics() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Driver Statistics',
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
                child: _buildStatCard(
                  'Available',
                  drivers
                      .where((d) => d['status'] == 'AVAILABLE')
                      .length
                      .toString(),
                  Icons.check_circle,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatCard(
                  'Busy',
                  drivers.where((d) => d['status'] == 'BUSY').length.toString(),
                  Icons.local_shipping,
                  Colors.orange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatCard(
                  'Offline',
                  drivers
                      .where((d) => d['status'] == 'OFFLINE')
                      .length
                      .toString(),
                  Icons.cancel,
                  Colors.red,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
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
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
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
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ).animate().fadeIn(delay: const Duration(milliseconds: 100));
  }

  Widget _buildActiveIncidentsList() {
    if (activeIncidents.isEmpty) {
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
              const Text(
                'No active incidents',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
              Text(
                'Department: $_actualDepartmentName',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: activeIncidents.length,
      itemBuilder: (context, index) {
        final incident = activeIncidents[index];
        return _buildIncidentCard(incident);
      },
    );
  }

  Widget _buildIncidentCard(Incident incident) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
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
          // Header with badges
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(incident.status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _getStatusColor(incident.status),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    incident.status.toUpperCase(),
                    style: TextStyle(
                      color: _getStatusColor(incident.status),
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getPriorityColor(incident.priority ?? 'Medium'),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    (incident.priority ?? 'MEDIUM').toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  incident.description ?? 'Incident ${incident.id}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 12),
                _buildInfoRow(
                  Icons.location_on,
                  (incident.location?.toString() ?? 'Unknown Location'),
                  Colors.red,
                ),
                const SizedBox(height: 8),
                _buildInfoRow(
                  Icons.access_time,
                  'Reported ${_formatDateTime(incident.createdAt ?? incident.createdAt)}',
                  Colors.blue,
                ),
                if (incident.assignedTo != null) ...[
                  const SizedBox(height: 8),
                  _buildInfoRow(
                    Icons.person,
                    'Assigned to: ${incident.assignedTo}',
                    Colors.green,
                  ),
                ],
              ],
            ),
          ),

          // Actions
          Padding(
            padding: const EdgeInsets.all(16),
            child: incident.status == 'pending'
                ? SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.check_circle, size: 20),
                      label: const Text(
                        'ACCEPT INCIDENT',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      onPressed: () => _acceptIncident(incident),
                    ),
                  )
                : Row(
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
                          onPressed: () => _viewIncidentDetails(incident),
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
                          icon: const Icon(Icons.assignment_ind, size: 18),
                          label: const Text(
                            'Assign',
                            style: TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          onPressed: () =>
                              _showDriverAssignmentDialog(incident),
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
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDriverManagementList() {
  if (drivers.isEmpty) {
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
            const Text(
              'No drivers available',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
            Text(
              'Department: $_actualDepartmentName',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadDashboardData,
              child: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }

  return ListView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    itemCount: drivers.length,
    itemBuilder: (context, index) {
      final driver = drivers[index];
      
      // Ensure all fields are properly extracted as strings
      final driverName = driver['name']?.toString() ?? 'Unknown Driver';
      final driverStatus = driver['status']?.toString()?.toUpperCase() ?? 'UNKNOWN';
      final driverLocation = driver['location']?.toString() ?? 'Unknown Location';
      final completedToday = (driver['completedToday'] ?? 0).toString();
      final phone = driver['phone']?.toString() ?? 'No phone';
      final ambulanceService = driver['ambulanceService']?.toString() ?? '';

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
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
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: _getDriverStatusColor(driverStatus).withOpacity(0.2),
              child: Text(
                _getDriverInitials(driverName),
                style: TextStyle(
                  color: _getDriverStatusColor(driverStatus),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    driverName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    phone,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                  if (ambulanceService.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      ambulanceService,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getDriverStatusColor(driverStatus).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _getDriverStatusColor(driverStatus),
                    ),
                  ),
                  child: Text(
                    driverStatus,
                    style: TextStyle(
                      color: _getDriverStatusColor(driverStatus),
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$completedToday completed',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

  Widget _buildPerformanceCards() {
    return Column(
      children: [
        _buildPerformanceCard(
          'Response Time',
          '${avgResponseTime} minutes',
          Icons.timer,
          Colors.blue,
          'Average time to respond',
        ),
        const SizedBox(height: 12),
        _buildPerformanceCard(
          'Completion Rate',
          '94%',
          Icons.check_circle,
          Colors.green,
          'Successfully resolved incidents',
        ),
        const SizedBox(height: 12),
        _buildPerformanceCard(
          'Total Incidents',
          totalToday.toString(),
          Icons.description,
          Colors.purple,
          'Handled today',
        ),
      ],
    );
  }

  Widget _buildPerformanceCard(
    String title,
    String value,
    IconData icon,
    Color color,
    String subtitle,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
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
    onPressed: _refreshData,
    backgroundColor: Colors.red[600],
    elevation: 2,
    icon: RotationTransition(
      turns: _refreshController,
      child: const Icon(Icons.refresh, color: Colors.white, size: 18),
    ),
    label: const Text(
      '',
      style: TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
        fontSize: 11, // reduced size
      ),
    ),
    extendedPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
  );
}

  void _refreshData() {
    setState(() => _isLoading = true);
    _refreshController.repeat();

    _loadDashboardData().then((_) {
      _refreshController.stop();
      _refreshController.reset();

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
    });
  }

 void _acceptIncident(Incident incident) async {
  try {
    final result = await IncidentService.updateDriverStatus(incident.id, 'assigned');

    if (result['success']) {
      setState(() {
        final index = activeIncidents.indexWhere((i) => i.id == incident.id);
        if (index != -1) {
          // Use the static copyWith method from IncidentService
          activeIncidents[index] = IncidentService.copyWith(
            incident,
            driverStatus: 'assigned',
          );
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Incident ${incident.id} accepted successfully',
                  style: const TextStyle(fontSize: 14),
                ),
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
        content: Text('Error accepting incident: $e'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

  void _viewIncidentDetails(Incident incident) {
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
              child: Icon(Icons.info, color: Colors.blue[600], size: 20),
            ),
            const SizedBox(width: 12),
            const Text(
              'Incident Details',
              style: TextStyle(fontSize: 18),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('ID', incident.id),
              _buildDetailRow(
                  'Location', incident.location?.toString() ?? 'Unknown Location'),
              if (incident.location?.coordinates != null &&
                  incident.location!.coordinates.length >= 2)
                _buildDetailRow('Coordinates',
                    '${incident.location!.coordinates[1].toStringAsFixed(6)}, ${incident.location!.coordinates[0].toStringAsFixed(6)}'),
              _buildDetailRow('Time', _formatDateTime(incident.createdAt ?? incident.updatedAt)),
              _buildDetailRow('Status', incident.status),
              _buildDetailRow('Priority', incident.priority ?? 'Medium'),
              if (incident.description != null &&
                  incident.description!.isNotEmpty)
                _buildDetailRow('Description', incident.description!),
              if (incident.category != null)
                _buildDetailRow('Category', incident.category!),
              if (incident.reportedBy != null)
                _buildDetailRow('Reported By', incident.reportedBy as String),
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
          if (incident.location?.coordinates != null && incident.location!.coordinates.length >= 2)
            TextButton(
              onPressed: () => _openInMaps(
                  incident.location!.coordinates[1], incident.location!.coordinates[0]),
              child: Text(
                'Open in Maps',
                style: TextStyle(
                  color: Colors.blue[600],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _openInMaps(double latitude, double longitude) async {
    final url =
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
    // You'll need to add the url_launcher package for this
    // await launchUrl(Uri.parse(url));
    print('Maps URL: $url');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Opening maps: $latitude, $longitude')),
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

  void _showDriverAssignmentDialog(Incident incident) {
    // Get ALL active drivers for this department
    final availableDrivers = drivers.where((driver) {
      final driverStatus = driver['status']?.toString();
      final isActive = driverStatus == 'active';

      if (isActive) {
        print('✅ Available driver: ${driver['name']} (${driver['_id']})');
      }

      return isActive;
    }).toList();

    print(
        '🚗 Available drivers for $_actualDepartmentName: ${availableDrivers.length}');

    if (availableDrivers.isEmpty) {
      print('❌ No active drivers found in department $_actualDepartmentName');
      print('📊 Current drivers list: ${drivers.length} total');
      drivers.forEach((driver) {
        print(
            '   - ${driver['name']}: ${driver['status']} (${driver['department']})');
      });
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange[100],
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.assignment_ind,
                  color: Colors.orange[600], size: 20),
            ),
            const SizedBox(width: 12),
            const Text(
              'Assign Driver',
              style: TextStyle(fontSize: 18),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Select a driver for incident ${incident.id.substring(0, 8)}...',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              if (availableDrivers.isEmpty) _buildNoDriversAvailable(),
              if (availableDrivers.isNotEmpty)
                ...availableDrivers
                    .map((driver) => _buildDriverListItem(driver, incident)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: Colors.grey[600],
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoDriversAvailable() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 12),
          const Text(
            'No drivers available',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'No active drivers found in $_actualDepartmentName department',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            'Total drivers in system: ${drivers.length}',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[500],
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadDashboardData,
            child: const Text('Refresh Drivers'),
          ),
          TextButton(
            onPressed: () {
              // Show debug info
              print('=== DRIVERS DEBUG INFO ===');
              print('Department: $_actualDepartmentName');
              print('Total drivers: ${drivers.length}');
              drivers.forEach((driver) {
                print(
                    'Driver: ${driver['name']} - Status: ${driver['status']} - Dept: ${driver['department']}');
              });
              print('========================');
            },
            child: const Text('Debug Info'),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverListItem(Map<String, dynamic> driver, Incident incident) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green[100],
          child: Text(
            _getDriverInitials(driver['name'] ?? 'Driver'),
            style: TextStyle(
              color: Colors.green[700],
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        title: Text(
          driver['name'] ?? 'Unknown Driver',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              driver['phone'] ?? 'No phone',
              style: const TextStyle(fontSize: 12),
            ),
            if (driver['ambulanceService'] != null)
              Text(
                driver['ambulanceService']!,
                style: const TextStyle(fontSize: 11, color: Colors.blue),
              ),
          ],
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
        onTap: () {
          Navigator.pop(context);
          _assignDriver(incident, driver['_id'] ?? driver['id']);
        },
      ),
    );
  }

  void _assignDriver(Incident incident, String driverId) async {
    try {
      print('🚗 Assigning driver $driverId to incident ${incident.id}');

      // First assign the driver using the correct endpoint
      await IncidentService.assignDriver(incident, driverId, _actualDepartmentName);

      print('✅ Driver assigned successfully');

      // Remove from active incidents immediately
      setState(() {
        activeIncidents.removeWhere((i) => i.id == incident.id);
      });

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Driver assigned successfully! Incident is now visible to driver.',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }

      print('✅ Driver assigned to incident ${incident.id} successfully');

      // Refresh data to get updated state from server
      await _loadDashboardData();
    } catch (e) {
      print('💥 Error assigning driver: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error assigning driver: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
                'New Incident Assigned',
                'INC001 requires immediate attention',
                Icons.warning,
                Colors.orange,
                '5 min ago',
              ),
              _buildNotificationItem(
                'Driver Available',
                'A driver is now available for assignment',
                Icons.check_circle,
                Colors.green,
                '15 min ago',
              ),
              _buildNotificationItem(
                'Incident Completed',
                'An incident has been successfully resolved',
                Icons.done_all,
                Colors.blue,
                '1 hour ago',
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

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'assigned':
        return Colors.blue;
      case 'in_progress':
        return Colors.purple;
      case 'completed':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'critical':
      case 'urgent':
        return Colors.red[700]!;
      case 'high':
        return Colors.orange[700]!;
      case 'medium':
        return Colors.yellow[700]!;
      case 'low':
        return Colors.green[600]!;
      default:
        return Colors.blue[600]!;
    }
  }

  Color _getDriverStatusColor(String status) {
  final statusStr = status.toString().toUpperCase();
  switch (statusStr) {
    case 'AVAILABLE':
    case 'ACTIVE':
      return Colors.green;
    case 'BUSY':
    case 'ASSIGNED':
      return Colors.orange;
    case 'OFFLINE':
    case 'INACTIVE':
      return Colors.red;
    default:
      return Colors.grey;
  }
}

  String _getDriverInitials(String name) {
    if (name == null || name.isEmpty) return '??';
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.length >= 2
        ? name.substring(0, 2).toUpperCase()
        : name.toUpperCase();
  }

  String _formatDateTime(dynamic dateTime) {
  try {
    DateTime actualDateTime;
    
    if (dateTime is String) {
      actualDateTime = DateTime.parse(dateTime);
    } else if (dateTime is DateTime) {
      actualDateTime = dateTime;
    } else {
      return 'Unknown time';
    }
    
    final now = DateTime.now();
    final difference = now.difference(actualDateTime);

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
    print('❌ Error formatting date: $e');
    return 'Unknown time';
  }
}
}

extension on Object {
  void operator [](String other) {}
}

extension on bool {
  operator [](String other) {}
}
