// screens/auth_wrapper.dart
import 'package:flutter/material.dart';
import 'package:incident_reporting_app/services/auth_service.dart';
import 'package:incident_reporting_app/screens/auth/login_screen.dart';
import 'package:incident_reporting_app/screens/admin_dashboard.dart';
import 'package:incident_reporting_app/screens/department_screen.dart';
import 'package:incident_reporting_app/screens/driver_screen.dart';
import 'package:incident_reporting_app/screens/hospital_screen.dart';
import 'package:incident_reporting_app/screens/super_admin_screen.dart';
import 'package:incident_reporting_app/screens/user_report_screen.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isLoading = true;
  bool _isLoggedIn = false;
  Map<String, dynamic>? _currentUser;

  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    try {
      final hasToken = await AuthService.hasToken();
      
      if (hasToken) {
        final userResult = await AuthService.getCurrentUser();
        if (userResult['success']) {
          setState(() {
            _isLoggedIn = true;
            _currentUser = userResult['data'];
            _isLoading = false;
          });
          return;
        }
      }
      
      setState(() {
        _isLoggedIn = false;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoggedIn = false;
        _isLoading = false;
      });
    }
  }

  Widget _getDashboardForRole() {
    final role = _currentUser?['role'] ?? 'citizen';
    
    switch (role) {
      case 'superadmin':
        return const SuperAdminScreen();
      case 'admin':
        return const AdminDashboard();
      case 'department':
        return const DepartmentDashboard();
      case 'driver':
        return const DriverScreen();
      case 'hospital':
        return const MainHospitalScreen();
      case 'citizen':
      default:
        return const EnhancedIncidentScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return _isLoggedIn ? _getDashboardForRole() : const LoginScreen();
  }
}