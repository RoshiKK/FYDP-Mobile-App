import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/services/user_service.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:incident_reporting_app/services/dashboard_service.dart';

class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({super.key});

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen>
    with TickerProviderStateMixin {
  late AnimationController _refreshController;
  late AnimationController _pulseController;

  int _currentIndex = 0;
  bool _isLoading = false;
  String _selectedTimeFrame = 'Today';
  String _searchQuery = '';

  // Real data from backend
  Map<String, dynamic> systemStats = {};
  List<dynamic> users = [];
  List<dynamic> drivers = [];
  List<dynamic> departments = [];
  List<dynamic> hospitals = [];
  List<dynamic> admins = [];
  List<dynamic> recentActivities = [];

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
    
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    
    try {
      await Future.wait([
        _loadSystemStats(),
        _loadUsers(),
        _loadDrivers(),
        _loadDepartments(),
        _loadHospitals(),
        _loadAdmins(),
        _loadRecentActivities(),
      ]);
    } catch (e) {
      print('Error loading super admin data: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading data: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadSystemStats() async {
  final response = await DashboardService.getDashboardStats();
  if (response['success']) {
    setState(() {
      systemStats = response['data'] is Map ? response['data'] : {};
    });
  }
}

  void _debugUserData() {
  print('=== DEBUG USER DATA ===');
  print('Total users: ${users.length}');
  for (int i = 0; i < users.length; i++) {
    final user = users[i];
    print('User $i: ${user['name']} - ${user['email']} - ${user['role']}');
  }
  print('======================');
}

// Call this after loading users
Future<void> _loadUsers() async {
  final response = await UserService.getUsers();
  print('📊 Users API Response: ${response['success']}');
  
  if (response['success']) {
    setState(() {
      // Handle different response formats
      if (response['data'] is List) {
        users = response['data'];
        print('✅ Users loaded as List: ${users.length}');
      } else if (response['data'] is Map) {
        final data = response['data'];
        if (data['data'] is List) {
          users = data['data'];
          print('✅ Users loaded from data.data: ${users.length}');
        } else if (data['users'] is List) {
          users = data['users'];
          print('✅ Users loaded from data.users: ${users.length}');
        } else {
          users = [];
          print('❌ No user list found in response');
        }
      } else {
        users = [];
        print('❌ Unexpected response format');
      }
    });
    _debugUserData();
  } else {
    print('❌ Failed to load users: ${response['error']}');
  }
}

// Update the _loadDrivers method
Future<void> _loadDrivers() async {
  final response = await UserService.getUsers();
  if (response['success']) {
    setState(() {
      List<dynamic> allUsers = [];
      
      // Handle response format
      if (response['data'] is List) {
        allUsers = response['data'];
      } else if (response['data'] is Map && response['data']['data'] is List) {
        allUsers = response['data']['data'];
      }
      
      // Filter only drivers
      drivers = allUsers.where((user) => 
        user['role'] == 'driver').toList();
      
      print('🚗 Drivers filtered: ${drivers.length}');
    });
  }
}

  Future<void> _loadDepartments() async {
  setState(() {
    departments = users.where((user) => 
      user['role'] == 'department').toList();
    print('🏢 Departments filtered: ${departments.length}');
  });
}

  Future<void> _loadHospitals() async {
  setState(() {
    hospitals = users.where((user) => 
      user['role'] == 'hospital').toList();
    print('🏥 Hospitals filtered: ${hospitals.length}');
  });
}

  Future<void> _loadAdmins() async {
  setState(() {
    admins = users.where((user) => 
      user['role'] == 'admin' || user['role'] == 'superadmin').toList();
    print('👨‍💼 Admins filtered: ${admins.length}');
  });
}

  Future<void> _loadRecentActivities() async {
  final response = await IncidentService.getIncidents(limit: 10);
  if (response['success']) {
    // Handle both array and data.array formats
    dynamic incidentsData;
    if (response['data'] is List) {
      incidentsData = response['data'];
    } else if (response['data'] is Map && response['data']['data'] is List) {
      incidentsData = response['data']['data'];
    } else {
      incidentsData = [];
    }

    setState(() {
      recentActivities = (incidentsData as List).map((incident) {
        return {
          'type': 'incident_reported',
          'user': incident['reportedBy'] is Map 
              ? incident['reportedBy']['name'] ?? 'Unknown'
              : 'Unknown',
          'role': 'Citizen',
          'action': 'Reported incident',
          'details': '${incident['description'] ?? 'No description'}',
          'time': _formatTime(DateTime.parse(incident['createdAt'])),
          'icon': Icons.warning,
          'color': Colors.orange,
          'severity': 'Normal',
        };
      }).toList();
    });
  }
}

  @override
  void dispose() {
    _refreshController.dispose();
    _pulseController.dispose();
    super.dispose();
  }
  Widget _buildQuickStatsGrid() {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Stats',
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
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          children: [
            _buildMiniStatCard('Users', '${users.length}', Icons.people, Colors.blue),
            _buildMiniStatCard('Drivers', '${drivers.length}', Icons.local_shipping, Colors.green),
            _buildMiniStatCard('Departments', '${departments.length}', Icons.business, Colors.purple),
            _buildMiniStatCard('Hospitals', '${hospitals.length}', Icons.local_hospital, Colors.red),
            _buildMiniStatCard('Admins', '${admins.length}', Icons.admin_panel_settings, Colors.orange),
            _buildMiniStatCard('Pending', systemStats['pending']?.toString() ?? '0', Icons.pending, Colors.amber),
          ],
        ),
      ],
    ),
  );
}
Widget _buildDepartmentManagementDialog(Map<String, dynamic> dept) {
  final TextEditingController nameController = TextEditingController(text: dept['name'] ?? '');
  final TextEditingController emailController = TextEditingController(text: dept['email'] ?? '');
  final TextEditingController phoneController = TextEditingController(text: dept['phone'] ?? '');
  final TextEditingController departmentController = TextEditingController(text: dept['department'] ?? '');
  String? selectedStatus = dept['status'] ?? 'active';

  return StatefulBuilder(
    builder: (context, setState) {
      return AlertDialog(
        title: Text('Manage Department: ${dept['department']}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Manager Name'),
              ),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
              ),
              TextField(
                controller: departmentController,
                decoration: const InputDecoration(labelText: 'Department Name'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedStatus,
                items: ['active', 'inactive', 'suspended']
                    .map((status) => DropdownMenuItem(
                          value: status,
                          child: Text(status.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedStatus = value),
                decoration: const InputDecoration(labelText: 'Status'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final updatedData = {
                'name': nameController.text,
                'email': emailController.text,
                'phone': phoneController.text,
                'department': departmentController.text,
                'status': selectedStatus,
              };

              final result = await UserService.updateUser(dept['_id'] ?? dept['id'], updatedData);
              
              if (result['success']) {
                Navigator.pop(context);
                _loadAllData();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Department ${dept['department']} updated successfully')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: ${result['error']}')),
                );
              }
            },
            child: const Text('Save Changes'),
          ),
        ],
      );
    },
  );
}

Widget _buildHospitalManagementDialog(Map<String, dynamic> hospital) {
  final TextEditingController nameController = TextEditingController(text: hospital['name'] ?? '');
  final TextEditingController emailController = TextEditingController(text: hospital['email'] ?? '');
  final TextEditingController phoneController = TextEditingController(text: hospital['phone'] ?? '');
  final TextEditingController hospitalController = TextEditingController(text: hospital['hospital'] ?? '');
  String? selectedStatus = hospital['status'] ?? 'active';

  return StatefulBuilder(
    builder: (context, setState) {
      return AlertDialog(
        title: Text('Manage Hospital: ${hospital['hospital']}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Contact Name'),
              ),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
              ),
              TextField(
                controller: hospitalController,
                decoration: const InputDecoration(labelText: 'Hospital Name'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedStatus,
                items: ['active', 'inactive', 'suspended']
                    .map((status) => DropdownMenuItem(
                          value: status,
                          child: Text(status.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedStatus = value),
                decoration: const InputDecoration(labelText: 'Status'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final updatedData = {
                'name': nameController.text,
                'email': emailController.text,
                'phone': phoneController.text,
                'hospital': hospitalController.text,
                'status': selectedStatus,
              };

              final result = await UserService.updateUser(hospital['_id'] ?? hospital['id'], updatedData);
              
              if (result['success']) {
                Navigator.pop(context);
                _loadAllData();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Hospital ${hospital['hospital']} updated successfully')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: ${result['error']}')),
                );
              }
            },
            child: const Text('Save Changes'),
          ),
        ],
      );
    },
  );
}

Widget _buildAdminManagementDialog(Map<String, dynamic> admin) {
  final TextEditingController nameController = TextEditingController(text: admin['name'] ?? '');
  final TextEditingController emailController = TextEditingController(text: admin['email'] ?? '');
  final TextEditingController phoneController = TextEditingController(text: admin['phone'] ?? '');
  String? selectedStatus = admin['status'] ?? 'active';
  String? selectedRole = admin['role'] ?? 'admin';

  return StatefulBuilder(
    builder: (context, setState) {
      return AlertDialog(
        title: Text('Manage Admin: ${admin['name']}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedStatus,
                items: ['active', 'inactive', 'suspended']
                    .map((status) => DropdownMenuItem(
                          value: status,
                          child: Text(status.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedStatus = value),
                decoration: const InputDecoration(labelText: 'Status'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedRole,
                items: ['admin', 'superadmin']
                    .map((role) => DropdownMenuItem(
                          value: role,
                          child: Text(role.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedRole = value),
                decoration: const InputDecoration(labelText: 'Role'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final updatedData = {
                'name': nameController.text,
                'email': emailController.text,
                'phone': phoneController.text,
                'status': selectedStatus,
                'role': selectedRole,
              };

              final result = await UserService.updateUser(admin['_id'] ?? admin['id'], updatedData);
              
              if (result['success']) {
                Navigator.pop(context);
                _loadAllData();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Admin ${admin['name']} updated successfully')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: ${result['error']}')),
                );
              }
            },
            child: const Text('Save Changes'),
          ),
        ],
      );
    },
  );
}
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(),
      body: _isLoading ? _buildShimmerLoading() : _buildCurrentTab(),
      bottomNavigationBar: _buildBottomNavigationBar(),
      floatingActionButton: _buildFloatingActionButton(),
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
            'Super Admin Control',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'Complete System Management',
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
              onPressed: () => _showNotifications(),
            ),
            if (systemStats['pending'] != null && systemStats['pending'] > 0)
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
                    '${systemStats['pending']}',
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
          onPressed: () => _showSystemSettings(),
        ),
      ],
    );
  }

  Widget _buildBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.red[600],
        unselectedItemColor: Colors.grey[600],
        selectedFontSize: 12,
        unselectedFontSize: 11,
        elevation: 0,
        backgroundColor: Colors.white,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: 'Overview',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people),
            label: 'Users',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.local_shipping),
            label: 'Drivers',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.business),
            label: 'Entities',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.analytics),
            label: 'Analytics',
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTab() {
    switch (_currentIndex) {
      case 0:
        return _buildDashboard();
      case 1:
        return _buildUsersTab();
      case 2:
        return _buildDriversTab();
      case 3:
        return _buildEntitiesTab();
      case 4:
        return _buildAnalyticsTab();
      default:
        return Container();
    }
  }

  Widget _buildFloatingActionButton() {
    if (_currentIndex == 0) {
      return FloatingActionButton.extended(
        onPressed: _refreshData,
        backgroundColor: Colors.red[600],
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
    return const SizedBox.shrink();
  }

  // DASHBOARD TAB
  Widget _buildDashboard() {
    return RefreshIndicator(
      onRefresh: _loadAllData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            if (systemStats['activeIncidents'] != null && systemStats['activeIncidents'] > 5)
              _buildAlertBanner(),
            _buildSystemOverview(),
            const SizedBox(height: 16),
            _buildQuickStatsGrid(),
            const SizedBox(height: 16),
            _buildRolesOverview(),
            const SizedBox(height: 16),
            _buildRecentActivity(),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertBanner() {
    return Container(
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
                  Icons.warning_amber,
                  color: Colors.red[700],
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
                  'High System Activity',
                  style: TextStyle(
                    color: Colors.red[800],
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${systemStats['activeIncidents']} active incidents requiring attention',
                  style: TextStyle(
                    color: Colors.red[700],
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_forward, color: Colors.red[700], size: 20),
        ],
      ),
    ).animate().fadeIn().slide();
  }

  Widget _buildSystemOverview() {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'System Overview',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            _buildTimeFrameSelector(),
          ],
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          childAspectRatio: 1.3,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          children: [
            _buildStatCard(
              'Total Incidents',
              systemStats['totalIncidents']?.toString() ?? '0',
              Icons.warning,
              Colors.purple,
            ),
            _buildStatCard(
              'Active Now',
              systemStats['activeIncidents']?.toString() ?? '0',
              Icons.circle,
              Colors.orange,
            ),
            _buildStatCard(
              'Pending',
              systemStats['pending']?.toString() ?? '0',
              Icons.pending_actions,
              Colors.amber,
            ),
            _buildStatCard(
              'Completed',
              systemStats['completed']?.toString() ?? '0',
              Icons.check_circle,
              Colors.green,
            ),
          ],
        ),

// In _buildQuickStatsGrid method, update the GridView
GridView.count(
  shrinkWrap: true,
  physics: const NeverScrollableScrollPhysics(),
  crossAxisCount: 3,
  childAspectRatio: 1.0, // Adjusted aspect ratio
  crossAxisSpacing: 8, // Reduced spacing
  mainAxisSpacing: 8, // Reduced spacing
  children: [
    _buildMiniStatCard('Users', '${users.length}', Icons.people, Colors.blue),
    _buildMiniStatCard('Drivers', '${drivers.length}', Icons.local_shipping, Colors.green),
    _buildMiniStatCard('Departments', '${departments.length}', Icons.business, Colors.purple),
    _buildMiniStatCard('Hospitals', '${hospitals.length}', Icons.local_hospital, Colors.red),
    _buildMiniStatCard('Admins', '${admins.length}', Icons.admin_panel_settings, Colors.orange),
    _buildMiniStatCard('Pending', systemStats['pending']?.toString() ?? '0', Icons.pending, Colors.amber),
  ],
),
        ],
      ),
    );
  }

  Widget _buildRolesOverview() {
    final activeUsers = users.where((u) => u['status'] == 'active').length;
    final activeDrivers = drivers.where((d) => d['status'] == 'active').length;
    final activeDepartments = departments.where((d) => d['status'] == 'active').length;
    final activeHospitals = hospitals.where((h) => h['status'] == 'active').length;
    final activeAdmins = admins.where((a) => a['status'] == 'active').length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'All Roles Overview',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          _buildRoleCard(
            'Citizens/Reporters',
            users.length,
            activeUsers,
            Colors.blue,
            Icons.person,
            'Total users: ${users.length}',
          ),
          const SizedBox(height: 8),
          _buildRoleCard(
            'Drivers',
            drivers.length,
            activeDrivers,
            Colors.green,
            Icons.local_shipping,
            'Active drivers: $activeDrivers',
          ),
          const SizedBox(height: 8),
          _buildRoleCard(
            'Departments',
            departments.length,
            activeDepartments,
            Colors.purple,
            Icons.business,
            'Total departments: ${departments.length}',
          ),
          const SizedBox(height: 8),
          _buildRoleCard(
            'Hospitals',
            hospitals.length,
            activeHospitals,
            Colors.red,
            Icons.local_hospital,
            'Total hospitals: ${hospitals.length}',
          ),
          const SizedBox(height: 8),
          _buildRoleCard(
            'Admins',
            admins.length,
            activeAdmins,
            Colors.orange,
            Icons.admin_panel_settings,
            'Total admins: ${admins.length}',
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard(String title, int total, int active, Color color,
      IconData icon, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(16),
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
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$active/$total',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              Text(
                'Active',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: const Duration(milliseconds: 100));
  }

  Widget _buildRecentActivity() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent System Activity',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              TextButton(
                onPressed: _loadRecentActivities,
                child: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (recentActivities.isEmpty)
            _buildEmptyState('No recent activity', Icons.history),
          if (recentActivities.isNotEmpty)
            ...recentActivities.map((activity) => _buildActivityCard(activity)),
        ],
      ),
    );
  }

  // USERS TAB
  Widget _buildUsersTab() {
    final filteredUsers = _searchQuery.isEmpty
        ? users
        : users.where((user) =>
            user['name']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
            user['email']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true).toList();

    return Column(
      children: [
        _buildSearchBar(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filteredUsers.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'All Users',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${filteredUsers.length} total users',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.filter_list),
                          ),
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.sort),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }
              final user = filteredUsers[index - 1];
              return _buildUserCard(user);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
      child: TextField(
        decoration: InputDecoration(
          hintText: 'Search users...',
          border: InputBorder.none,
          icon: Icon(Icons.search, color: Colors.grey[400]),
        ),
        onChanged: (value) => setState(() => _searchQuery = value),
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
  final userName = user['name'] ?? 'Unknown User';
  final userEmail = user['email'] ?? 'No email';
  final userRole = user['role'] ?? 'Unknown';
  final userStatus = user['status'] ?? 'unknown';
  final userPhone = user['phone'] ?? 'Not provided';
  final userCnic = user['cnic'] ?? 'Not provided';
  final lastLogin = user['lastLogin'] != null 
      ? _formatTime(DateTime.parse(user['lastLogin']))
      : 'Never';

  return Container(
    margin: const EdgeInsets.only(bottom: 12),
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
    child: ExpansionTile(
      leading: CircleAvatar(
        radius: 28,
        backgroundColor:
            userStatus == 'active' ? Colors.green[100] : Colors.grey[300],
        child: Icon(
          Icons.person,
          color: userStatus == 'active'
              ? Colors.green[700]
              : Colors.grey[700],
          size: 28,
        ),
      ),
      title: Text(
        userName,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Text(
            userEmail,
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          const SizedBox(height: 2),
          Text(
            'Role: $userRole • Last: $lastLogin',
            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
          ),
        ],
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: userStatus == 'active'
              ? Colors.green[100]
              : Colors.grey[200],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: userStatus == 'active' ? Colors.green : Colors.grey,
          ),
        ),
        child: Text(
          userStatus,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: userStatus == 'active'
                ? Colors.green[700]
                : Colors.grey[700],
          ),
        ),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _buildDetailRow('Phone', userPhone),
              _buildDetailRow('CNIC', userCnic),
              _buildDetailRow('Role', userRole),
              _buildDetailRow('Status', userStatus),
              _buildDetailRow('Last Login', lastLogin),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _viewUserDetails(user),
                      icon: const Icon(Icons.visibility, size: 18),
                      label: const Text('View Details'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _manageUser(user),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Manage'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red[600],
                        side: BorderSide(color: Colors.red[600]!),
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
  );
}

  // DRIVERS TAB
  Widget _buildDriversTab() {
    final filteredDrivers = _searchQuery.isEmpty
        ? drivers
        : drivers.where((driver) =>
            driver['name']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true ||
            driver['email']?.toLowerCase().contains(_searchQuery.toLowerCase()) == true).toList();

    return Column(
      children: [
        _buildSearchBar(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filteredDrivers.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'All Drivers',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${filteredDrivers.where((d) => d['status'] == 'active').length} active drivers',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.filter_list),
                          ),
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.sort),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }
              final driver = filteredDrivers[index - 1];
              return _buildDriverCard(driver);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDriverCard(Map<String, dynamic> driver) {
    Color statusColor = driver['status'] == 'active' ? Colors.green : Colors.grey;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: ExpansionTile(
        leading: CircleAvatar(
          radius: 28,
          backgroundColor: statusColor.withOpacity(0.2),
          child: Icon(
            Icons.local_shipping,
            color: statusColor,
            size: 28,
          ),
        ),
        title: Text(
          driver['name'] ?? 'Unknown Driver',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              '${driver['department'] ?? 'No department'} • ${driver['ambulanceService'] ?? 'No service'}',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 2),
            Text(
              'License: ${driver['drivingLicense'] ?? 'Not provided'}',
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: statusColor),
          ),
          child: Text(
            driver['status'] ?? 'unknown',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: statusColor,
            ),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow('Email', driver['email'] ?? 'No email'),
                _buildDetailRow('Phone', driver['phone'] ?? 'Not provided'),
                _buildDetailRow('Department', driver['department'] ?? 'Not assigned'),
                _buildDetailRow('Ambulance Service', driver['ambulanceService'] ?? 'Not provided'),
                _buildDetailRow('Driving License', driver['drivingLicense'] ?? 'Not provided'),
                _buildDetailRow('Status', driver['status'] ?? 'unknown'),
                _buildDetailRow('Joined', _formatDate(driver['createdAt'])),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _viewDriverDetails(driver),
                        icon: const Icon(Icons.visibility, size: 18),
                        label: const Text('View Details'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _manageDriver(driver),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Manage'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red[600],
                          side: BorderSide(color: Colors.red[600]!),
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
    );
  }

  // ENTITIES TAB
  Widget _buildEntitiesTab() {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: TabBar(
              labelColor: Colors.red[600],
              unselectedLabelColor: Colors.grey[600],
              indicatorColor: Colors.red[600],
              tabs: const [
                Tab(text: 'Departments'),
                Tab(text: 'Hospitals'),
                Tab(text: 'Admins'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildDepartmentsList(),
                _buildHospitalsList(),
                _buildAdminsList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDepartmentsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: departments.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'All Departments',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${departments.length} departments',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }
        final dept = departments[index - 1];
        return _buildDepartmentCard(dept);
      },
    );
  }

  Widget _buildDepartmentCard(Map<String, dynamic> dept) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: ExpansionTile(
        leading: CircleAvatar(
          radius: 28,
          backgroundColor: Colors.purple[100],
          child: Icon(
            Icons.business,
            color: Colors.purple[700],
            size: 28,
          ),
        ),
        title: Text(
          dept['department'] ?? 'Unknown Department',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              'Manager: ${dept['name'] ?? 'Not specified'}',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 2),
            Text(
              'Email: ${dept['email'] ?? 'Not provided'}',
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: dept['status'] == 'active' ? Colors.green[100] : Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: dept['status'] == 'active' ? Colors.green : Colors.grey,
            ),
          ),
          child: Text(
            dept['status'] ?? 'unknown',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: dept['status'] == 'active' ? Colors.green[700] : Colors.grey[700],
            ),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow('Name', dept['name'] ?? 'Not specified'),
                _buildDetailRow('Email', dept['email'] ?? 'Not provided'),
                _buildDetailRow('Phone', dept['phone'] ?? 'Not provided'),
                _buildDetailRow('Department', dept['department'] ?? 'Not specified'),
                _buildDetailRow('Status', dept['status'] ?? 'unknown'),
                _buildDetailRow('Joined', _formatDate(dept['createdAt'])),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _viewDeptDetails(dept),
                        icon: const Icon(Icons.visibility, size: 18),
                        label: const Text('View Details'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _manageDept(dept),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Manage'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red[600],
                          side: BorderSide(color: Colors.red[600]!),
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
    );
  }

  Widget _buildHospitalsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: hospitals.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'All Hospitals',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${hospitals.length} hospitals',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }
        final hospital = hospitals[index - 1];
        return _buildHospitalCard(hospital);
      },
    );
  }

  Widget _buildHospitalCard(Map<String, dynamic> hospital) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: ExpansionTile(
        leading: CircleAvatar(
          radius: 28,
          backgroundColor: Colors.red[100],
          child: Icon(
            Icons.local_hospital,
            color: Colors.red[700],
            size: 28,
          ),
        ),
        title: Text(
          hospital['hospital'] ?? 'Unknown Hospital',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              'Contact: ${hospital['name'] ?? 'Not specified'}',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 2),
            Text(
              'Email: ${hospital['email'] ?? 'Not provided'}',
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: hospital['status'] == 'active' ? Colors.green[100] : Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hospital['status'] == 'active' ? Colors.green : Colors.grey,
            ),
          ),
          child: Text(
            hospital['status'] ?? 'unknown',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: hospital['status'] == 'active' ? Colors.green[700] : Colors.grey[700],
            ),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow('Name', hospital['name'] ?? 'Not specified'),
                _buildDetailRow('Email', hospital['email'] ?? 'Not provided'),
                _buildDetailRow('Phone', hospital['phone'] ?? 'Not provided'),
                _buildDetailRow('Hospital', hospital['hospital'] ?? 'Not specified'),
                _buildDetailRow('Status', hospital['status'] ?? 'unknown'),
                _buildDetailRow('Joined', _formatDate(hospital['createdAt'])),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _viewHospitalDetails(hospital),
                        icon: const Icon(Icons.visibility, size: 18),
                        label: const Text('View Details'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _manageHospital(hospital),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Manage'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red[600],
                          side: BorderSide(color: Colors.red[600]!),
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
    );
  }

  Widget _buildAdminsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: admins.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'All Admins',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${admins.where((a) => a['status'] == 'active').length}/${admins.length} admins active',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }
        final admin = admins[index - 1];
        return _buildAdminCard(admin);
      },
    );
  }

  Widget _buildAdminCard(Map<String, dynamic> admin) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: ExpansionTile(
        leading: CircleAvatar(
          radius: 28,
          backgroundColor: admin['status'] == 'active'
              ? Colors.orange[100]
              : Colors.grey[300],
          child: Icon(
            Icons.admin_panel_settings,
            color: admin['status'] == 'active'
                ? Colors.orange[700]
                : Colors.grey[700],
            size: 28,
          ),
        ),
        title: Text(
          admin['name'] ?? 'Unknown Admin',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              'Role: ${admin['role'] ?? 'Unknown'}',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 2),
            Text(
              'Email: ${admin['email'] ?? 'Not provided'}',
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: admin['status'] == 'active'
                ? Colors.green[100]
                : Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: admin['status'] == 'active' ? Colors.green : Colors.grey,
            ),
          ),
          child: Text(
            admin['status'] ?? 'unknown',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: admin['status'] == 'active'
                  ? Colors.green[700]
                  : Colors.grey[700],
            ),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow('Email', admin['email'] ?? 'Not provided'),
                _buildDetailRow('Role', admin['role'] ?? 'Unknown'),
                _buildDetailRow('Phone', admin['phone'] ?? 'Not provided'),
                _buildDetailRow('Status', admin['status'] ?? 'unknown'),
                _buildDetailRow('Joined', _formatDate(admin['createdAt'])),
                if (admin['lastLogin'] != null)
                  _buildDetailRow('Last Login', _formatTime(DateTime.parse(admin['lastLogin']))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _viewAdminDetails(admin),
                        icon: const Icon(Icons.visibility, size: 18),
                        label: const Text('View Details'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _manageAdmin(admin),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Manage'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red[600],
                          side: BorderSide(color: Colors.red[600]!),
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
    );
  }

  // ANALYTICS TAB
  Widget _buildAnalyticsTab() {
  return SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'System Analytics',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 16),
        
        // Performance Metrics
        Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.analytics, color: Colors.blue[600]),
                    const SizedBox(width: 8),
                    const Text(
                      'Performance Metrics',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildAnalyticsGrid([
                  {'label': 'Avg Response Time', 'value': systemStats['avgResponseTime']?.toString() ?? 'N/A', 'color': Colors.blue},
                  {'label': 'System Uptime', 'value': systemStats['systemUptime']?.toString() ?? 'N/A', 'color': Colors.green},
                  {'label': 'Resolution Rate', 'value': '${_calculateResolutionRate()}%', 'color': Colors.orange},
                  {'label': 'Active Incidents', 'value': systemStats['activeIncidents']?.toString() ?? '0', 'color': Colors.red},
                ]),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 16),
        
        // User Statistics
        Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.people, color: Colors.green[600]),
                    const SizedBox(width: 8),
                    const Text(
                      'User Statistics',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildAnalyticsGrid([
                  {'label': 'Total Users', 'value': users.length.toString(), 'color': Colors.green},
                  {'label': 'Active Users', 'value': users.where((u) => u['status'] == 'active').length.toString(), 'color': Colors.blue},
                  {'label': 'New Today', 'value': _calculateNewToday(users).toString(), 'color': Colors.orange},
                  {'label': 'Growth Rate', 'value': '${_calculateGrowthRate()}%', 'color': Colors.purple},
                ]),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 16),
        
        // Incident Statistics
        Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.warning, color: Colors.orange[600]),
                    const SizedBox(width: 8),
                    const Text(
                      'Incident Statistics',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildAnalyticsGrid([
                  {'label': 'Total Incidents', 'value': systemStats['totalIncidents']?.toString() ?? '0', 'color': Colors.orange},
                  {'label': 'Active', 'value': systemStats['activeIncidents']?.toString() ?? '0', 'color': Colors.red},
                  {'label': 'Resolved', 'value': systemStats['completed']?.toString() ?? '0', 'color': Colors.green},
                  {'label': 'Pending', 'value': systemStats['pending']?.toString() ?? '0', 'color': Colors.blue},
                ]),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 80),
      ],
    ),
  );
}

Widget _buildAnalyticsGrid(List<Map<String, dynamic>> metrics) {
  return GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      childAspectRatio: 1.5,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
    ),
    itemCount: metrics.length,
    itemBuilder: (context, index) {
      final metric = metrics[index];
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: metric['color'].withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: metric['color'].withOpacity(0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              metric['value'],
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: metric['color'],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              metric['label'],
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    },
  );
}

  // Helper Methods
  Widget _buildStatCard(
    String title, String value, IconData icon, Color color) {
  return Container(
    padding: const EdgeInsets.all(12), // Reduced padding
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
          padding: const EdgeInsets.all(6), // Reduced padding
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 18), // Smaller icon
        ),
        const SizedBox(height: 6), // Reduced spacing
        Text(
          title,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 10, // Smaller font
            fontWeight: FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16, // Smaller font
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  ).animate().fadeIn().scale();
}

// Replace the _buildMiniStatCard method with this fixed version
Widget _buildMiniStatCard(
    String title, String value, IconData icon, Color color) {
  return Container(
    padding: const EdgeInsets.all(8), // Reduced padding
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
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16), // Smaller icon
        const SizedBox(height: 4),
        Text(
          title,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 9, // Smaller font
            fontWeight: FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13, // Smaller font
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  ).animate().fadeIn().scale();
}

  Widget _buildMiniStatCards(
      String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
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
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 4),
          Flexible(
            child: Text(
              title,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ).animate().fadeIn().scale();
  }

  Widget _buildAnalyticsCard(
      String title, List<Map<String, String>> metrics, Color color) {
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.analytics, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 2.5,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: metrics.length,
            itemBuilder: (context, index) {
              final metric = metrics[index];
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      metric['value']!,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metric['label']!,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard(Map<String, dynamic> activity) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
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
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: activity['color'].withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              activity['icon'],
              color: activity['color'],
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity['action'],
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  activity['details'],
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: activity['color'].withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        activity['role'],
                        style: TextStyle(
                          color: activity['color'],
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${activity['user']} • ${activity['time']}',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(color: Colors.grey, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          Flexible(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeFrameSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(20),
      ),
      child: DropdownButton<String>(
        value: _selectedTimeFrame,
        underline: const SizedBox(),
        isDense: true,
        style: TextStyle(
          fontSize: 12,
          color: Colors.grey[800],
          fontWeight: FontWeight.w600,
        ),
        items: ['Today', 'Week', 'Month', 'Year']
            .map((e) => DropdownMenuItem(value: e, child: Text(e)))
            .toList(),
        onChanged: (value) => setState(() => _selectedTimeFrame = value!),
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          height: 100,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
        );
      },
    );
  }

  // Utility Methods
  String _formatTime(DateTime dateTime) {
    final difference = DateTime.now().difference(dateTime);
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Unknown';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'Invalid date';
    }
  }

  double _calculateResolutionRate() {
    final total = systemStats['totalIncidents'] ?? 0;
    final completed = systemStats['completed'] ?? 0;
    if (total == 0) return 0.0;
    return ((completed / total) * 100).roundToDouble();
  }

  int _calculateNewToday(List<dynamic> items) {
    final today = DateTime.now();
    return items.where((item) {
      if (item['createdAt'] == null) return false;
      final created = DateTime.parse(item['createdAt']);
      return created.year == today.year &&
          created.month == today.month &&
          created.day == today.day;
    }).length;
  }

  double _calculateGrowthRate() {
    // This would typically compare with previous period data
    // For now, returning a placeholder
    return 12.5;
  }

  void _refreshData() {
    setState(() => _isLoading = true);
    _refreshController.repeat();

    _loadAllData().then((_) {
      _refreshController.stop();
      _refreshController.reset();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Text(
                'Data refreshed successfully',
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

  // Action Methods (to be implemented)
  void _showNotifications() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('System Notifications'),
        content: const Text('No new notifications'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showSystemSettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('System Settings'),
        content: const Text('System settings would be configured here'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _viewUserDetails(Map<String, dynamic> user) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('User Details - ${user['name']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Name', user['name'] ?? 'Unknown'),
              _buildDetailRow('Email', user['email'] ?? 'Not provided'),
              _buildDetailRow('Phone', user['phone'] ?? 'Not provided'),
              _buildDetailRow('CNIC', user['cnic'] ?? 'Not provided'),
              _buildDetailRow('Role', user['role'] ?? 'Unknown'),
              _buildDetailRow('Status', user['status'] ?? 'unknown'),
              _buildDetailRow('Joined', _formatDate(user['createdAt'])),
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

  void _manageUser(Map<String, dynamic> user) {
  showDialog(
    context: context,
    builder: (context) => _buildUserManagementDialog(user),
  );
}

  void _viewDriverDetails(Map<String, dynamic> driver) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Driver Details - ${driver['name']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Name', driver['name'] ?? 'Unknown'),
              _buildDetailRow('Email', driver['email'] ?? 'Not provided'),
              _buildDetailRow('Phone', driver['phone'] ?? 'Not provided'),
              _buildDetailRow('Department', driver['department'] ?? 'Not assigned'),
              _buildDetailRow('Ambulance Service', driver['ambulanceService'] ?? 'Not provided'),
              _buildDetailRow('Driving License', driver['drivingLicense'] ?? 'Not provided'),
              _buildDetailRow('Status', driver['status'] ?? 'unknown'),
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

  void _manageDriver(Map<String, dynamic> driver) {
  showDialog(
    context: context,
    builder: (context) => _buildDriverManagementDialog(driver),
  );
}
Widget _buildUserManagementDialog(Map<String, dynamic> user) {
  final TextEditingController nameController = TextEditingController(text: user['name'] ?? '');
  final TextEditingController emailController = TextEditingController(text: user['email'] ?? '');
  final TextEditingController phoneController = TextEditingController(text: user['phone'] ?? '');
  String? selectedStatus = user['status'] ?? 'active';
  String? selectedRole = user['role'] ?? 'citizen';

  return StatefulBuilder(
    builder: (context, setState) {
      return AlertDialog(
        title: Text('Manage User: ${user['name']}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedStatus,
                items: ['active', 'inactive', 'suspended']
                    .map((status) => DropdownMenuItem(
                          value: status,
                          child: Text(status.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedStatus = value),
                decoration: const InputDecoration(labelText: 'Status'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedRole,
                items: ['citizen', 'driver', 'department', 'hospital', 'admin']
                    .map((role) => DropdownMenuItem(
                          value: role,
                          child: Text(role.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedRole = value),
                decoration: const InputDecoration(labelText: 'Role'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              // Update user data
              final updatedData = {
                'name': nameController.text,
                'email': emailController.text,
                'phone': phoneController.text,
                'status': selectedStatus,
                'role': selectedRole,
              };

              final result = await UserService.updateUser(user['_id'] ?? user['id'], updatedData);
              
              if (result['success']) {
                Navigator.pop(context);
                _loadAllData(); // Refresh data
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('User ${user['name']} updated successfully')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: ${result['error']}')),
                );
              }
            },
            child: const Text('Save Changes'),
          ),
        ],
      );
    },
  );
}

// Similar methods for driver, department, hospital, and admin management
Widget _buildDriverManagementDialog(Map<String, dynamic> driver) {
  final TextEditingController licenseController = TextEditingController(text: driver['drivingLicense'] ?? '');
  final TextEditingController serviceController = TextEditingController(text: driver['ambulanceService'] ?? '');
  String? selectedStatus = driver['status'] ?? 'active';
  String? selectedDepartment = driver['department'] ?? 'Rescue 1122';

  return StatefulBuilder(
    builder: (context, setState) {
      return AlertDialog(
        title: Text('Manage Driver: ${driver['name']}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: licenseController,
                decoration: const InputDecoration(labelText: 'Driving License'),
              ),
              TextField(
                controller: serviceController,
                decoration: const InputDecoration(labelText: 'Ambulance Service'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedStatus,
                items: ['active', 'inactive', 'suspended']
                    .map((status) => DropdownMenuItem(
                          value: status,
                          child: Text(status.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedStatus = value),
                decoration: const InputDecoration(labelText: 'Status'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedDepartment,
                items: ['Rescue 1122', 'Edhi Foundation', 'Chippa Ambulance', 'Traffic Police', 'Fire Brigade', 'Medical Emergency']
                    .map((dept) => DropdownMenuItem(
                          value: dept,
                          child: Text(dept),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => selectedDepartment = value),
                decoration: const InputDecoration(labelText: 'Department'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final updatedData = {
                'drivingLicense': licenseController.text,
                'ambulanceService': serviceController.text,
                'status': selectedStatus,
                'department': selectedDepartment,
              };

              final result = await UserService.updateUser(driver['_id'] ?? driver['id'], updatedData);
              
              if (result['success']) {
                Navigator.pop(context);
                _loadAllData();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Driver ${driver['name']} updated successfully')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: ${result['error']}')),
                );
              }
            },
            child: const Text('Save Changes'),
          ),
        ],
      );
    },
  );
}
  void _viewDeptDetails(Map<String, dynamic> dept) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Department Details - ${dept['department']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Name', dept['name'] ?? 'Unknown'),
              _buildDetailRow('Email', dept['email'] ?? 'Not provided'),
              _buildDetailRow('Phone', dept['phone'] ?? 'Not provided'),
              _buildDetailRow('Department', dept['department'] ?? 'Not specified'),
              _buildDetailRow('Status', dept['status'] ?? 'unknown'),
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

  void _manageDept(Map<String, dynamic> dept) {
  showDialog(
    context: context,
    builder: (context) => _buildDepartmentManagementDialog(dept),
  );
}

  void _viewHospitalDetails(Map<String, dynamic> hospital) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hospital Details - ${hospital['hospital']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Name', hospital['name'] ?? 'Unknown'),
              _buildDetailRow('Email', hospital['email'] ?? 'Not provided'),
              _buildDetailRow('Phone', hospital['phone'] ?? 'Not provided'),
              _buildDetailRow('Hospital', hospital['hospital'] ?? 'Not specified'),
              _buildDetailRow('Status', hospital['status'] ?? 'unknown'),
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

  void _manageHospital(Map<String, dynamic> hospital) {
  showDialog(
    context: context,
    builder: (context) => _buildHospitalManagementDialog(hospital),
  );
}

  void _viewAdminDetails(Map<String, dynamic> admin) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Admin Details - ${admin['name']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Name', admin['name'] ?? 'Unknown'),
              _buildDetailRow('Email', admin['email'] ?? 'Not provided'),
              _buildDetailRow('Phone', admin['phone'] ?? 'Not provided'),
              _buildDetailRow('Role', admin['role'] ?? 'Unknown'),
              _buildDetailRow('Status', admin['status'] ?? 'unknown'),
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

  void _manageAdmin(Map<String, dynamic> admin) {
  showDialog(
    context: context,
    builder: (context) => _buildAdminManagementDialog(admin),
  );
}
}