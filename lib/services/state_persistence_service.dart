import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class StatePersistenceService {
  static const String _driverProgressKey = 'driver_progress_';
  static const String _currentIncidentKey = 'current_incident_';

  // Save driver progress for a specific incident
  static Future<void> saveDriverProgress(String driverId, String incidentId, Map<String, dynamic> progress) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '$_driverProgressKey$driverId$incidentId';
      await prefs.setString(key, json.encode(progress));
      print('💾 Saved driver progress for incident: $incidentId');
    } catch (e) {
      print('❌ Error saving driver progress: $e');
    }
  }

  // Get driver progress for a specific incident
  static Future<Map<String, dynamic>?> getDriverProgress(String driverId, String incidentId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '$_driverProgressKey$driverId$incidentId';
      final progressString = prefs.getString(key);
      if (progressString != null) {
        return Map<String, dynamic>.from(json.decode(progressString));
      }
    } catch (e) {
      print('❌ Error getting driver progress: $e');
    }
    return null;
  }

  // Save current active incident for driver
  static Future<void> saveCurrentIncident(String driverId, String incidentId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_currentIncidentKey$driverId', incidentId);
    } catch (e) {
      print('❌ Error saving current incident: $e');
    }
  }

  // Get current active incident for driver
  static Future<String?> getCurrentIncident(String driverId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('$_currentIncidentKey$driverId');
    } catch (e) {
      print('❌ Error getting current incident: $e');
      return null;
    }
  }

  // Clear driver progress (on logout or incident completion)
  static Future<void> clearDriverProgress(String driverId, String incidentId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_driverProgressKey$driverId$incidentId');
      await prefs.remove('$_currentIncidentKey$driverId');
      print('🗑️ Cleared driver progress for: $incidentId');
    } catch (e) {
      print('❌ Error clearing driver progress: $e');
    }
  }
}