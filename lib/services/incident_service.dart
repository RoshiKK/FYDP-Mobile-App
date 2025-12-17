// services/incident_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api_service.dart';
import 'navigation_service.dart';

class IncidentService {
  // Helper method to get GridFS image URL
  static String getGridFSImageUrl(String filename) {
  final baseUrl = ApiService.baseUrl;
  // Use singular "upload" to match backend
  return '$baseUrl/api/upload/image/$filename';
}

  static Future<Map<String, dynamic>> createIncidentWithPhotos(
      Map<String, dynamic> incidentData, List<File> photos) async {
    try {
      print('📸 Starting incident creation with ${photos.length} photos');
      
      // First upload photos to GridFS if any
      List<dynamic> uploadedPhotos = [];
      if (photos.isNotEmpty) {
        print('🔼 Uploading ${photos.length} photos to GridFS...');
        final uploadResponse = await _uploadPhotosToGridFS(photos);
        
        if (uploadResponse['success']) {
          uploadedPhotos = uploadResponse['data'];
          print('✅ Photos uploaded to GridFS successfully: ${uploadedPhotos.length}');
        } else {
          print('❌ Photo upload failed: ${uploadResponse['error']}');
          // Continue without photos if upload fails
          print('⚠️ Continuing without photos...');
        }
      }

      // Add GridFS photo references to incident data
      if (uploadedPhotos.isNotEmpty) {
        incidentData['photos'] = uploadedPhotos.map((photo) => {
          'filename': photo['filename'],
          'originalName': photo['originalName'],
          'size': photo['size'],
          'mimetype': photo['mimetype'],
          'uploadedAt': photo['uploadedAt']
        }).toList();
      }

      print('🚀 Creating incident with data: ${incidentData['category']}');
      print('📍 Location: ${incidentData['location']}');
      
      // Create incident
      final createResponse = await ApiService.post('/incidents', incidentData);
      
      if (createResponse['success']) {
        print('✅ Incident created successfully: ${createResponse['data']}');
        // Show success message
        _showSnackBar('Incident reported successfully!', Colors.green);
      } else {
        print('❌ Incident creation failed: ${createResponse['error']}');
        _showSnackBar('Failed to report incident: ${createResponse['error']}', Colors.red);
      }
      
      return createResponse;
    } catch (e) {
      print('💥 Error in createIncidentWithPhotos: $e');
      _showSnackBar('Error creating incident: $e', Colors.red);
      return {
        'success': false,
        'error': 'Error creating incident: $e',
      };
    }
  }

  // Upload photos to GridFS endpoint
  static Future<Map<String, dynamic>> _uploadPhotosToGridFS(List<File> photos) async {
    try {
      print('📁 Starting GridFS photo upload for ${photos.length} files');
      
      final baseUrl = ApiService.baseUrl;
      
      var request = http.MultipartRequest(
        'POST', 
        Uri.parse('$baseUrl/api/upload/incident-photos')
      );

      // Add headers including auth token
      request.headers.addAll(ApiService.headers);
      request.headers.remove('Content-Type'); // Let multer set content type

      // Add photos to the request
      for (int i = 0; i < photos.length; i++) {
        final file = photos[i];
        print('➕ Adding photo ${i + 1}: ${file.path}');
        
        try {
          final fileStream = http.ByteStream(Stream.castFrom(file.openRead()));
          final fileLength = await file.length();
          
          // Get file extension
          final extension = file.path.split('.').last.toLowerCase();
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          
          final multipartFile = http.MultipartFile(
            'photos', // Field name must match backend
            fileStream,
            fileLength,
            filename: 'incident_${timestamp}_$i.$extension',
          );
          
          request.files.add(multipartFile);
          print('✅ Photo ${i + 1} added successfully (${fileLength} bytes)');
        } catch (e) {
          print('❌ Error adding photo ${i + 1}: $e');
          return {
            'success': false,
            'error': 'Error processing photo ${i + 1}: $e',
          };
        }
      }

      print('🔼 Sending upload request to GridFS...');
      var response = await request.send();
      final responseBody = await response.stream.bytesToString();
      final responseData = json.decode(responseBody);

      print('📥 GridFS Upload response: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        print('✅ GridFS Upload successful: ${responseData['data']?.length ?? 0} photos');
        
        // Add image URLs to the response data
        final photosWithUrls = (responseData['data'] as List?)?.map((photo) {
          final filename = photo['filename'];
          return {
            ...photo,
            'imageUrl': getGridFSImageUrl(filename),
          };
        }).toList();
        
        return {
          'success': true,
          'data': photosWithUrls ?? responseData['data'],
        };
      } else {
        print('❌ GridFS Upload failed: ${responseData['message']}');
        return {
          'success': false,
          'error': responseData['message'] ?? 'Upload failed with status ${response.statusCode}',
          'statusCode': response.statusCode,
        };
      }
    } catch (e) {
      print('💥 GridFS Upload error: $e');
      return {
        'success': false,
        'error': 'GridFS upload error: $e',
      };
    }
  }

  // Get image URL from GridFS filename
  static String getImageUrlFromFilename(String filename) {
  if (filename.isEmpty) return '';
  
  // If already a URL, return as is
  if (filename.startsWith('http')) {
    return filename;
  }
  
  // Clean filename - remove any leading slashes
  String cleanFilename = filename.replaceAll(RegExp(r'^/'), '');
  
  // Check if it's a MongoDB ObjectId (24 hex characters)
  if (RegExp(r'^[a-f0-9]{24}$').hasMatch(cleanFilename)) {
    // Likely a GridFS file ID
    return getGridFSImageUrl(cleanFilename);
  }
  
  // Check if it has a file extension
  if (cleanFilename.contains('.')) {
    // Likely a filename with extension
    return getGridFSImageUrl(cleanFilename);
  }
  
  // If no extension, try to add .jpg (common case)
  return getGridFSImageUrl('$cleanFilename.jpg');
}

  // Helper method to process incident photos for display
  static List<Map> processIncidentPhotos(List<dynamic>? photos) {
    if (photos == null || photos.isEmpty) return [];
    
    return photos.map((photo) {
      if (photo is Map<String, dynamic>) {
        final filename = photo['filename'] ?? '';
        final originalName = photo['originalName'] ?? 'image.jpg';
        
        return {
          'filename': filename,
          'originalName': originalName,
          'size': photo['size'] ?? 0,
          'mimetype': photo['mimetype'] ?? 'image/jpeg',
          'uploadedAt': photo['uploadedAt'] ?? DateTime.now().toIso8601String(),
          'imageUrl': getImageUrlFromFilename(filename),
        };
      } else if (photo is String) {
        // Handle string URLs (backward compatibility)
        return {
          'filename': photo.split('/').last,
          'originalName': 'image.jpg',
          'size': 0,
          'mimetype': 'image/jpeg',
          'uploadedAt': DateTime.now().toIso8601String(),
          'imageUrl': photo,
        };
      }
      return {};
    }).where((photo) => photo.isNotEmpty).toList();
  }

  // Test GridFS connection
  static Future<Map<String, dynamic>> testGridFSConnection() async {
    try {
      final response = await ApiService.get('/upload/test-gridfs');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to test GridFS: $e',
      };
    }
  }

  // Get all uploaded files from GridFS
  static Future<Map<String, dynamic>> getGridFSFiles() async {
    try {
      final response = await ApiService.get('/upload/files');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to get GridFS files: $e',
      };
    }
  }

  // Helper method to show snackbar
  static void _showSnackBar(String message, Color color) {
    final context = NavigationService.navigatorKey.currentContext;
    if (context != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
   static Future<Map<String, dynamic>> getIncidents({
    String? status,
    int page = 1,
    int limit = 10,
  }) async {
    String endpoint = '/incidents?page=$page&limit=$limit';
    if (status != null && status != 'all') {
      endpoint += '&status=$status';
    }
    return await ApiService.get(endpoint);
  }

  static Future<Map<String, dynamic>> getIncident(String id) async {
    return await ApiService.get('/incidents/$id');
  }

  static Future<Map<String, dynamic>> createIncident(Map<String, dynamic> incidentData) async {
    return await ApiService.post('/incidents', incidentData);
  }

  static Future<Map<String, dynamic>> updateIncident(
      String incidentId, Map<String, dynamic> data) async {
    return await ApiService.put('/incidents/$incidentId', data);
  }

  static Future<Map<String, dynamic>> updateIncidentStatus(
    String incidentId, 
    String status, 
    {String? patientCondition, 
     String? hospital, 
     String? feedback}
  ) async {
    try {
      print('🚑 IncidentService: Updating incident $incidentId');
      print('🏥 Hospital: $hospital');
      print('📊 Status: $status');
      print('💊 Condition: $patientCondition');

      final data = <String, dynamic>{
        'status': status,
      };

      // CRITICAL FIX: Proper hospital assignment structure
      if (hospital != null) {
        data['hospital'] = hospital;
        data['patientCondition'] = patientCondition ?? 'Treated and Transported';
        
        // Ensure patientStatus is properly structured
        data['patientStatus'] = {
          'condition': patientCondition ?? 'Treated and Transported',
          'hospital': hospital,
          'updatedAt': DateTime.now().toIso8601String(),
        };
      }

      if (feedback != null) {
        data['feedback'] = feedback;
      }

      print('📤 Sending data to server: $data');
      
      final response = await ApiService.put('/incidents/$incidentId/status', data);
      
      print('📥 Server response: ${response['success']}');
      
      if (response['success'] == true) {
        print('✅ Incident status updated successfully');
        final responseData = response['data'];
        if (responseData != null) {
          print('📋 Updated incident data: ${responseData['patientStatus']}');
        }
      } else {
        print('❌ Failed to update incident: ${response['error']}');
      }
      
      return response;
    } catch (e) {
      print('💥 Error in updateIncidentStatus: $e');
      return {
        'success': false,
        'error': 'Failed to update incident status: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> approveIncident(String incidentId, {String? reason}) async {
    return await ApiService.put('/incidents/$incidentId/approve', {
      'reason': reason ?? 'Approved by admin',
    });
  }

  static Future<Map<String, dynamic>> rejectIncident(String incidentId, String reason) async {
    return await ApiService.put('/incidents/$incidentId/reject', {
      'reason': reason,
    });
  }

  static Future<Map<String, dynamic>> assignToDepartment(String incidentId, String department) async {
    return await ApiService.put('/incidents/$incidentId/assign', {
      'department': department
    });
  }

  static Future<Map<String, dynamic>> assignDriver(String incidentId, String driverId) async {
    try {
      final response = await ApiService.put('/incidents/$incidentId/assign', {
        'driverId': driverId,
      });
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to assign driver: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> getNearbyIncidents(
      double latitude, double longitude, int maxDistance) async {
    return await ApiService.get(
      '/incidents/nearby?latitude=$latitude&longitude=$longitude&maxDistance=$maxDistance',
    );
  }

  static Future<Map<String, dynamic>> getIncidentStats() async {
    return await ApiService.get('/incidents/stats');
  }

  static Future<Map<String, dynamic>> getMobileIncidents({String? status}) async {
    String endpoint = '/incidents/mobile/list';
    if (status != null && status != 'all') {
      endpoint += '?status=$status';
    }
    
    return await ApiService.get(endpoint);
  }

  static Future<Map<String, dynamic>> deleteIncident(String incidentId) async {
    return await ApiService.delete('/incidents/$incidentId');
  }

  // New: Get driver's assigned incidents
  static Future<Map<String, dynamic>> getDriverIncidents() async {
    try {
      final response = await ApiService.get('/incidents/driver/my-incidents');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to get driver incidents: $e',
      };
    }
  }

  // New: Get hospital incidents
  static Future<Map<String, dynamic>> getHospitalIncidents() async {
    try {
      final response = await ApiService.get('/incidents/hospital/incidents');
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to get hospital incidents: $e',
      };
    }
  }

  // New: Debug endpoint for testing
  static Future<Map<String, dynamic>> debugIncidentImages(String incidentId) async {
    try {
      final response = await ApiService.get('/incidents/$incidentId');
      if (response['success']) {
        final incidentData = response['data'];
        final photos = incidentData['photos'] ?? [];
        print('📸 Incident $incidentId has ${photos.length} photos:');
        
        for (var i = 0; i < photos.length; i++) {
          final photo = photos[i];
          print('  Photo $i: ${photo['filename']}');
          print('    URL: ${getImageUrlFromFilename(photo['filename'])}');
        }
      }
      return response;
    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to debug incident images: $e',
      };
    }
  }
}