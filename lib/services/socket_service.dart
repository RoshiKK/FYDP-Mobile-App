import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'api_service.dart'; // ADD THIS IMPORT

class SocketService {
  static IO.Socket? _socket;

  static void initialize() {
    // USE YOUR EXISTING ApiService.baseUrl instead of hardcoding
    final serverUrl = ApiService.baseUrl;
    
    _socket = IO.io(serverUrl, IO.OptionBuilder()
        .setTransports(['websocket'])
        .disableAutoConnect()
        .build());

    _socket!.connect();
    _socket!.onConnect((_) => print('✅ Socket connected to $serverUrl'));
    _socket!.onDisconnect((_) => print('❌ Socket disconnected'));
  }

  static void sendDriverLocation(String incidentId, double lat, double lng) {
    _socket?.emit('driver_location_update', {
      'incidentId': incidentId,
      'latitude': lat,
      'longitude': lng,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  static void listenToAmbulanceLocation(Function(Map) onLocationUpdate) {
    _socket?.on('ambulance_moving', (data) => onLocationUpdate(data));
  }

  static void listenForHospitalAlerts(Function(Map) onAlert) {
    _socket?.on('hospital_alert', (data) => onAlert(data));
  }

  static void listenForCaseCompletion(Function(Map) onComplete) {
    _socket?.on('case_completed', (data) => onComplete(data));
  }

  static void disconnect() => _socket?.disconnect();
}