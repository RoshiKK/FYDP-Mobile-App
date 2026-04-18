// services/api_service.dart - FIXED VERSION
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'network_service.dart';

class ApiService {
  // static String _baseUrl = 'http://10.0.2.2:5000';
  // static String _baseUrl = 'http://192.168.10.7:5000';
   static String _baseUrl = 'http://192.168.10.10:5000';
  // static  String _baseUrl = 'http://172.16.0.70:5000';

  // static String _baseUrl = 'http://172.16.0.14:5000';


  static const String _storageKey = 'api_base_url';
  
  static Map<String, String> headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  // Set authentication token
  static void setAuthToken(String token) {
    headers['Authorization'] = 'Bearer $token';
    print('🔑 Auth token set in headers');
  }

  // Remove authentication token
  static void removeAuthToken() {
    headers.remove('Authorization');
    print('🔑 Auth token removed from headers');
  }

  // Initialize with manual configuration
  static Future<void> initialize() async {
  print('🚀 Starting server initialization for Railway...');
  
  final prefs = await SharedPreferences.getInstance();
  
  // Try stored URL first
  final storedUrl = prefs.getString(_storageKey);
  if (storedUrl != null) {
    print('🔄 Using stored URL: $storedUrl');
    _baseUrl = storedUrl;
    return;
  }
  
  // Otherwise use the default Railway URL
  print('✅ Using Railway server: $_baseUrl');
}

  // Get current base URL
  static String get baseUrl => _baseUrl;

  // Manual server configuration
  static Future<Map<String, dynamic>> setManualServer(String ip, String port) async {
    try {
      final url = 'http://$ip:$port';
      _baseUrl = url;
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, _baseUrl);
      
      print('✅ Manual server configuration: $_baseUrl');
      return {
        'success': true,
        'message': 'Server configured successfully',
        'serverUrl': _baseUrl,
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Error setting URL: $e',
      };
    }
  }

  // Test connection to current server
  static Future<Map<String, dynamic>> testConnection() async {
    try {
      final stopwatch = Stopwatch()..start();
      final response = await http.get(
        Uri.parse('$_baseUrl/api/health'),
        headers: headers,
      ).timeout(const Duration(seconds: 5));

      stopwatch.stop();

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return {
          'success': true,
          'data': responseData,
          'responseTime': '${stopwatch.elapsedMilliseconds}ms',
          'serverUrl': _baseUrl,
          'message': 'Connected successfully to $_baseUrl',
        };
      } else {
        return {
          'success': false,
          'error': 'Server returned ${response.statusCode}',
          'serverUrl': _baseUrl,
        };
      }
    } catch (e) {
      return {
        'success': false,
        'error': 'Connection failed: $e',
        'serverUrl': _baseUrl,
      };
    }
  }

  // HTTP METHODS
  static Future<Map<String, dynamic>> get(String endpoint) async {
    try {
      if (kDebugMode) {
        print('🌐 GET: $_baseUrl/api$endpoint');
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/api$endpoint'),
        headers: headers,
      ).timeout(const Duration(seconds: 15));

      final responseData = json.decode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': responseData,
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'error': 'Authentication failed. Please login again.',
          'statusCode': response.statusCode,
        };
      } else {
        return {
          'success': false,
          'error': responseData['message'] ?? 'Request failed with status ${response.statusCode}',
          'statusCode': response.statusCode,
        };
      }
    } on TimeoutException {
      return {
        'success': false,
        'error': 'Request timeout. Please check your connection.',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Network error: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> post(String endpoint, dynamic data) async {
    try {
      if (kDebugMode) {
        print('🌐 POST: $_baseUrl/api$endpoint');
        print('📤 Data: $data');
      }

      final response = await http.post(
        Uri.parse('$_baseUrl/api$endpoint'),
        headers: headers,
        body: json.encode(data),
      ).timeout(const Duration(seconds: 15));

      final responseData = json.decode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          'success': true,
          'data': responseData,
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'error': 'Authentication failed. Please login again.',
          'statusCode': response.statusCode,
        };
      } else {
        return {
          'success': false,
          'error': responseData['message'] ?? 'Request failed',
          'statusCode': response.statusCode,
        };
      }
    } on TimeoutException {
      return {
        'success': false,
        'error': 'Request timeout. Please check your connection.',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Network error: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> put(String endpoint, dynamic data) async {
    try {
      if (kDebugMode) {
        print('🌐 PUT: $_baseUrl/api$endpoint');
        print('📤 Data: $data');
      }

      final response = await http.put(
        Uri.parse('$_baseUrl/api$endpoint'),
        headers: headers,
        body: json.encode(data),
      ).timeout(const Duration(seconds: 15));

      final responseData = json.decode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': responseData,
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'error': 'Authentication failed. Please login again.',
          'statusCode': response.statusCode,
        };
      } else {
        return {
          'success': false,
          'error': responseData['message'] ?? 'Request failed',
          'statusCode': response.statusCode,
        };
      }
    } on TimeoutException {
      return {
        'success': false,
        'error': 'Request timeout. Please check your connection.',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Network error: $e',
      };
    }
  }
static String getImageUrl(String imagePath) {
  if (imagePath.isEmpty) return '';
  
  // If it's already a full URL
  if (imagePath.startsWith('http')) {
    return imagePath;
  }
  
  // Extract filename from path
  String filename = imagePath;
  if (filename.contains('/')) {
    filename = filename.split('/').last;
  }
  
  // Handle common patterns
  if (filename.contains('.')) {
    // Looks like a filename with extension
    return '$_baseUrl/api/upload/image/$filename';
  }
  
  // If it's a MongoDB GridFS ID (24 hex chars)
  if (filename.length == 24 && RegExp(r'^[a-f0-9]{24}$').hasMatch(filename)) {
    return '$_baseUrl/api/upload/image/$filename';
  }
  
  // Last resort: return as is
  return '$_baseUrl/api/upload/image/$filename';
}

// NEW: Method to check if server is reachable
static Future<bool> isServerReachable() async {
  try {
    final response = await http.get(
      Uri.parse('$_baseUrl/api/health'),
      headers: headers,
    ).timeout(const Duration(seconds: 5));
    return response.statusCode == 200;
  } catch (e) {
    return false;
  }
}

// Add this method to ApiService class
static Future<Map<String, dynamic>> postMultipart(String endpoint, Map<String, dynamic> fields) async {
  try {
    if (kDebugMode) {
      print('🌐 POST Multipart: $_baseUrl/api$endpoint');
      print('📤 Fields count: ${fields.length}');
    }

    var uri = Uri.parse('$_baseUrl/api$endpoint');
    var request = http.MultipartRequest('POST', uri);
    
    // Add headers
    request.headers.addAll(headers);
    
    // Add fields and files
    fields.forEach((key, value) {
      if (value is File) {
        // Handle file upload
        request.files.add(
          http.MultipartFile(
            key,
            value.readAsBytes().asStream(),
            value.lengthSync(),
            filename: value.path.split('/').last,
          ),
        );
        if (kDebugMode) {
          print('📎 Attaching file: ${value.path} for field: $key');
        }
      } else if (value is List<File>) {
        // Handle multiple files
        for (var i = 0; i < value.length; i++) {
          final file = value[i];
          request.files.add(
            http.MultipartFile(
              key, // Format: photos[0], photos[1], etc.
              file.readAsBytes().asStream(),
              file.lengthSync(),
              filename: file.path.split('/').last,
            ),
          );
          if (kDebugMode) {
            print('📎 Attaching file ${i + 1}: ${file.path} for field: $key[$i]');
          }
        }
      } else {
        // Handle regular field
        request.fields[key] = value.toString();
        if (kDebugMode) {
          print('📝 Field: $key = $value');
        }
      }
    });

    // Send request
    final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(streamedResponse);
    
    final responseData = json.decode(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (kDebugMode) {
        print('✅ Multipart upload successful');
      }
      return {
        'success': true,
        'data': responseData,
      };
    } else if (response.statusCode == 401) {
      return {
        'success': false,
        'error': 'Authentication failed. Please login again.',
        'statusCode': response.statusCode,
      };
    } else {
      return {
        'success': false,
        'error': responseData['message'] ?? 'Upload failed',
        'statusCode': response.statusCode,
      };
    }
  } on TimeoutException {
    return {
      'success': false,
      'error': 'Upload timeout. Please check your connection.',
    };
  } catch (e) {
    if (kDebugMode) {
      print('💥 Multipart upload error: $e');
    }
    return {
      'success': false,
      'error': 'Upload error: $e',
    };
  }
}

// You might also want to add this helper method for better file handling
static Future<Map<String, dynamic>> uploadImages(
  String endpoint, 
  List<File> images, 
  Map<String, dynamic> data
) async {
  try {
    final fields = <String, dynamic>{};
    
    // Add regular fields
    data.forEach((key, value) {
      if (value is Map || value is List) {
        // Convert complex objects to JSON string
        fields[key] = json.encode(value);
      } else {
        fields[key] = value.toString();
      }
    });
    
    // Add images
    if (images.isNotEmpty) {
      fields['photos'] = images;
    }
    
    return await postMultipart(endpoint, fields);
  } catch (e) {
    return {
      'success': false,
      'error': 'Failed to prepare upload: $e',
    };
  }
}
  static Future<Map<String, dynamic>> delete(String endpoint) async {
    try {
      if (kDebugMode) {
        print('🌐 DELETE: $_baseUrl/api$endpoint');
      }

      final response = await http.delete(
        Uri.parse('$_baseUrl/api$endpoint'),
        headers: headers,
      ).timeout(const Duration(seconds: 15));

      final responseData = json.decode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': responseData,
        };
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'error': 'Authentication failed. Please login again.',
          'statusCode': response.statusCode,
        };
      } else {
        return {
          'success': false,
          'error': responseData['message'] ?? 'Request failed',
          'statusCode': response.statusCode,
        };
      }
    } on TimeoutException {
      return {
        'success': false,
        'error': 'Request timeout. Please check your connection.',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Network error: $e',
      };
    }
  }
}

