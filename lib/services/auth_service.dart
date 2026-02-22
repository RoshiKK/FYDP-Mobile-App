// services/auth_service.dart
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart'; // Add this import
import 'navigation_service.dart';
import 'package:incident_reporting_app/constants/route_names.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';

  // Initialize auth token from storage
  static Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    if (token != null) {
      ApiService.setAuthToken(token);
      print('🔑 Token initialized from storage: ${token.substring(0, 20)}...');
    } else {
      print('❌ No token found in storage');
    }
  }

  static Future<Map<String, dynamic>> login(String email, String password) async {
  try {
    print('🔐 Attempting login for: $email');
    
    final cleanedEmail = email.trim().toLowerCase();
    
    // Try mobile login endpoint first
    final response = await ApiService.post('/auth/mobile/login', {
      'email': cleanedEmail,
      'password': password,
    });

    print('📥 Login response: ${response['success']}');
    
    if (response['success']) {
      final token = response['data']['token'];
      final user = response['data']['user'];
      
      // DEBUG: Log department information
      print('=== LOGIN DEBUG INFO ===');
      print('👤 User email: ${user['email']}');
      print('🏢 User department: ${user['department']}');
      print('🎭 User role: ${user['role']}');
      print('📦 Full user data: $user');
      print('=======================');
      
      // Validate department data
      if (user['department'] == null) {
        print('⚠️ WARNING: Department is null for user!');
        print('📧 Email logged in: $cleanedEmail');
        
        // Try to identify user based on email
        if (cleanedEmail.contains('chippa')) {
          user['department'] = 'Chippa Ambulance';
          print('🔧 Auto-corrected department to: Chippa Ambulance');
        } else if (cleanedEmail.contains('edhi')) {
          user['department'] = 'Edhi Foundation';
          print('🔧 Auto-corrected department to: Edhi Foundation');
        }
      }
      
      // Save token and user data
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userKey, json.encode(user));
      
      // Set auth token for API calls
      ApiService.setAuthToken(token);
      
      print('✅ Login successful for: ${user['email']}');
      print('🏢 Department confirmed: ${user['department']}');
      print('🔑 Token saved: ${token.substring(0, 20)}...');
      
      return {
        'success': true,
        'user': user,
        'token': token,
      };
    } else {
      print('❌ Login failed: ${response['error']}');
      return {
        'success': false,
        'error': response['error'] ?? 'Login failed',
      };
    }
  } catch (e) {
    print('💥 Login exception: $e');
    return {
      'success': false,
      'error': 'Connection error: $e',
    };
  }
}

  static Future<Map<String, dynamic>> register(Map<String, dynamic> userData) async {
  try {
    print('📝 Attempting registration for: ${userData['email']}');
    print('📝 Full registration data: $userData');
    
    final response = await ApiService.post('/auth/register', userData);

    print('📥 Registration response: ${response['success']}');
    print('📥 Full response: $response');
    
    if (response['success']) {
      final token = response['data']['token'];
      final user = response['data']['user'];
      
      // Save token and user data
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userKey, json.encode(user));
      
      ApiService.setAuthToken(token);
      
      print('✅ Registration successful for: ${user['email']}');
      
      return {
        'success': true,
        'user': user,
        'token': token,
      };
    } else {
      print('❌ Registration failed: ${response['error']}');
      print('❌ Status code: ${response['statusCode']}');
      return {
        'success': false,
        'error': response['error'] ?? 'Registration failed',
      };
    }
  } catch (e) {
    print('💥 Registration exception: $e');
    return {
      'success': false,
      'error': 'Connection error: $e',
    };
  }
}

  static Future<Map<String, dynamic>> getCurrentUser() async {
    try {
      final response = await ApiService.get('/auth/me');
      
      if (response['success']) {
        final userData = response['data'];
        
        // Ensure consistent ID field across the app
        if (userData['_id'] != null) {
          userData['id'] = userData['_id']; // Add id field for compatibility
          userData['userId'] = userData['_id']; // Add userId field for compatibility
        }
        
        // Also store in shared preferences for fallback
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, json.encode(userData));
        
        print('👤 Current user data: ${userData['name']}');
        print('👤 User ID: ${userData['id']}');
        print('👤 User Role: ${userData['role']}');
        print('👤 User Department: ${userData['department']}');
        
        return {
          'success': true,
          'data': userData,
        };
      }
      return response;
    } catch (e) {
      print('❌ Error getting current user: $e');
      
      // Enhanced fallback: Try stored user data
      final storedResult = await getStoredUser();
      if (storedResult['success']) {
        print('🔄 Using stored user data as fallback');
        return storedResult;
      }
      
      return {
        'success': false,
        'error': 'Failed to get current user: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> getStoredUser() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final userString = prefs.getString(_userKey);
    if (userString != null) {
      final userData = json.decode(userString);
      
      // Ensure consistent ID fields
      if (userData['_id'] != null) {
        userData['id'] = userData['_id'];
        userData['userId'] = userData['_id'];
      }
      
      return {
        'success': true,
        'data': userData,
      };
    }
    return {'success': false, 'error': 'No stored user'};
  } catch (e) {
    return {'success': false, 'error': 'Error retrieving user: $e'};
  }
}

  static Future<Map<String, dynamic>> updateDetails(Map<String, dynamic> userData) async {
    return await ApiService.put('/auth/updatedetails', userData);
  }

  static Future<Map<String, dynamic>> updatePassword(
      String currentPassword, String newPassword) async {
    return await ApiService.put('/auth/updatepassword', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
  }

  static Future<Map<String, dynamic>> logout() async {
    final response = await ApiService.post('/auth/logout', {});
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    ApiService.removeAuthToken();
    
    return response;
  }

  static Future<Map<String, dynamic>> verifyToken() async {
    return await ApiService.get('/auth/verify');
  }

  static Future<Map<String, dynamic>> getAccessibleDashboards() async {
    return await ApiService.get('/auth/dashboards');
  }

  static Future<bool> hasToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_tokenKey);
  }

  // Get current token for debugging
  static Future<String?> getCurrentToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  // Debug method to check token status
  static Future<void> debugTokenStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final userString = prefs.getString(_userKey);
    
    print('=== TOKEN DEBUG INFO ===');
    print('🔑 Token exists: ${token != null}');
    if (token != null) {
      print('🔑 Token length: ${token.length}');
      print('🔑 Token preview: ${token.substring(0, token.length > 20 ? 20 : token.length)}...');
    }
    
    print('👤 User data exists: ${userString != null}');
    if (userString != null) {
      try {
        final user = json.decode(userString);
        print('👤 User role: ${user['role']}');
        print('👤 User email: ${user['email']}');
      } catch (e) {
        print('❌ Error parsing user data: $e');
      }
    }
    print('=======================');
  }
}