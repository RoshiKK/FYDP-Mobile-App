import 'package:incident_reporting_app/services/api_service.dart';

class DashboardService {
  static Future<Map<String, dynamic>> getDashboardStats() async {
    return await ApiService.get('/dashboard/stats');
  }

  static Future<Map<String, dynamic>> getAdminDashboard() async {
    return await ApiService.get('/dashboard/admin');
  }

  static Future<Map<String, dynamic>> getDepartmentDashboard() async {
    return await ApiService.get('/dashboard/department');
  }

  static Future<Map<String, dynamic>> getDriverStats() async {
    try {
      final response = await ApiService.get('/dashboard/driver');
      
      print('🚗 Driver stats response: ${response['success']}');
      
      if (response['success'] == true) {
        final data = response['data'];
        print('📊 Driver stats data: $data');
        return {
          'success': true,
          'data': data,
        };
      } else {
        print('❌ Failed to get driver stats: ${response['error']}');
      }
      return response;
    } catch (e) {
      print('❌ Error getting driver stats: $e');
      return {
        'success': false,
        'error': 'Failed to load driver stats: $e',
      };
    }
  }

static Map<String, dynamic> _sanitizeDriverData(Map<dynamic, dynamic> data) {
  // Convert Map<dynamic, dynamic> to Map<String, dynamic>
  final Map<String, dynamic> sanitized = {};
  
  data.forEach((key, value) {
    final String stringKey = key.toString();
    
    if (value is Map<dynamic, dynamic>) {
      sanitized[stringKey] = _sanitizeDriverData(value);
    } else if (value is List) {
      sanitized[stringKey] = value.map((item) {
        if (item is Map<dynamic, dynamic>) {
          return _sanitizeDriverData(item);
        }
        return item.toString();
      }).toList();
    } else {
      sanitized[stringKey] = value;
    }
  });
  
  return sanitized;
}
  static Future<Map<String, dynamic>> getSuperAdminStats() async {
    return await ApiService.get('/dashboard/stats');
  }

  static Future<Map<String, dynamic>> getHospitalStats() async {
    try {
      final response = await ApiService.get('/dashboard/hospital');
      print('🏥 Hospital dashboard response: ${response['success']}');
      
      if (response['success'] == true) {
        final data = response['data'];
        print('📊 Hospital data received: $data');
        
        return {
          'success': true,
          'data': data,
        };
      } else {
        print('❌ Failed to get hospital stats: ${response['error']}');
      }
      return response;
    } catch (e) {
      print('❌ Error getting hospital stats: $e');
      return {
        'success': false,
        'error': 'Failed to load hospital stats: $e',
      };
    }
  }
}