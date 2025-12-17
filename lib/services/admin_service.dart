// services/admin_service.dart
import 'api_service.dart';

class AdminService {
  static Future<Map<String, dynamic>> approveIncident(
  String incidentId, {
  required String department, // Make department required
}) async {
  try {
    final data = <String, dynamic>{
      'department': department, // Always send department
    };
    
    final response = await ApiService.put(
      '/incidents/$incidentId/approve',
      data,
    );
    
    print('✅ AdminService: Approve incident response - ${response['success']}');
    if (response['success'] == true) {
      final responseData = response['data'];
      if (responseData != null && responseData is Map) {
        final assignedTo = responseData['assignedTo'] as Map<String, dynamic>?;
        print('📋 Assigned department: ${assignedTo?['department']}');
      }
    }
    
    return response;
  } catch (e) {
    print('❌ AdminService: Error approving incident - $e');
    return {
      'success': false,
      'error': 'Failed to approve incident: $e',
    };
  }
}

  static Future<Map<String, dynamic>> getAdminDashboard() async {
    try {
      final response = await ApiService.get('/admin/dashboard');
      
      print('📊 AdminDashboard response: ${response['success']}');
      if (response['success'] == true) {
        print('✅ Admin dashboard data loaded successfully');
        final data = response['data'];
        if (data != null) {
          print('📈 Overview stats: ${data['overview']}');
          print('📝 Recent incidents: ${data['recentIncidents']?.length ?? 0}');
        }
      } else {
        print('❌ Failed to load admin dashboard: ${response['error']}');
      }
      
      return response;
    } catch (e) {
      print('💥 Error getting admin dashboard: $e');
      return {
        'success': false,
        'error': 'Failed to load admin dashboard: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> rejectIncident(
    String incidentId, 
    String reason,
  ) async {
    try {
      final response = await ApiService.put(
        '/incidents/$incidentId/reject',
        {'reason': reason},
      );
      
      return response;
    } catch (e) {
      print('❌ AdminService: Error rejecting incident - $e');
      return {
        'success': false,
        'error': 'Failed to reject incident: $e',
      };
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