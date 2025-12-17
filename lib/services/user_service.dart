import 'package:incident_reporting_app/services/api_service.dart';
import 'package:incident_reporting_app/services/auth_service.dart'; // Add this import

class UserService {
  // =======================
  // 🔹 Fetch Users
  // =======================
  static Future<Map<String, dynamic>> getUsers() async {
    return await ApiService.get('/users');
  }

  static Future<Map<String, dynamic>> getUser(String userId) async {
    return await ApiService.get('/users/$userId');
  }

  static Future<Map<String, dynamic>> getDrivers() async {
    return await ApiService.get('/users?role=driver');
  }

  static Future<Map<String, dynamic>> getDriversByDepartment(String department) async {
    return await ApiService.get('/users?role=driver&department=$department');
  }

  // =======================
  // 🔹 Create / Update / Delete
  // =======================
  static Future<Map<String, dynamic>> createUser(Map<String, dynamic> userData) async {
    return await ApiService.post('/users', userData);
  }

  static Future<Map<String, dynamic>> updateUser(String userId, Map<String, dynamic> data) async {
    return await ApiService.put('/users/$userId', data);
  }

  static Future<Map<String, dynamic>> deleteUser(String userId) async {
    return await ApiService.delete('/users/$userId');
  }

  // =======================
  // 🔹 User Management (Admin Functions)
  // =======================
  static Future<Map<String, dynamic>> updateUserStatus(String userId, String status) async {
    return await ApiService.put('/users/$userId', {
      'status': status,
    });
  }

  static Future<Map<String, dynamic>> restrictUser(String userId, int days, String reason) async {
    return await ApiService.put('/users/$userId/restrict', {
      'restrictionDays': days,
      'reason': reason,
    });
  }

  // =======================
  // 🔹 Stats
  // =======================
  static Future<Map<String, dynamic>> getUserStats() async {
    return await ApiService.get('/users/stats');
  }

  // =======================
  // 🔹 Department Drivers
  // =======================
  static Future<Map<String, dynamic>> getDepartmentDrivers() async {
    try {
      // Try the new endpoint first
      var response = await ApiService.get('/users/department/drivers');
      
      // If the new endpoint doesn't exist, fall back to filtering all users
      if (!response['success'] && response['statusCode'] == 404) {
        print('⚠️ Department drivers endpoint not found, falling back to all users');
        response = await ApiService.get('/users');
        
        if (response['success']) {
          // Filter drivers on the client side
          List<dynamic> allUsers = [];
          
          if (response['data'] is List) {
            allUsers = response['data'];
          } else if (response['data'] is Map && response['data']['data'] is List) {
            allUsers = response['data']['data'];
          }
          
          // Get current user's department
          final currentUser = await AuthService.getStoredUser();
          final userDept = currentUser['success'] ? currentUser['data']['department'] : null;
          
          if (userDept != null) {
            final departmentDrivers = allUsers.where((user) {
              final userMap = user as Map<String, dynamic>?;
              return userMap != null &&
                     userMap['role'] == 'driver' && 
                     userMap['department'] == userDept;
            }).toList();
            
            return {
              'success': true,
              'data': departmentDrivers,
            };
          }
        }
      }
      
      return response;
    } catch (e) {
      print('❌ Error getting department drivers: $e');
      return {
        'success': false,
        'error': 'Failed to load drivers: $e',
      };
    }
  }
}