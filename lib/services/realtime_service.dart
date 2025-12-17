import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter/foundation.dart';

class RealtimeService {
  static WebSocketChannel? _channel;
  static Function(Map<String, dynamic>)? _onIncidentUpdate;

  static void connect(String url, Function(Map<String, dynamic>) onUpdate) {
    try {
      _channel = WebSocketChannel.connect(Uri.parse(url));
      _onIncidentUpdate = onUpdate;
      
      _channel!.stream.listen(
        (data) {
          if (kDebugMode) {
            print('📡 WebSocket message: $data');
          }
          try {
            final message = Map<String, dynamic>.from(json.decode(data));
            _onIncidentUpdate?.call(message);
          } catch (e) {
            print('❌ Error parsing WebSocket message: $e');
          }
        },
        onError: (error) {
          print('❌ WebSocket error: $error');
        },
        onDone: () {
          print('🔌 WebSocket disconnected');
        },
      );
    } catch (e) {
      print('💥 WebSocket connection error: $e');
    }
  }

  static void disconnect() {
    _channel?.sink.close();
    _channel = null;
    _onIncidentUpdate = null;
  }
}