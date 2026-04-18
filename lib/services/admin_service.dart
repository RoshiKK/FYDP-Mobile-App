// services/admin_service.dart
import 'api_service.dart';

class AdminService {
  static Future<Map<String, dynamic>> approveIncident(String incidentId) async {
  try {
    final response = await ApiService.put(
      '/incidents/$incidentId/approve',
      {},
    );
    return response;
  } catch (e) {
    return {'success': false, 'error': e.toString()};
  }
}
  static Future<Map<String, dynamic>> getAdminDashboard() async {
  try {
    final response = await ApiService.get('/admin/dashboard');
    
    // 🔍 Log the FULL raw response so we can see its structure
    print('📊 AdminDashboard RAW response keys: ${response.keys.toList()}');
    print('📊 AdminDashboard data: ${response['data']}');
    
    if (response['success'] == true) {
      final data = response['data'];
      print('📊 Data keys: ${data?.keys?.toList()}');
      return response;
    }
    return response;
  } catch (e) {
    print('💥 Error getting admin dashboard: $e');
    return {'success': false, 'error': '$e'};
  }
}
 static Future<Map<String, dynamic>> rejectIncident(String incidentId, String reason) async {
  try {
    print('🔴 Rejecting incident: $incidentId with reason: $reason');
    final response = await ApiService.put(
      '/incidents/$incidentId/reject',
      {'reason': reason},
    );
    print('🔴 Reject response: $response');
    return response;
  } catch (e) {
    print('❌ rejectIncident error: $e');
    return {'success': false, 'error': e.toString()};
  }
}
  static Future<Map<String, dynamic>> bulkApproveIncidents(
  List<String> incidentIds, {
  required String department, // Make department required for bulk approve
}) async {
  try {
    final response = await ApiService.post(
      '/admin/incidents/bulk-actions',
      {
        'incidentIds': incidentIds,
        'action': 'approve',
        'department': department,
      },
    );
    
    return response;
  } catch (e) {
    print('❌ AdminService: Error bulk approving incidents - $e');
    return {
      'success': false,
      'error': 'Failed to bulk approve incidents: $e',
    };
  }
}

  static Future<Map<String, dynamic>> bulkRejectIncidents(
    List<String> incidentIds, 
    String reason,
  ) async {
    try {
      final response = await ApiService.post(
        '/admin/incidents/bulk-actions',
        {
          'incidentIds': incidentIds,
          'action': 'reject',
          'reason': reason,
        },
      );
      
      return response;
    } catch (e) {
      print('❌ AdminService: Error bulk rejecting incidents - $e');
      return {
        'success': false,
        'error': 'Failed to bulk reject incidents: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> bulkAssignDepartment(
    List<String> incidentIds, 
    String department,
  ) async {
    try {
      final response = await ApiService.post(
        '/admin/incidents/bulk-actions',
        {
          'incidentIds': incidentIds,
          'action': 'assign_department',
          'department': department,
        },
      );
      
      return response;
    } catch (e) {
      print('❌ AdminService: Error bulk assigning department - $e');
      return {
        'success': false,
        'error': 'Failed to bulk assign department: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> getAdminIncidents({
    String? status,
    String? search,
    int page = 1,
    int limit = 10,
  }) async {
    try {
      String endpoint = '/admin/incidents?page=$page&limit=$limit';
      if (status != null && status != 'all') {
        endpoint += '&status=$status';
      }
      if (search != null && search.isNotEmpty) {
        endpoint += '&search=$search';
      }
      
      return await ApiService.get(endpoint);
    } catch (e) {
      print('❌ AdminService: Error getting admin incidents - $e');
      return {
        'success': false,
        'error': 'Failed to get incidents: $e',
      };
    }
  }
}