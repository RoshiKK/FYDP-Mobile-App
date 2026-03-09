// // services/incident_service.dart
// import 'dart:convert';
// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:http/http.dart' as http;
// import 'api_service.dart';
// import 'navigation_service.dart';

// class IncidentService {
//   // Helper method to get GridFS image URL
//   static String getGridFSImageUrl(String filename) {
//   final baseUrl = ApiService.baseUrl;
//   // Use singular "upload" to match backend
//   return '$baseUrl/api/upload/image/$filename';
// }

//   static Future<Map<String, dynamic>> createIncidentWithPhotos(
//       Map<String, dynamic> incidentData, List<File> photos) async {
//     try {
//       print('📸 Starting incident creation with ${photos.length} photos');
      
//       // First upload photos to GridFS if any
//       List<dynamic> uploadedPhotos = [];
//       if (photos.isNotEmpty) {
//         print('🔼 Uploading ${photos.length} photos to GridFS...');
//         final uploadResponse = await _uploadPhotosToGridFS(photos);
        
//         if (uploadResponse['success']) {
//           uploadedPhotos = uploadResponse['data'];
//           print('✅ Photos uploaded to GridFS successfully: ${uploadedPhotos.length}');
//         } else {
//           print('❌ Photo upload failed: ${uploadResponse['error']}');
//           // Continue without photos if upload fails
//           print('⚠️ Continuing without photos...');
//         }
//       }

//       // Add GridFS photo references to incident data
//       if (uploadedPhotos.isNotEmpty) {
//         incidentData['photos'] = uploadedPhotos.map((photo) => {
//           'filename': photo['filename'],
//           'originalName': photo['originalName'],
//           'size': photo['size'],
//           'mimetype': photo['mimetype'],
//           'uploadedAt': photo['uploadedAt']
//         }).toList();
//       }

//       print('🚀 Creating incident with data: ${incidentData['category']}');
//       print('📍 Location: ${incidentData['location']}');
      
//       // Create incident
//       final createResponse = await ApiService.post('/incidents', incidentData);
      
//       if (createResponse['success']) {
//         print('✅ Incident created successfully: ${createResponse['data']}');
//         // Show success message
//         _showSnackBar('Incident reported successfully!', Colors.green);
//       } else {
//         print('❌ Incident creation failed: ${createResponse['error']}');
//         _showSnackBar('Failed to report incident: ${createResponse['error']}', Colors.red);
//       }
      
//       return createResponse;
//     } catch (e) {
//       print('💥 Error in createIncidentWithPhotos: $e');
//       _showSnackBar('Error creating incident: $e', Colors.red);
//       return {
//         'success': false,
//         'error': 'Error creating incident: $e',
//       };
//     }
//   }

//   // Upload photos to GridFS endpoint
//   static Future<Map<String, dynamic>> _uploadPhotosToGridFS(List<File> photos) async {
//     try {
//       print('📁 Starting GridFS photo upload for ${photos.length} files');
      
//       final baseUrl = ApiService.baseUrl;
      
//       var request = http.MultipartRequest(
//         'POST', 
//         Uri.parse('$baseUrl/api/upload/incident-photos')
//       );

//       // Add headers including auth token
//       request.headers.addAll(ApiService.headers);
//       request.headers.remove('Content-Type'); // Let multer set content type

//       // Add photos to the request
//       for (int i = 0; i < photos.length; i++) {
//         final file = photos[i];
//         print('➕ Adding photo ${i + 1}: ${file.path}');
        
//         try {
//           final fileStream = http.ByteStream(Stream.castFrom(file.openRead()));
//           final fileLength = await file.length();
          
//           // Get file extension
//           final extension = file.path.split('.').last.toLowerCase();
//           final timestamp = DateTime.now().millisecondsSinceEpoch;
          
//           final multipartFile = http.MultipartFile(
//             'photos', // Field name must match backend
//             fileStream,
//             fileLength,
//             filename: 'incident_${timestamp}_$i.$extension',
//           );
          
//           request.files.add(multipartFile);
//           print('✅ Photo ${i + 1} added successfully (${fileLength} bytes)');
//         } catch (e) {
//           print('❌ Error adding photo ${i + 1}: $e');
//           return {
//             'success': false,
//             'error': 'Error processing photo ${i + 1}: $e',
//           };
//         }
//       }

//       print('🔼 Sending upload request to GridFS...');
//       var response = await request.send();
//       final responseBody = await response.stream.bytesToString();
//       final responseData = json.decode(responseBody);

//       print('📥 GridFS Upload response: ${response.statusCode}');
      
//       if (response.statusCode == 200) {
//         print('✅ GridFS Upload successful: ${responseData['data']?.length ?? 0} photos');
        
//         // Add image URLs to the response data
//         final photosWithUrls = (responseData['data'] as List?)?.map((photo) {
//           final filename = photo['filename'];
//           return {
//             ...photo,
//             'imageUrl': getGridFSImageUrl(filename),
//           };
//         }).toList();
        
//         return {
//           'success': true,
//           'data': photosWithUrls ?? responseData['data'],
//         };
//       } else {
//         print('❌ GridFS Upload failed: ${responseData['message']}');
//         return {
//           'success': false,
//           'error': responseData['message'] ?? 'Upload failed with status ${response.statusCode}',
//           'statusCode': response.statusCode,
//         };
//       }
//     } catch (e) {
//       print('💥 GridFS Upload error: $e');
//       return {
//         'success': false,
//         'error': 'GridFS upload error: $e',
//       };
//     }
//   }

//   // Get image URL from GridFS filename
//   static String getImageUrlFromFilename(String filename) {
//   if (filename.isEmpty) return '';
  
//   // If already a URL, return as is
//   if (filename.startsWith('http')) {
//     return filename;
//   }
  
//   // Clean filename - remove any leading slashes
//   String cleanFilename = filename.replaceAll(RegExp(r'^/'), '');
  
//   // Check if it's a MongoDB ObjectId (24 hex characters)
//   if (RegExp(r'^[a-f0-9]{24}$').hasMatch(cleanFilename)) {
//     // Likely a GridFS file ID
//     return getGridFSImageUrl(cleanFilename);
//   }
  
//   // Check if it has a file extension
//   if (cleanFilename.contains('.')) {
//     // Likely a filename with extension
//     return getGridFSImageUrl(cleanFilename);
//   }
  
//   // If no extension, try to add .jpg (common case)
//   return getGridFSImageUrl('$cleanFilename.jpg');
// }

//   // Helper method to process incident photos for display
//   static List<Map> processIncidentPhotos(List<dynamic>? photos) {
//     if (photos == null || photos.isEmpty) return [];
    
//     return photos.map((photo) {
//       if (photo is Map<String, dynamic>) {
//         final filename = photo['filename'] ?? '';
//         final originalName = photo['originalName'] ?? 'image.jpg';
        
//         return {
//           'filename': filename,
//           'originalName': originalName,
//           'size': photo['size'] ?? 0,
//           'mimetype': photo['mimetype'] ?? 'image/jpeg',
//           'uploadedAt': photo['uploadedAt'] ?? DateTime.now().toIso8601String(),
//           'imageUrl': getImageUrlFromFilename(filename),
//         };
//       } else if (photo is String) {
//         // Handle string URLs (backward compatibility)
//         return {
//           'filename': photo.split('/').last,
//           'originalName': 'image.jpg',
//           'size': 0,
//           'mimetype': 'image/jpeg',
//           'uploadedAt': DateTime.now().toIso8601String(),
//           'imageUrl': photo,
//         };
//       }
//       return {};
//     }).where((photo) => photo.isNotEmpty).toList();
//   }

//   // Test GridFS connection
//   static Future<Map<String, dynamic>> testGridFSConnection() async {
//     try {
//       final response = await ApiService.get('/upload/test-gridfs');
//       return response;
//     } catch (e) {
//       return {
//         'success': false,
//         'error': 'Failed to test GridFS: $e',
//       };
//     }
//   }

//   // Get all uploaded files from GridFS
//   static Future<Map<String, dynamic>> getGridFSFiles() async {
//     try {
//       final response = await ApiService.get('/upload/files');
//       return response;
//     } catch (e) {
//       return {
//         'success': false,
//         'error': 'Failed to get GridFS files: $e',
//       };
//     }
//   }

//   // Helper method to show snackbar
//   static void _showSnackBar(String message, Color color) {
//     final context = NavigationService.navigatorKey.currentContext;
//     if (context != null) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(
//           content: Text(message),
//           backgroundColor: color,
//           duration: const Duration(seconds: 3),
//         ),
//       );
//     }
//   }
//    static Future<Map<String, dynamic>> getIncidents({
//     String? status,
//     int page = 1,
//     int limit = 10,
//   }) async {
//     String endpoint = '/incidents?page=$page&limit=$limit';
//     if (status != null && status != 'all') {
//       endpoint += '&status=$status';
//     }
//     return await ApiService.get(endpoint);
//   }

//   static Future<Map<String, dynamic>> getIncident(String id) async {
//     return await ApiService.get('/incidents/$id');
//   }

//   static Future<Map<String, dynamic>> createIncident(Map<String, dynamic> incidentData) async {
//     return await ApiService.post('/incidents', incidentData);
//   }

//   static Future<Map<String, dynamic>> updateIncident(
//       String incidentId, Map<String, dynamic> data) async {
//     return await ApiService.put('/incidents/$incidentId', data);
//   }

//   static Future<Map<String, dynamic>> updateIncidentStatus(
//     String incidentId, 
//     String status, 
//     {String? patientCondition, 
//      String? hospital, 
//      String? feedback}
//   ) async {
//     try {
//       print('🚑 IncidentService: Updating incident $incidentId');
//       print('🏥 Hospital: $hospital');
//       print('📊 Status: $status');
//       print('💊 Condition: $patientCondition');

//       final data = <String, dynamic>{
//         'status': status,
//       };

//       // CRITICAL FIX: Proper hospital assignment structure
//       if (hospital != null) {
//         data['hospital'] = hospital;
//         data['patientCondition'] = patientCondition ?? 'Treated and Transported';
        
//         // Ensure patientStatus is properly structured
//         data['patientStatus'] = {
//           'condition': patientCondition ?? 'Treated and Transported',
//           'hospital': hospital,
//           'updatedAt': DateTime.now().toIso8601String(),
//         };
//       }

//       if (feedback != null) {
//         data['feedback'] = feedback;
//       }

//       print('📤 Sending data to server: $data');
      
//       final response = await ApiService.put('/incidents/$incidentId/status', data);
      
//       print('📥 Server response: ${response['success']}');
      
//       if (response['success'] == true) {
//         print('✅ Incident status updated successfully');
//         final responseData = response['data'];
//         if (responseData != null) {
//           print('📋 Updated incident data: ${responseData['patientStatus']}');
//         }
//       } else {
//         print('❌ Failed to update incident: ${response['error']}');
//       }
      
//       return response;
//     } catch (e) {
//       print('💥 Error in updateIncidentStatus: $e');
//       return {
//         'success': false,
//         'error': 'Failed to update incident status: $e',
//       };
//     }
//   }

//   static Future<Map<String, dynamic>> approveIncident(String incidentId, {String? reason}) async {
//     return await ApiService.put('/incidents/$incidentId/approve', {
//       'reason': reason ?? 'Approved by admin',
//     });
//   }

//   static Future<Map<String, dynamic>> rejectIncident(String incidentId, String reason) async {
//     return await ApiService.put('/incidents/$incidentId/reject', {
//       'reason': reason,
//     });
//   }

//   static Future<Map<String, dynamic>> assignToDepartment(String incidentId, String department) async {
//     return await ApiService.put('/incidents/$incidentId/assign', {
//       'department': department
//     });
//   }

//   static Future<Map<String, dynamic>> assignDriver(String incidentId, String driverId) async {
//     try {
//       final response = await ApiService.put('/incidents/$incidentId/assign', {
//         'driverId': driverId,
//       });
//       return response;
//     } catch (e) {
//       return {
//         'success': false,
//         'error': 'Failed to assign driver: $e',
//       };
//     }
//   }

//   static Future<Map<String, dynamic>> getNearbyIncidents(
//       double latitude, double longitude, int maxDistance) async {
//     return await ApiService.get(
//       '/incidents/nearby?latitude=$latitude&longitude=$longitude&maxDistance=$maxDistance',
//     );
//   }

//   static Future<Map<String, dynamic>> getIncidentStats() async {
//     return await ApiService.get('/incidents/stats');
//   }

//   static Future<Map<String, dynamic>> getMobileIncidents({String? status}) async {
//     String endpoint = '/incidents/mobile/list';
//     if (status != null && status != 'all') {
//       endpoint += '?status=$status';
//     }
    
//     return await ApiService.get(endpoint);
//   }

//   static Future<Map<String, dynamic>> deleteIncident(String incidentId) async {
//     return await ApiService.delete('/incidents/$incidentId');
//   }

//   // New: Get driver's assigned incidents
//   static Future<Map<String, dynamic>> getDriverIncidents() async {
//     try {
//       final response = await ApiService.get('/incidents/driver/my-incidents');
//       return response;
//     } catch (e) {
//       return {
//         'success': false,
//         'error': 'Failed to get driver incidents: $e',
//       };
//     }
//   }

//   // New: Get hospital incidents
//   static Future<Map<String, dynamic>> getHospitalIncidents() async {
//     try {
//       final response = await ApiService.get('/incidents/hospital/incidents');
//       return response;
//     } catch (e) {
//       return {
//         'success': false,
//         'error': 'Failed to get hospital incidents: $e',
//       };
//     }
//   }

//   // New: Debug endpoint for testing
//   static Future<Map<String, dynamic>> debugIncidentImages(String incidentId) async {
//     try {
//       final response = await ApiService.get('/incidents/$incidentId');
//       if (response['success']) {
//         final incidentData = response['data'];
//         final photos = incidentData['photos'] ?? [];
//         print('📸 Incident $incidentId has ${photos.length} photos:');
        
//         for (var i = 0; i < photos.length; i++) {
//           final photo = photos[i];
//           print('  Photo $i: ${photo['filename']}');
//           print('    URL: ${getImageUrlFromFilename(photo['filename'])}');
//         }
//       }
//       return response;
//     } catch (e) {
//       return {
//         'success': false,
//         'error': 'Failed to debug incident images: $e',
//       };
//     }
//   }
// }


// lib/services/incident_service.dart

import 'dart:convert';
import 'dart:io';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'api_service.dart';

class IncidentService {
  // ─── Get Incidents with Debug Logs ───────────────────────────────────────
  static Future<IncidentResponse> getIncidents({
    int page = 1,
    int limit = 10,
    String? status,
  }) async {
    print('🔍 IncidentService: Fetching incidents');
    print('   Page: $page, Limit: $limit, Status: $status');
    
    try {
      String endpoint = '/incidents?page=$page&limit=$limit';
      if (status != null && status.isNotEmpty) {
        endpoint += '&status=$status';
      }
      
      print('🌐 GET: $endpoint');
      final response = await ApiService.get(endpoint);
      
      print('📥 Response received:');
      print('   Success: ${response['success']}');
      
      if (response['success'] == true) {
        final incidentResponse = IncidentResponse.fromJson(response);
        print('✅ Successfully parsed ${incidentResponse.data.length} incidents');
        
        // Log first incident for debugging
        if (incidentResponse.data.isNotEmpty) {
          final first = incidentResponse.data.first;
          print('📋 Sample incident:');
          print('   ID: ${first.id}');
          print('   Category: ${first.category}');
          print('   Status: ${first.status}');
          print('   Driver Status: ${first.driverStatus}');
          print('   Hospital Status: ${first.hospitalStatus}');
          print('   Location: ${first.location.address}');
          print('   Photos count: ${first.photos.length}');
          if (first.assignedTo != null) {
            print('   Assigned to: ${first.assignedTo?.driverName}');
            print('   Department: ${first.assignedTo?.department}');
          }
        }
        
        return incidentResponse;
      } else {
        print('❌ API returned success false: ${response['error']}');
        return IncidentResponse(
          success: false,
          data: [],
        );
      }
    } catch (e, stackTrace) {
      print('💥 ERROR in getIncidents: $e');
      print('   Stack trace: $stackTrace');
      return IncidentResponse(
        success: false,
        data: [],
      );
    }
  }

  // ─── Get Single Incident ─────────────────────────────────────────────────
  static Future<Incident?> getIncidentById(String id) async {
    print('🔍 IncidentService: Fetching incident by ID: $id');
    
    try {
      final response = await ApiService.get('/incidents/$id');
      
      print('📥 Response for incident $id:');
      print('   Success: ${response['success']}');
      
      if (response['success'] == true) {
        final incidentResponse = IncidentResponse.fromJson(response);
        if (incidentResponse.data.isNotEmpty) {
          print('✅ Successfully fetched incident: ${incidentResponse.data.first.category}');
          return incidentResponse.data.first;
        }
      }
      
      return null;
    } catch (e) {
      print('💥 Error fetching incident: $e');
      return null;
    }
  }

  // ─── Create Incident ─────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> createIncident(Map<String, dynamic> data) async {
    print('📝 IncidentService: Creating new incident');
    print('   Category: ${data['category']}');
    print('   Priority: ${data['priority']}');
    
    try {
      final response = await ApiService.post('/incidents', data);
      
      print('📥 Create incident response:');
      print('   Success: ${response['success']}');
      
      return response;
    } catch (e) {
      print('💥 Error creating incident: $e');
      return {
        'success': false,
        'error': 'Failed to create incident: $e',
      };
    }
  }

  // ─── Create Incident with Photos ─────────────────────────────────────────
  static Future<Map<String, dynamic>> createIncidentWithPhotos(
    Map<String, dynamic> data,
    List<File> photos,
  ) async {
    print('📸 IncidentService: Creating incident with ${photos.length} photos');
    
    try {
      // Prepare the data
      final Map<String, dynamic> formData = {
        'description': data['description'] ?? '',
        'category': data['category'] ?? 'Accident',
        'priority': data['priority'] ?? 'medium',
      'location': json.encode(data['location'] ?? {}), // ✅ Keep encoding — multipart requires strings
    };
      
      print('📤 Sending multipart request with ${photos.length} photos');
      print('📝 Form data: ${formData.keys}');
      
      // Use the postMultipart method
      final response = await ApiService.postMultipart('/incidents', {
        ...formData,
        if (photos.isNotEmpty) 'photos': photos, // Add photos array
      });
      
      print('📥 Create incident with photos response:');
      print('   Success: ${response['success']}');
      
      if (response['success'] == true && response['data'] != null) {
        print('✅ Incident created successfully with ID: ${response['data']['_id']}');
      }
      
      return response;
    } catch (e) {
      print('💥 Error creating incident with photos: $e');
      return {
        'success': false,
        'error': 'Failed to create incident: $e',
      };
    }
  }

  // ─── Approve Incident ────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> approveIncident(
    String incidentId, {
    required String department,
    String? reason,
  }) async {
    print('✅ IncidentService: Approving incident $incidentId');
    print('   Department: $department');
    if (reason != null) print('   Reason: $reason');
    
    try {
      final Map<String, dynamic> data = {
        'department': department,
      };
      if (reason != null && reason.isNotEmpty) {
        data['reason'] = reason;
      }
      
      final response = await ApiService.put(
        '/incidents/$incidentId/approve',
        data,
      );
      
      print('📥 Approve incident response:');
      print('   Success: ${response['success']}');
      
      if (response['success'] == true) {
        print('✅ Incident $incidentId approved and assigned to $department');
        return {
          'success': true,
          'data': response['data'],
          'message': 'Incident approved and assigned to $department',
        };
      } else {
        print('❌ Failed to approve incident: ${response['error']}');
        return {
          'success': false,
          'error': response['error'] ?? 'Failed to approve incident',
        };
      }
    } catch (e) {
      print('💥 Error approving incident: $e');
      return {
        'success': false,
        'error': 'Failed to approve incident: $e',
      };
    }
  }

  // ─── Reject Incident ─────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> rejectIncident(
    String incidentId,
    String reason,
  ) async {
    print('❌ IncidentService: Rejecting incident $incidentId');
    print('   Reason: $reason');
    
    try {
      final response = await ApiService.put(
        '/incidents/$incidentId/reject',
        {'reason': reason},
      );
      
      print('📥 Reject incident response:');
      print('   Success: ${response['success']}');
      
      return response;
    } catch (e) {
      print('💥 Error rejecting incident: $e');
      return {
        'success': false,
        'error': 'Failed to reject incident: $e',
      };
    }
  }

  // ─── Update Driver Status ────────────────────────────────────────────────
  static Future<Map<String, dynamic>> updateDriverStatus(
    String incidentId,
    String status, // 'arrived', 'transporting', 'delivered', 'completed'
  ) async {
    print('🚗 IncidentService: Updating driver status for $incidentId to $status');
    
    try {
      final response = await ApiService.put(
        '/incidents/$incidentId/driver-status',
        {'status': status},
      );
      
      print('📥 Update driver status response:');
      print('   Success: ${response['success']}');
      
      if (response['success'] == true) {
        return {
          'success': true,
          'data': response['data'],
          'message': 'Driver status updated to $status',
        };
      } else {
        return {
          'success': false,
          'error': response['error'] ?? 'Failed to update driver status',
        };
      }
    } catch (e) {
      print('💥 Error updating driver status: $e');
      return {
        'success': false,
        'error': 'Failed to update driver status: $e',
      };
    }
  }

  // ─── Update Patient Pickup Status ────────────────────────────────────────
  static Future<Map<String, dynamic>> updatePatientPickupStatus(
    String incidentId,
    String status, // 'picked_up', 'taken_by_someone', 'expired'
  ) async {
    print('🚑 IncidentService: Updating patient pickup status for $incidentId to $status');
    
    try {
      final response = await ApiService.put(
        '/incidents/$incidentId/patient-pickup',
        {'status': status},
      );
      
      print('📥 Update patient pickup response:');
      print('   Success: ${response['success']}');
      
      if (response['success'] == true) {
        return {
          'success': true,
          'data': response['data'],
          'message': 'Patient pickup status updated to $status',
        };
      } else {
        return {
          'success': false,
          'error': response['error'] ?? 'Failed to update patient pickup status',
        };
      }
    } catch (e) {
      print('💥 Error updating patient pickup status: $e');
      return {
        'success': false,
        'error': 'Failed to update patient pickup status: $e',
      };
    }
  }

  // ─── Get Driver Incidents ────────────────────────────────────────────────
  static Future<IncidentResponse> getDriverIncidents() async {
    print('🚗 IncidentService: Fetching incidents for current driver');
    
    try {
      final response = await ApiService.get('/incidents/driver/my-incidents');
      
      if (response['success'] == true) {
        return IncidentResponse.fromJson(response);
      } else {
        return IncidentResponse(
          success: false,
          data: [],
        );
      }
    } catch (e) {
      print('💥 Error fetching driver incidents: $e');
      return IncidentResponse(
        success: false,
        data: [],
      );
    }
  }

  // ─── Get Hospital Incidents ──────────────────────────────────────────────
  static Future<IncidentResponse> getHospitalIncidents() async {
    print('🏥 IncidentService: Fetching incidents for current hospital');
    
    try {
      final response = await ApiService.get('/incidents/hospital/incidents');
      
      if (response['success'] == true) {
        return IncidentResponse.fromJson(response);
      } else {
        return IncidentResponse(
          success: false,
          data: [],
        );
      }
    } catch (e) {
      print('💥 Error fetching hospital incidents: $e');
      return IncidentResponse(
        success: false,
        data: [],
      );
    }
  }

  // ─── Get Nearby Incidents ────────────────────────────────────────────────
  static Future<IncidentResponse> getNearbyIncidents({
    required double latitude,
    required double longitude,
    double radius = 5.0, // radius in km
  }) async {
    print('📍 IncidentService: Fetching nearby incidents at ($latitude, $longitude)');
    
    try {
      final response = await ApiService.get(
        '/incidents/nearby?lat=$latitude&lng=$longitude&radius=$radius',
      );
      
      if (response['success'] == true) {
        return IncidentResponse.fromJson(response);
      } else {
        return IncidentResponse(
          success: false,
          data: [],
        );
      }
    } catch (e) {
      print('💥 Error fetching nearby incidents: $e');
      return IncidentResponse(
        success: false,
        data: [],
      );
    }
  }

  // ─── Get Drivers by Department ───────────────────────────────────────────
  static Future<Map<String, dynamic>> getDriversByDepartment(String department) async {
    print('🚗 IncidentService: Fetching drivers for department: $department');
    
    try {
      final response = await ApiService.get('/users/drivers/$department');
      
      print('📥 Get drivers response:');
      print('   Success: ${response['success']}');
      
      if (response['success'] == true) {
        print('✅ Successfully fetched ${response['data']?.length ?? 0} drivers');
        return response;
      } else {
        return {
          'success': false,
          'error': response['error'] ?? 'Failed to fetch drivers',
        };
      }
    } catch (e) {
      print('💥 Error fetching drivers: $e');
      return {
        'success': false,
        'error': 'Failed to fetch drivers: $e',
      };
    }
  }

  // ─── Get Department Drivers ──────────────────────────────────────────────
  static Future<Map<String, dynamic>> getDepartmentDrivers() async {
    print('🚗 IncidentService: Fetching drivers for current department');
    
    try {
      final response = await ApiService.get('/users/department/drivers');
      
      if (response['success'] == true) {
        return response;
      } else {
        return {
          'success': false,
          'error': response['error'] ?? 'Failed to fetch drivers',
        };
      }
    } catch (e) {
      print('💥 Error fetching department drivers: $e');
      return {
        'success': false,
        'error': 'Failed to fetch drivers: $e',
      };
    }
  }

  // ─── Helper: Get Image URL from Filename ─────────────────────────────────
  static String getImageUrlFromFilename(String filename) {
    if (filename.isEmpty) return '';
    
    // If it's already a full URL
    if (filename.startsWith('http')) {
      return filename;
    }
    
    // Handle common patterns
    return '${ApiService.baseUrl}/api/upload/image/$filename';
  }

  // ─── COPYWITH METHOD FOR INCIDENT ────────────────────────────────────────
  static Incident copyWith(Incident original, {
    String? id,
    ReportedBy? reportedBy,
    String? description,
    String? category,
    String? priority,
    Location? location,
    List<Photo>? photos,
    String? status,
    String? driverStatus,
    String? hospitalStatus,
    AssignedTo? assignedTo,
    PatientStatus? patientStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
    // Additional convenience parameters
    String? department,
    String? driverName,
    String? driverId,
  }) {
    
    // Handle assignedTo update if department, driverName, or driverId is provided
    AssignedTo? updatedAssignedTo = assignedTo ?? original.assignedTo;
    
    if (department != null || driverName != null || driverId != null) {
      updatedAssignedTo = AssignedTo(
        department: department ?? updatedAssignedTo?.department ?? 'Not assigned',
        driver: driverId ?? updatedAssignedTo?.driver ?? '',
        driverName: driverName ?? updatedAssignedTo?.driverName ?? 'Unknown',
        assignedAt: DateTime.now(),
      );
    }
    
    // Handle patientStatus update
    PatientStatus? updatedPatientStatus = patientStatus ?? original.patientStatus;
    
    return Incident(
      id: id ?? original.id,
      reportedBy: reportedBy ?? original.reportedBy,
      description: description ?? original.description,
      category: category ?? original.category,
      priority: priority ?? original.priority,
      location: location ?? original.location,
      photos: photos ?? original.photos,
      status: status ?? original.status,
      driverStatus: driverStatus ?? original.driverStatus,
      hospitalStatus: hospitalStatus ?? original.hospitalStatus,
      assignedTo: updatedAssignedTo,
      patientStatus: updatedPatientStatus,
      createdAt: createdAt ?? original.createdAt,
      updatedAt: updatedAt ?? original.updatedAt,
    );
  }

  // ─── Convenience method for assigning department ─────────────────────────
  static Incident assignDepartment(Incident incident, String department) {
    return copyWith(
      incident,
      department: department,
      status: 'assigned',
    );
  }

  // ─── Convenience method for assigning driver ─────────────────────────────
  static Incident assignDriver(Incident incident, String driverId, String driverName) {
    return copyWith(
      incident,
      driverId: driverId,
      driverName: driverName,
    );
  }

  // ─── Convenience method for updating driver status ───────────────────────
  static Incident updateDriverStatus_(Incident incident, String newStatus) {
    return copyWith(
      incident,
      driverStatus: newStatus,
    );
  }

  // ─── Convenience method for updating hospital status ─────────────────────
  static Incident updateHospitalStatus(Incident incident, String newStatus) {
    return copyWith(
      incident,
      hospitalStatus: newStatus,
    );
  }

  // ─── Convenience method for updating patient status ──────────────────────
  static Incident updatePatientStatus(
    Incident incident, {
    required String condition,
    String? hospital,
    String? medicalNotes,
    String? doctor,
    String? bedNumber,
  }) {
    final newPatientStatus = PatientStatus(
      condition: condition,
      hospital: hospital ?? incident.patientStatus?.hospital ?? 'Not assigned',
      medicalNotes: medicalNotes ?? incident.patientStatus?.medicalNotes ?? '',
      doctor: doctor ?? incident.patientStatus?.doctor ?? 'Not assigned',
      bedNumber: bedNumber ?? incident.patientStatus?.bedNumber ?? 'Not assigned',
    );
    
    return copyWith(
      incident,
      patientStatus: newPatientStatus,
    );
  }

  // ─── Helper to check if server is reachable ──────────────────────────────
  static Future<bool> isServerReachable() async {
    return await ApiService.isServerReachable();
  }

  // ─── Test Connection ─────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> testConnection() async {
    return await ApiService.testConnection();
  }
}