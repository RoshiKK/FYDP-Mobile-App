import 'package:incident_reporting_app/services/auth_service.dart';
import 'package:incident_reporting_app/services/socket_service.dart';

import 'api_service.dart';

class DriverService {
  // Get incidents specifically assigned to the current driver
  static Future<Map<String, dynamic>> getDriverIncidents() async {
    try {
      final response = await ApiService.get('/incidents?status=assigned,in_progress');
      
      print('🚗 Driver incidents response: ${response['success']}');
      
      if (response['success'] == true) {
        List<dynamic> incidentsList = [];
        
        if (response['data'] is Map && response['data']['data'] is List) {
          incidentsList = response['data']['data'];
        } else if (response['data'] is List) {
          incidentsList = response['data'];
        }
        
        print('📊 Total incidents from API: ${incidentsList.length}');
        
        return {
          'success': true,
          'data': incidentsList,
        };
      }
      
      return response;
    } catch (e) {
      print('❌ Error getting driver incidents: $e');
      return {
        'success': false,
        'error': 'Failed to load driver incidents: $e',
      };
    }
  }


  // ─── NEW: Request hospital assignment ────────────────────────────────────
  static Future<Map<String, dynamic>> requestHospitalAssignment(
    String incidentId, {
    required String hospitalId,
    required String hospitalName,
    required String eta,
    required String distance,
  }) async {
    try {
      print('🏥 Requesting hospital assignment: $incidentId');
      print('   Hospital: $hospitalName ($hospitalId)');
      print('   ETA: $eta min, Distance: $distance km');

      final data = {
        'hospitalId': hospitalId,
        'hospitalName': hospitalName,
        'eta': eta,
        'distance': distance,
      };

      final response = await ApiService.post(
        '/incidents/$incidentId/request-hospital',
        data,
      );

      print('📥 Hospital request response: ${response['success']}');
      return response;
    } catch (e) {
      print('❌ Error requesting hospital: $e');
      return {
        'success': false,
        'error': 'Failed to request hospital: $e',
      };
    }
  }

static Future<Map<String, dynamic>> updatePatientPickupStatus(
  String incidentId, 
  String pickupStatus, 
  {String? notes}
) async {
  try {
    print('🚑 Updating patient pickup status: $incidentId');
    print('📊 Pickup Status: $pickupStatus');
    print('📝 Notes: $notes');

    final data = <String, dynamic>{
      'pickupStatus': pickupStatus,
    };

    if (notes != null && notes.isNotEmpty) {
      data['notes'] = notes;
    }

    final response = await ApiService.put(
      '/incidents/$incidentId/patient-pickup', 
      data
    );

    print('📥 Patient pickup status update response: ${response['success']}');
    
    return response;
  } catch (e) {
    print('💥 Error updating patient pickup status: $e');
    return {
      'success': false,
      'error': 'Failed to update patient pickup status: $e',
    };
  }
}  

static Future<Map<String, dynamic>> getDriverWorkflowDashboard() async {
    try {
      final response = await ApiService.get('/incidents/driver/workflow');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to load workflow dashboard: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> getMyAssignedIncidents() async {
  try {
    // This endpoint should return all incidents assigned to this driver
    final response = await ApiService.get('/incidents/driver/my-incidents');
    
    if (response['success'] == true) {
      List<dynamic> incidentsList = [];
      
      if (response['data'] is List) {
        incidentsList = response['data'];
      } else if (response['data'] is Map && response['data']['data'] is List) {
        incidentsList = response['data']['data'];
      }
      
      print('📊 Driver incidents loaded: ${incidentsList.length}');
      
      return {
        'success': true,
        'data': incidentsList,
      };
    }
    return response;
  } catch (e) {
    print('❌ Error in getMyAssignedIncidents: $e');
    return {
      'success': false,
      'error': 'Failed to load driver incidents: $e',
    };
  }
}
  static Future<Map<String, dynamic>> updateIncidentStatus(
    String incidentId, 
    String status, 
    String hospital, // Made required
    String patientCondition, // Made required
  ) async {
    try {
      print('🚑 Updating driver status: $incidentId');
      print('📊 Status: $status');
      print('🏥 Hospital: $hospital');
      print('💊 Condition: $patientCondition');

      final data = <String, dynamic>{
        'status': status,
        'hospital': hospital,
        'patientCondition': patientCondition,
      };

      final response = await ApiService.put(
        '/incidents/$incidentId/driver-status', 
        data
      );

      print('📥 Driver status update response: ${response['success']}');
      
      return response;
    } catch (e) {
      print('💥 Error updating driver status: $e');
      return {
        'success': false,
        'error': 'Failed to update driver status: $e',
      };
    }
  }
  

  // Add to DriverService class
static Future<Map<String, dynamic>> acceptIncident(String incidentId) async {
  try {
    final response = await ApiService.put(
      '/incidents/$incidentId/accept',
      {},
    );
    
    if (response['success'] == true) {
      // Emit socket event to confirm acceptance
      SocketService.emitDriverResponse(incidentId, 'accept');
      return {'success': true, 'data': response['data']};
    }
    
    return {'success': false, 'error': response['message'] ?? 'Failed to accept incident'};
  } catch (e) {
    print('Error accepting incident: $e');
    return {'success': false, 'error': e.toString()};
  }
}

static Future<Map<String, dynamic>> rejectIncident(
    String incidentId, String reason) async {
  try {
    final response = await ApiService.put(
      '/incidents/$incidentId/reject-driver',
      {'reason': reason},
    );
    
    if (response['success'] == true) {
      // Emit socket event to notify department of rejection
      SocketService.emitDriverResponse(incidentId, 'reject');
      return {'success': true, 'data': response['data']};
    }
    
    return {'success': false, 'error': response['message'] ?? 'Failed to reject incident'};
  } catch (e) {
    print('Error rejecting incident: $e');
    return {'success': false, 'error': e.toString()};
  }
}
static Future<Map<String, dynamic>> updateDriverStatus(
    String incidentId, 
    String status, 
    String hospital, // Made required
    String patientCondition, // Made required
  ) async {
    try {
      print('🚑 Updating driver status: $incidentId');
      print('📊 Status: $status');
      print('🏥 Hospital: $hospital');
      print('💊 Condition: $patientCondition');

      final data = <String, dynamic>{
        'status': status,
        'hospital': hospital,
        'patientCondition': patientCondition,
      };

      final response = await ApiService.put(
        '/incidents/$incidentId/driver-status', 
        data
      );

      print('📥 Driver status update response: ${response['success']}');
      
      return response;
    } catch (e) {
      print('💥 Error updating driver status: $e');
      return {
        'success': false,
        'error': 'Failed to update driver status: $e',
      };
    }
  }
 static Future<Map<String, dynamic>> updateDriverWorkflowStatus(
    String incidentId, 
    String status, 
    {String? hospital, 
     String? patientCondition}
  ) async {
    try {
      print('🚑 Updating driver workflow status: $incidentId');
      print('📊 Status: $status');
      print('🏥 Hospital: $hospital');
      print('💊 Condition: $patientCondition');

      final data = <String, dynamic>{
        'status': status,
      };

      if (hospital != null) {
        data['hospital'] = hospital;
      }
      if (patientCondition != null) {
        data['patientCondition'] = patientCondition;
      }

      final response = await ApiService.put(
        '/incidents/$incidentId/driver-status', 
        data
      );

      print('📥 Driver status update response: ${response['success']}');
      
      return response;
    } catch (e) {
      print('💥 Error updating driver workflow status: $e');
      return {
        'success': false,
        'error': 'Failed to update driver status: $e',
      };
    }
  }

  // NEW: Get incidents by driver status
  static Future<Map<String, dynamic>> getIncidentsByDriverStatus(String status) async {
    try {
      final response = await ApiService.get('/incidents/driver/status/$status');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to get incidents: $e',
      };
    }
  }

}

 Future<Map<String, dynamic>> getDriverCompletedIncidents() async {
    try {
      final response = await ApiService.get('/incidents?status=completed');
      
      if (response['success'] == true) {
        List<dynamic> allIncidents = [];
        
        if (response['data'] is Map && response['data']['data'] is List) {
          allIncidents = response['data']['data'];
        } else if (response['data'] is List) {
          allIncidents = response['data'];
        }
        
        // Get current driver ID
        final userResult = await AuthService.getCurrentUser();
        String? currentDriverId;
        
        if (userResult['success']) {
          final user = userResult['data'];
          currentDriverId = user['_id'] ?? user['id'] ?? user['userId'];
        }
        
        if (currentDriverId == null) {
          return {
            'success': false,
            'error': 'Could not identify driver',
            'data': []
          };
        }
        
        // Filter completed incidents assigned to current driver
        final myCompletedIncidents = allIncidents.where((incident) {
          final assignedTo = incident['assignedTo'];
          if (assignedTo == null || assignedTo['driver'] == null) {
            return false;
          }
          
          final assignedDriver = assignedTo['driver'];
          String assignedDriverId;
          
          if (assignedDriver is String) {
            assignedDriverId = assignedDriver;
          } else if (assignedDriver is Map) {
            assignedDriverId = assignedDriver['_id'] ?? assignedDriver['id'] ?? assignedDriver['userId'] ?? '';
          } else {
            assignedDriverId = '';
          }
          
          return assignedDriverId == currentDriverId;
        }).toList();
        
        print('✅ Completed incidents: ${myCompletedIncidents.length}');
        
        return {
          'success': true,
          'data': myCompletedIncidents,
        };
      }
      
      return response;
    } catch (e) {
      print('❌ Error getting completed incidents: $e');
      return {
        'success': false,
        'error': 'Failed to load completed incidents: $e',
      };
    }
  }
  Future<Map<String, dynamic>> _getDriverIncidentsFallback() async {
    try {
      print('🔄 Using enhanced fallback method for driver incidents');
      
      // Get current driver ID first
      final userResult = await AuthService.getCurrentUser();
      String? currentDriverId;
      
      if (userResult['success']) {
        final user = userResult['data'];
        currentDriverId = user['_id'] ?? user['id'] ?? user['userId'];
        print('👤 Current driver ID: $currentDriverId');
        
        if (currentDriverId == null) {
          return {
            'success': false,
            'error': 'Could not identify driver - no valid ID found',
            'data': []
          };
        }
        
        // Debug endpoint to check assignments
        final debugResponse = await ApiService.get('/incidents/debug/driver-assignments/$currentDriverId');
        if (debugResponse['success']) {
          print('🔍 Debug assignment check: ${debugResponse['count']} incidents found');
          return debugResponse;
        }
      }
      
      // Fallback to regular incidents endpoint
      final response = await ApiService.get('/incidents?status=assigned,in_progress,completed');
      
      if (response['success'] == true) {
        List<dynamic> allIncidents = [];
        
        // Handle different response formats
        if (response['data'] is Map && response['data']['data'] is List) {
          allIncidents = response['data']['data'];
        } else if (response['data'] is List) {
          allIncidents = response['data'];
        } else {
          allIncidents = [];
        }
        
        print('📊 All incidents from API: ${allIncidents.length}');
        
        // Filter incidents assigned to current driver
        final myIncidents = allIncidents.where((incident) {
          final assignedTo = incident['assignedTo'];
          if (assignedTo == null || assignedTo['driver'] == null) {
            return false;
          }
          
          final assignedDriver = assignedTo['driver'];
          String assignedDriverId;
          
          // Handle different driver ID formats
          if (assignedDriver is String) {
            assignedDriverId = assignedDriver;
          } else if (assignedDriver is Map) {
            assignedDriverId = assignedDriver['_id'] ?? assignedDriver['id'] ?? assignedDriver['userId'] ?? '';
          } else {
            assignedDriverId = '';
          }
          
          final isAssignedToMe = assignedDriverId == currentDriverId;
          final isActiveStatus = incident['status'] == 'assigned' || 
                               incident['status'] == 'in_progress' ||
                               incident['status'] == 'completed';
          
          if (isAssignedToMe) {
            print('🎯 MY INCIDENT: ${incident['_id']} - Status: ${incident['status']}');
            print('   - Driver Match: $assignedDriverId == $currentDriverId');
          }
          
          return isAssignedToMe && isActiveStatus;
        }).toList();
        
        print('✅ Final my assigned incidents: ${myIncidents.length}');
        
        return {
          'success': true,
          'data': myIncidents,
        };
      }
      
      return response;
    } catch (e) {
      print('❌ Error in enhanced fallback method: $e');
      return {
        'success': false,
        'error': 'Enhanced fallback method failed: $e',
      };
    }
  }

  // Update driver's current location
  Future<Map<String, dynamic>> updateDriverLocation(
    double latitude, 
    double longitude,
    String address,
  ) async {
    return await ApiService.put('/users/update-location', {
      'location': {
        'type': 'Point',
        'coordinates': [longitude, latitude],
        'address': address,
      }
    });
  }
Future<void> debugDriverInfo() async {
    try {
      final userResult = await AuthService.getCurrentUser();
      if (userResult['success']) {
        final user = userResult['data'];
        final driverId = user['_id'] ?? user['id'] ?? user['userId'];
        
        print('=== DRIVER DEBUG INFO ===');
        print('👤 User ID: $driverId');
        print('👤 Name: ${user['name']}');
        print('👤 Role: ${user['role']}');
        print('👤 Department: ${user['department']}');
        print('👤 Email: ${user['email']}');
        print('👤 All fields: ${user.keys.toList()}');
        
        // Check assignments for this driver
        final assignmentsResponse = await ApiService.get('/incidents/debug/driver-assignments/$driverId');
        if (assignmentsResponse['success']) {
          print('📋 Assignments found: ${assignmentsResponse['count']}');
          assignmentsResponse['incidents']?.forEach((incident) {
            print('   - ${incident['_id']}: ${incident['status']}');
          });
        } else {
          print('❌ Could not check assignments: ${assignmentsResponse['error']}');
        }
        print('========================');
      } else {
        print('❌ Could not get user data: ${userResult['error']}');
      }
    } catch (e) {
      print('❌ Error in debugDriverInfo: $e');
    }
  }