import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'api_service.dart';

class SocketService {
  static IO.Socket? _socket;
  static bool _isInitialized = false;

  // ✅ Stores driver/department/admin IDs so they auto-rejoin on reconnect
  static String? _pendingDriverId;
  static String? _pendingDepartmentName;
  static String? _pendingAdminId;
  static String? _pendingHospitalId;  
  static String? _pendingCitizenId;

  // ─── INITIALIZE ──────────────────────────────────────────────────────────

  static void initialize() {
    if (_isInitialized && _socket != null && _socket!.connected) {
      print('✅ Socket already connected, skipping reinit');
      return;
    }

    final serverUrl = ApiService.baseUrl;
    print('🔌 Initializing socket to: $serverUrl');

    _socket = IO.io(serverUrl, IO.OptionBuilder()
        .setTransports(['websocket'])
        .disableAutoConnect()
        .enableReconnection()
        .setReconnectionAttempts(10)
        .setReconnectionDelay(2000)
        .build());

    _socket!.connect();

   _socket!.onConnect((_) {
  _isInitialized = true;
  print('✅ Socket CONNECTED! ID: ${_socket!.id}');

  if (_pendingDriverId != null) {
    _socket!.emit('join_driver', _pendingDriverId);
    print('🚗 Auto-rejoined driver room: driver_$_pendingDriverId');
  }

  if (_pendingDepartmentName != null) {
    _socket!.emit('join_department', _pendingDepartmentName);
    print('🏢 Auto-rejoined department room: $_pendingDepartmentName');
  }

  if (_pendingAdminId != null) {
    _socket!.emit('join_admin', _pendingAdminId);
    print('👮 Auto-rejoined admin room: $_pendingAdminId');
  }


  if (_pendingHospitalId != null) {
    _socket!.emit('join_hospital', _pendingHospitalId);
    print('🏥 Auto-rejoined hospital room: hospital_$_pendingHospitalId');
  }

  if (_pendingCitizenId != null) {
  _socket!.emit('join_citizen', _pendingCitizenId);
  print('👤 Auto-rejoined citizen room: citizen_$_pendingCitizenId');
}
});

    _socket!.onConnectError((err) {
      print('❌ Socket CONNECT ERROR: $err');
    });

    _socket!.onDisconnect((_) {
      _isInitialized = false;
      print('❌ Socket disconnected — will auto-reconnect');
    });

    _socket!.onReconnect((_) {
      print('🔄 Socket reconnected! ID: ${_socket!.id}');
    });

    _socket!.onError((err) {
      print('❌ Socket error: $err');
    });
  }

  // ─── ROOM JOINING ─────────────────────────────────────────────────────────

  /// Join driver personal room — stores ID so it survives reconnects
  static void joinDriverRoom(String driverId) {
    print('🚗 joinDriverRoom called with: $driverId');
    print('   socket null: ${_socket == null}');
    print('   socket connected: ${_socket?.connected}');

    // ✅ Always store — onConnect will use this to rejoin after any disconnect
    _pendingDriverId = driverId;

    if (_socket == null) {
      print('❌ joinDriverRoom: socket is null — was initialize() called?');
      return;
    }

    if (_socket!.connected) {
      _socket!.emit('join_driver', driverId);
      print('🚗 Emitted join_driver immediately for: $driverId');
    } else {
      // onConnect handler above will pick up _pendingDriverId automatically
      print('⏳ Not connected yet — will join driver room on connect');
    }
  }

  /// Join department room — stores name so it survives reconnects
  static void joinDepartmentRoom(String departmentName) {
    print('🏢 joinDepartmentRoom called with: $departmentName');

    // ✅ Always store — onConnect will use this to rejoin after any disconnect
    _pendingDepartmentName = departmentName;

    if (_socket == null) {
      print('❌ joinDepartmentRoom: socket is null');
      return;
    }

    if (_socket!.connected) {
      _socket!.emit('join_department', departmentName);
      print('🏢 Emitted join_department immediately for: $departmentName');
    } else {
      print('⏳ Not connected yet — will join department room on connect');
    }
  }

  /// Alias kept for backward compatibility
  static void joinOnConnect(String departmentName) {
    joinDepartmentRoom(departmentName);
  }

  /// Join admin room — stores ID so it survives reconnects
  static void joinAdminOnConnect(String adminId) {
    print('👮 joinAdminOnConnect called with: $adminId');

    // ✅ Always store — onConnect will use this to rejoin after any disconnect
    _pendingAdminId = adminId;

    if (_socket == null) {
      print('❌ joinAdminOnConnect: socket is null');
      return;
    }

    if (_socket!.connected) {
      _socket!.emit('join_admin', adminId);
      print('👮 Emitted join_admin immediately for: $adminId');
    } else {
      print('⏳ Not connected yet — will join admin room on connect');
    }
  }

  static void joinCitizenRoom(String citizenId) {
  print('👤 joinCitizenRoom called with: $citizenId');
  _pendingCitizenId = citizenId;

  if (_socket == null) return;

  if (_socket!.connected) {
    _socket!.emit('join_citizen', citizenId);
    print('👤 Emitted join_citizen for: $citizenId');
  } else {
    print('⏳ Not connected yet — will join citizen room on connect');
  }
}
static void onIncidentRejected(Function(Map<String, dynamic>) callback) {
  _socket?.off('incidentRejected');
  _socket?.on('incidentRejected', (data) {
    print('❌ incidentRejected received: $data');
    try {
      callback(Map<String, dynamic>.from(data));
    } catch (e) {
      print('❌ onIncidentRejected error: $e');
    }
  });
}

static void onIncidentApprovedForCitizen(Function(Map<String, dynamic>) callback) {
  _socket?.off('incidentUpdated');
  _socket?.on('incidentUpdated', (data) {
    try {
      callback(Map<String, dynamic>.from(data));
    } catch (e) {}
  });
}

static void removeCitizenListeners() {
  _socket?.off('incidentRejected');
  _socket?.off('incidentUpdated');
}

// Add to SocketService class
static void onCaseDelivered(Function(Map<String, dynamic>) callback) {
  _socket?.off('caseDelivered');
  _socket?.on('caseDelivered', (data) {
    print('📦 Case delivered event received!');
    print('📦 Data: $data');
    try {
      callback(Map<String, dynamic>.from(data));
    } catch (e) {
      print('❌ onCaseDelivered callback error: $e');
    }
  });
}

  // ─── DRIVER LISTENERS ─────────────────────────────────────────────────────

  static void onIncidentAssigned(Function(Map<String, dynamic>) callback) {
    print('👂 Registering incidentAssigned listener...');
    print('   socket null: ${_socket == null}');
    print('   socket connected: ${_socket?.connected}');

    _socket?.off('incidentAssigned');
    _socket?.on('incidentAssigned', (data) {
      print('🚨 *** incidentAssigned EVENT FIRED! ***');
      print('📦 Raw data: $data');
      try {
        callback(Map<String, dynamic>.from(data));
      } catch (e) {
        print('❌ onIncidentAssigned callback error: $e');
      }
    });

    print('👂 incidentAssigned listener registered. Socket null: ${_socket == null}');
  }

  static void onDriverAssigned(Function(dynamic) callback) {
    _socket?.off('driverAssigned');
    _socket?.on('driverAssigned', (data) {
      print('📡 driverAssigned event received');
      callback(data);
    });
  }

  static void emitDriverResponse(String incidentId, String response) {
    _socket?.emit('driverResponse', {
      'incidentId': incidentId,
      'response': response,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  // ─── DRIVER TIMER LISTENERS ───────────────────────────────────────────────

  /// Fired when a driver is assigned — starts the 2-minute acceptance window.
  /// data: { incidentId, timeoutMs, assignedAt, message }
  static void onAssignmentCountdown(Function(Map<String, dynamic>) callback) {
    _socket?.off('assignmentCountdown');
    _socket?.on('assignmentCountdown', (data) {
      print('⏱️ assignmentCountdown received: $data');
      try {
        callback(Map<String, dynamic>.from(data));
      } catch (e) {
        print('❌ onAssignmentCountdown callback error: $e');
      }
    });
  }

  /// Fired when the 2-minute window expires without driver response.
  /// data: { incidentId, message }
  static void onAssignmentExpired(Function(Map<String, dynamic>) callback) {
    _socket?.off('assignmentExpired');
    _socket?.on('assignmentExpired', (data) {
      print('⏰ assignmentExpired received: $data');
      try {
        callback(Map<String, dynamic>.from(data));
      } catch (e) {
        print('❌ onAssignmentExpired callback error: $e');
      }
    });
  }

  /// Fired when the driver's rejection has been processed and incident reassigned.
  /// data: { incidentId, message }
  static void onRejectionConfirmed(Function(Map<String, dynamic>) callback) {
    _socket?.off('rejectionConfirmed');
    _socket?.on('rejectionConfirmed', (data) {
      print('✅ rejectionConfirmed received: $data');
      try {
        callback(Map<String, dynamic>.from(data));
      } catch (e) {
        print('❌ onRejectionConfirmed callback error: $e');
      }
    });
  }

  /// Fired to the department when a driver rejects or times out.
  /// data: { incidentId, rejectedDriverName, reason, reassignedTo, message }
  static void onDriverRejected(Function(Map<String, dynamic>) callback) {
    _socket?.off('driverRejected');
    _socket?.on('driverRejected', (data) {
      print('🔁 driverRejected received: $data');
      try {
        callback(Map<String, dynamic>.from(data));
      } catch (e) {
        print('❌ onDriverRejected callback error: $e');
      }
    });
  }

  /// Remove all timer-related listeners (call when leaving driver/dept screen)
  static void removeTimerListeners() {
    _socket?.off('assignmentCountdown');
    _socket?.off('assignmentExpired');
    _socket?.off('rejectionConfirmed');
    _socket?.off('driverRejected');
  }

  // ─── ADMIN LISTENERS ──────────────────────────────────────────────────────

  static void onNewIncident(Function(Map<String, dynamic>) callback) {
    _socket?.off('newIncident');
    _socket?.on('newIncident', (data) {
      print('🚨 New incident received!');
      callback(Map<String, dynamic>.from(data));
    });
  }

  static void onIncidentUpdated(Function(Map<String, dynamic>) callback) {
    _socket?.off('incidentUpdated');
    _socket?.on('incidentUpdated', (data) {
      callback(Map<String, dynamic>.from(data));
    });
  }

  static void removeAdminListeners() {
    _socket?.off('newIncident');
    _socket?.off('incidentUpdated');
    _socket?.off('incidentApproved');
    _socket?.off('incidentRejected');
    _socket?.off('driverAssigned');
  }

  // ─── DEPARTMENT LISTENERS ─────────────────────────────────────────────────

  static void onIncidentApproved(Function(Map<String, dynamic>) callback) {
    _socket?.off('incidentApproved');
    _socket?.on('incidentApproved', (data) {
      print('🚨 INCIDENT APPROVED EVENT RECEIVED!');
      print('📦 Data: $data');
      callback(Map<String, dynamic>.from(data));
    });
  }

  static void onIncidentAvailable(Function(Map<String, dynamic>) callback) {
    _socket?.off('incidentAvailable');
    _socket?.on('incidentAvailable', (data) {
      print('📊 incidentAvailable received');
      print('📦 Data: $data');
      callback(Map<String, dynamic>.from(data));
    });
  }

  static void onIncidentClaimed(Function(Map<String, dynamic>) callback) {
    _socket?.off('incidentClaimed');
    _socket?.on('incidentClaimed', (data) {
      print('🔒 incidentClaimed received');
      callback(Map<String, dynamic>.from(data));
    });
  }

  static void onIncidentOpenToAll(Function(Map<String, dynamic>) callback) {
    _socket?.off('incidentOpenToAll');
    _socket?.on('incidentOpenToAll', (data) {
      print('🔓 incidentOpenToAll received');
      callback(Map<String, dynamic>.from(data));
    });
  }

  static void onIncidentAutoAssigned(Function(Map<String, dynamic>) callback) {
    _socket?.off('incidentAutoAssigned');
    _socket?.on('incidentAutoAssigned', (data) {
      print('🤖 incidentAutoAssigned received');
      callback(Map<String, dynamic>.from(data));
    });
  }

  static void removeDepartmentListeners() {
    _socket?.off('incidentApproved');
    _socket?.off('incidentClaimed');
    _socket?.off('incidentAvailable');
    _socket?.off('incidentOpenToAll');
    _socket?.off('incidentAutoAssigned');
    _socket?.off('incidentUpdated');
  }

  // ─── RECONNECT CALLBACK ───────────────────────────────────────────────────

  static void onReconnect(Function() callback) {
    _socket?.off('reconnect');
    _socket?.on('reconnect', (_) {
      print('🔄 Socket reconnected — triggering callback');
      callback();
    });
  }

  // ─── LOCATION & TRACKING ──────────────────────────────────────────────────

  static void sendDriverLocation(String incidentId, double lat, double lng) {
    _socket?.emit('driver_location_update', {
      'incidentId': incidentId,
      'latitude': lat,
      'longitude': lng,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }


  // Add to SocketService class

static void onHospitalRequest(Function(Map<String, dynamic>) callback) {
  _socket?.off('hospitalRequest');
  _socket?.on('hospitalRequest', (data) {
    print('🏥 Hospital request received!');
    print('📦 Data: $data');
    callback(Map<String, dynamic>.from(data));
  });
}

static void onHospitalResponse(Function(Map<String, dynamic>) callback) {
  _socket?.off('hospitalResponse');
  _socket?.on('hospitalResponse', (data) {
    print('🏥 Hospital response received!');
    print('📦 Data: $data');
    callback(Map<String, dynamic>.from(data));
  });
}

// Add hospital room joining
static void joinHospitalRoom(String hospitalId) {
  print('🏥 joinHospitalRoom called with: $hospitalId');
  
  // Store for reconnect — same pattern as driver/department
  _pendingHospitalId = hospitalId;

  if (_socket == null) {
    print('❌ joinHospitalRoom: socket is null');
    return;
  }

  if (_socket!.connected) {
    _socket!.emit('join_hospital', hospitalId);
    print('🏥 Emitted join_hospital immediately for: $hospitalId');
  } else {
    print('⏳ Socket not connected yet — will join hospital room on connect');
  }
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

  static void emitDriverLocation(String incidentId, double lat, double lng) {
  _socket?.emit('driverLocationUpdate', {
    'incidentId': incidentId,
    'latitude': lat,
    'longitude': lng,
    'timestamp': DateTime.now().toIso8601String(),
  });
  print('📍 Emitted driver location: $lat, $lng for incident: $incidentId');
}

static void emitDriverArrivedAtHospital(String incidentId, String hospitalName) {
  _socket?.emit('driverArrivedAtHospital', {
    'incidentId': incidentId,
    'hospitalName': hospitalName,
    'arrivedAt': DateTime.now().toIso8601String(),
  });
  print('🏥 Emitted driver arrived at hospital for incident: $incidentId');
}

static void onDriverLocationUpdate(Function(Map<String, dynamic>) callback) {
  _socket?.off('driverLocationUpdate');
  _socket?.on('driverLocationUpdate', (data) {
    print('📍 Driver location update received: $data');
    try {
      callback(Map<String, dynamic>.from(data));
    } catch (e) {
      print('❌ onDriverLocationUpdate error: $e');
    }
  });
}

static void onDriverArrivedAtHospital(Function(Map<String, dynamic>) callback) {
  _socket?.off('driverArrivedAtHospital');
  _socket?.on('driverArrivedAtHospital', (data) {
    print('🏥 Driver arrived at hospital notification received: $data');
    try {
      callback(Map<String, dynamic>.from(data));
    } catch (e) {
      print('❌ onDriverArrivedAtHospital error: $e');
    }
  });
}

static void removeHospitalListeners() {
  _socket?.off('hospitalRequest');
  _socket?.off('hospitalResponse');
  _socket?.off('driverLocationUpdate');
  _socket?.off('driverArrivedAtHospital');
}


  // ─── UTILS ────────────────────────────────────────────────────────────────

  static bool get isConnected => _socket?.connected ?? false;

  static String? get socketId => _socket?.id;

  /// Call when user logs out — clears stored IDs so rooms aren't rejoined
 static void clearRoomIds() {
  _pendingDriverId = null;
  _pendingDepartmentName = null;
  _pendingAdminId = null;
  _pendingHospitalId = null; // ✅ ADD
  print('🧹 Cleared all pending room IDs');
}
  static void disconnect() {
    clearRoomIds();
    _socket?.disconnect();
  }
}