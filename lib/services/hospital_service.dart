import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'auth_service.dart';

class HospitalService {
  static const String _userKey = 'user_data';

  // Get incidents specifically for hospital - FIXED VERSION
  static Future<Map<String, dynamic>> getHospitalIncidents() async {
  try {
    print('🏥 Fetching hospital incidents...');
    
    final response = await ApiService.get('/incidents/hospital/incidents');
    
    print('📥 Raw API response: ${json.encode(response)}');
    
    if (response['success'] == true) {
      // FIXED: Handle both old and new response structures
      dynamic responseData = response['data'] ?? response;
      
      print('📊 Response data type: ${responseData.runtimeType}');
      
      // Check if we have the direct structure like web app
      if (responseData is Map && 
          (responseData.containsKey('incoming') || 
           responseData.containsKey('admitted') || 
           responseData.containsKey('discharged'))) {
        
        // This is the new direct structure
        print('✅ Using direct structure (incoming, admitted, discharged)');
        
        // Transform to match mobile app's expected format
        return {
          'success': true,
          'data': {
            'incoming': responseData['incoming'] ?? [],
            'admitted': responseData['admitted'] ?? [],
            'discharged': responseData['discharged'] ?? [],
            'hospitalName': responseData['hospitalName'] ?? 'Hospital',
            'totalCases': (responseData['incoming']?.length ?? 0) + 
                          (responseData['admitted']?.length ?? 0) + 
                          (responseData['discharged']?.length ?? 0)
          }
        };
      } 
      // Check if it's the old nested structure
      else if (responseData is Map && responseData['data'] != null) {
        print('🔄 Using nested structure');
        
        final nestedData = responseData['data'];
        
        return {
          'success': true,
          'data': {
            'incoming': nestedData['incoming'] ?? [],
            'admitted': nestedData['admitted'] ?? [],
            'discharged': nestedData['discharged'] ?? [],
            'hospitalName': nestedData['hospitalName'] ?? 'Hospital',
            'totalCases': (nestedData['incoming']?.length ?? 0) + 
                          (nestedData['admitted']?.length ?? 0) + 
                          (nestedData['discharged']?.length ?? 0)
          }
        };
      } else {
        print('❌ Unexpected response structure');
        print('🔍 Response keys: ${responseData.keys}');
        
        return {
          'success': true,
          'data': {
            'incoming': [],
            'admitted': [],
            'discharged': [],
            'hospitalName': 'Hospital',
            'totalCases': 0
          }
        };
      }
    }
    
    return response;
  } catch (e) {
    print('❌ Error getting hospital incidents: $e');
    return {
      'success': false,
      'error': 'Failed to load hospital incidents: $e',
    };
  }
}



// Add this to your HospitalService class

/// Respond to a hospital request (accept or reject)
static Future<Map<String, dynamic>> respondToHospitalRequest(
  String incidentId,
  String response, {
  String? reason,
}) async {
  try {
    print('🏥 Responding to hospital request: $incidentId');
    print('📊 Response: $response');
    if (reason != null) print('📝 Reason: $reason');

    final data = <String, dynamic>{
      'response': response,
    };

    // Only add reason for rejection
    if (response == 'rejected' && reason != null) {
      data['reason'] = reason;
    }

    final apiResponse = await ApiService.put(
      '/incidents/$incidentId/hospital-response',
      data,
    );

    print('📥 Hospital response API result: ${apiResponse['success']}');
    return apiResponse;
  } catch (e) {
    print('❌ Error responding to hospital request: $e');
    return {
      'success': false,
      'error': 'Failed to respond to request: $e',
    };
  }
}

/// Get all pending hospital requests
static Future<Map<String, dynamic>> getPendingRequests() async {
  try {
    print('🏥 Fetching pending hospital requests...');
    
    final response = await ApiService.get('/incidents/hospital/pending-requests');
    
    print('📥 Pending requests response: ${response['success']}');
    return response;
  } catch (e) {
    print('❌ Error getting pending requests: $e');
    return {
      'success': false,
      'error': 'Failed to get pending requests: $e',
    };
  }
}
static Future<Map<String, dynamic>> getRawHospitalIncidents() async {
  try {
    print('🔍 Getting raw hospital incidents...');
    
    final response = await ApiService.get('/incidents/debug/hospital-raw');
    
    print('📥 Raw response: ${json.encode(response)}');
    
    return response;
  } catch (e) {
    print('❌ Error getting raw hospital incidents: $e');
    return {
      'success': false,
      'error': 'Failed to load raw incidents: $e'
    };
  }
}

// Debug all hospital data in database
static Future<Map<String, dynamic>> debugAllHospitalData() async {
  try {
    print('🔍 Debugging ALL hospital data...');
    final response = await ApiService.get('/incidents/debug/all-hospital-data');
    print('📥 All hospital data: $response');
    return response;
  } catch (e) {
    print('❌ Error debugging all hospital data: $e');
    return {
      'success': false,
      'error': 'Failed to debug all data: $e'
    };
  }
}
static Future<Map<String, dynamic>> updateHospitalWorkflowStatus(
    String incidentId, 
    String status, 
    {String? medicalNotes,
     String? treatment,
     String? doctor,
     String? bedNumber}
  ) async {
    try {
      print('🏥 Updating hospital workflow status: $incidentId');
      print('📊 Status: $status');
      print('📝 Medical Notes: $medicalNotes');
      print('💊 Treatment: $treatment');

      final data = <String, dynamic>{
        'status': status,
      };

      if (medicalNotes != null) data['medicalNotes'] = medicalNotes;
      if (treatment != null) data['treatment'] = treatment;
      if (doctor != null) data['doctor'] = doctor;
      if (bedNumber != null) data['bedNumber'] = bedNumber;

      final response = await ApiService.put(
        '/incidents/$incidentId/hospital-status', 
        data
      );

      print('📥 Hospital status update response: ${response['success']}');
      
      return response;
    } catch (e) {
      print('💥 Error updating hospital workflow status: $e');
      return {
        'success': false,
        'error': 'Failed to update hospital status: $e',
      };
    }
  }

  // NEW: Get incidents by hospital status
  static Future<Map<String, dynamic>> getIncidentsByHospitalStatus(String status) async {
    try {
      final response = await ApiService.get('/incidents/hospital/status/$status');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to get incidents: $e',
      };
    }
  }
static Future<Map<String, dynamic>> debugHospitalEndpoint() async {
  try {
    print('🔍 Debugging hospital endpoint...');
    final response = await ApiService.get('/incidents/debug/hospital-endpoint');
    print('📥 Debug endpoint response: $response');
    return response;
  } catch (e) {
    print('❌ Error debugging hospital endpoint: $e');
    return {
      'success': false,
      'error': 'Failed to debug hospital endpoint: $e'
    };
  }
}
static Future<Map<String, dynamic>> fixHospitalStatus() async {
  try {
    print('🔧 Fixing hospital status...');
    final response = await ApiService.put('/incidents/fix-hospital-status', {});
    print('📥 Fix response: $response');
    return response;
  } catch (e) {
    print('❌ Error fixing hospital status: $e');
    return {
      'success': false,
      'error': 'Failed to fix hospital status: $e'
    };
  }
}
static Future<Map<String, dynamic>> debugHospitalQuery() async {
  try {
    print('🔍 Debugging hospital query...');
    final response = await ApiService.get('/incidents/debug/hospital-query');
    print('📥 Debug query response: $response');
    return response;
  } catch (e) {
    print('❌ Error debugging hospital query: $e');
    return {
      'success': false,
      'error': 'Failed to debug hospital query: $e'
    };
  }
}
  static Future<Map<String, dynamic>> getHospitalWorkflowDashboard() async {
    try {
      final response = await ApiService.get('/incidents/hospital/workflow');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to load workflow dashboard: $e',
      };
    }
  }
  // Fallback method using debug endpoint
  static Future<Map<String, dynamic>> _getHospitalIncidentsFallback() async {
    try {
      print('🔄 Using fallback method for hospital incidents...');

      final debugResponse =
          await ApiService.get('/incidents/debug/hospital-assignments');

      if (debugResponse['success'] == true) {
        final data = debugResponse['data'];
        print(
            '✅ Fallback successful - My incidents: ${data['myCompletedIncidents']}');

        // If we have incidents in debug data, try to get them properly
        if (data['myCompletedIncidents'] > 0) {
          // Try the main endpoint again
          final retryResponse =
              await ApiService.get('/incidents/hospital/incidents');
          if (retryResponse['success']) {
            return retryResponse;
          }
        }

        return {
          'success': true,
          'data': data['myIncidents'] ?? [],
          'message': 'Using debug data'
        };
      }

      return {'success': true, 'data': [], 'message': 'No incidents available'};
    } catch (e) {
      print('❌ Fallback method also failed: $e');
      return {'success': true, 'data': [], 'error': 'No incidents available'};
    }
  }

  // Create test incident and retry
  static Future<Map<String, dynamic>> createTestIncident() async {
    try {
      final hospitalName = await _getCurrentHospitalName();
      if (hospitalName == null) {
        return {'success': false, 'error': 'Could not identify hospital'};
      }

      print('🏥 Creating test incident for: $hospitalName');

      // Create a test incident by completing an existing one
      final incidentsResponse =
          await ApiService.get('/incidents?status=assigned');
      if (incidentsResponse['success'] && incidentsResponse['data'] is Map) {
        final incidentsData = incidentsResponse['data'];
        final incidentsList = incidentsData['data'] ?? [];

        if (incidentsList.isNotEmpty) {
          final testIncident = incidentsList.first;
          final incidentId = testIncident['_id'];

          // Complete this incident and assign to hospital
          final completeResponse =
              await ApiService.put('/incidents/$incidentId/status', {
            'status': 'completed',
            'hospital': hospitalName,
            'patientCondition': 'Test patient condition'
          });

          return completeResponse;
        }
      }

      return {
        'success': false,
        'error': 'No incidents available to convert to test incident'
      };
    } catch (e) {
      print('❌ Error creating test incident: $e');
      return {'success': false, 'error': 'Failed to create test incident: $e'};
    }
  }

  // Helper method to get current hospital name from stored data
  static Future<String?> _getCurrentHospitalName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userString = prefs.getString(_userKey);

      if (userString != null) {
        final userData = json.decode(userString);
        final hospital = userData['hospital'];
        print('👤 Hospital from stored user data: $hospital');

        // Handle hospital name variations
        if (hospital == 'Hospital') {
          return 'Jinnah Hospital'; // Map "Hospital" to "Jinnah Hospital"
        }
        return hospital;
      }

      // Try API as fallback
      final userResult = await AuthService.getCurrentUser();
      if (userResult['success']) {
        final user = userResult['data'];
        final hospital = user['hospital'];
        print('👤 Hospital from API: $hospital');

        // Handle hospital name variations
        if (hospital == 'Hospital') {
          return 'Jinnah Hospital'; // Map "Hospital" to "Jinnah Hospital"
        }
        return hospital;
      }

      return null;
    } catch (e) {
      print('❌ Error getting hospital name: $e');
      return null;
    }
  }

  // Update patient status
  static Future<Map<String, dynamic>> updatePatientStatus(
      String incidentId, String status, String condition) async {
    try {
      print('🏥 Updating patient status for incident: $incidentId');
      print('   - New Status: $status');
      print('   - Condition: $condition');

      final response = await ApiService.put('/incidents/$incidentId', {
        'hospitalStatus': status.toLowerCase(),
        'patientStatus': {
          'condition': condition,
          'updatedAt': DateTime.now().toIso8601String(),
        }
      });

      print('📥 Patient status update response: ${response['success']}');
      return response;
    } catch (e) {
      print('❌ Error updating patient status: $e');
      return {
        'success': false,
        'error': 'Failed to update patient status: $e',
      };
    }
  }

  // Get hospital dashboard data
  static Future<Map<String, dynamic>> getHospitalDashboard() async {
    try {
      final response = await ApiService.get('/dashboard/hospital');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to load hospital dashboard: $e',
      };
    }
  }

  // Debug method to check hospital setup
  static Future<void> debugHospitalSetup() async {
    try {
      print('=== HOSPITAL SETUP DEBUG ===');

      // Check current hospital
      final hospitalName = await _getCurrentHospitalName();
      print('🏥 Current Hospital: $hospitalName');

      // Check hospital assignments
      final debugResponse =
          await ApiService.get('/incidents/debug/hospital-assignments');
      if (debugResponse['success'] && debugResponse['data'] != null) {
        final data = debugResponse['data'];
        print('📊 All hospital assignments: ${data['allHospitalAssignments']}');
        print('🏥 My hospital incidents: ${data['myHospitalIncidents']}');
        print('✅ My completed incidents: ${data['myCompletedIncidents']}');

        // Print incident details
        final myIncidents = data['myIncidents'] ?? [];
        print('📋 My incidents details: ${myIncidents.length}');
        for (var incident in myIncidents) {
          print(
              '   - ${incident['id']}: ${incident['status']} -> ${incident['patientHospital']}');
        }
      } else {
        print('❌ Debug endpoint failed: ${debugResponse['error']}');
      }

      print('============================');
    } catch (e) {
      print('❌ Error in debugHospitalSetup: $e');
    }
  }
}
