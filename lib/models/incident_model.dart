import 'package:flutter/material.dart';

class Incident {
  final String id;
  final String? imageUrl;
  final String location;
  final DateTime time;
  final String department;
  final String status;
  final int similarIncidents;
  final bool? accepted;
  final String? assignedTo;
  final String? priority;
  final String? description;
  final String? reportedBy;
  final String? reportedById;
  final String? patientPickupStatus; // Added field
  final List<dynamic>? photos;
  final Map<String, dynamic>? locationData;
  final Map<String, dynamic>? assignedToData;
  final Map<String, dynamic>? patientStatus;
  final String? category;
  final List<dynamic>? duplicateIncidents;
  final String? exactAddress;
  final List<double>? coordinates;
  String? assignedDriverId;
  String? assignedDriverName;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Map<String, dynamic>? timestamps;
  final List<dynamic>? actions;
  final String? departmentStatus;
  final String? driverStatus;
  final String? hospitalStatus;

  Incident({
    required this.id,
    this.imageUrl,
    required this.location,
    required this.time,
    required this.department,
    required this.status,
    this.similarIncidents = 0,
    this.accepted,
    this.assignedTo,
    this.priority,
    this.description,
    this.reportedBy,
    this.reportedById,
    this.patientPickupStatus, // Added to constructor
    this.photos,
    this.locationData,
    this.assignedToData,
    this.patientStatus,
    this.category,
    this.duplicateIncidents,
    this.exactAddress,
    this.coordinates,
    this.assignedDriverId,
    this.assignedDriverName,
    this.createdAt,
    this.updatedAt,
    this.timestamps,
    this.actions,
    this.departmentStatus,
    required this.hospitalStatus,
    required this.driverStatus,
  });

  factory Incident.fromJson(Map<String, dynamic> json) {
    // Handle location data
    String locationAddress = 'Unknown Location';
    String exactAddress = 'Unknown Location';
    List<double>? coordinates;
    
    if (json['location'] is Map) {
      final locationMap = json['location'] as Map<String, dynamic>;
      locationAddress = locationMap['address'] ?? 'Unknown Location';
      exactAddress = locationAddress;
      
      if (locationMap['coordinates'] is List) {
        final coords = locationMap['coordinates'] as List;
        if (coords.length >= 2) {
          coordinates = [
            coords[0]?.toDouble() ?? 0.0,
            coords[1]?.toDouble() ?? 0.0
          ];
        }
      }
    } else if (json['location'] is String) {
      locationAddress = json['location'] ?? 'Unknown Location';
      exactAddress = locationAddress;
    }

    // Handle department assignment
    String department = 'Not Assigned';
    if (json['assignedTo'] != null && json['assignedTo'] is Map) {
      final assignedToMap = json['assignedTo'] as Map<String, dynamic>;
      department = assignedToMap['department'] ?? 'Not Assigned';
    }  

    // Handle time
    DateTime time;
    try {
      if (json['createdAt'] is String) {
        time = DateTime.parse(json['createdAt']);
      } else if (json['createdAt'] is DateTime) {
        time = json['createdAt'];
      } else if (json['time'] is String) {
        time = DateTime.parse(json['time']);
      } else if (json['time'] is DateTime) {
        time = json['time'];
      } else {
        time = DateTime.now();
      }
    } catch (e) {
      time = DateTime.now();
    }

    // Parse workflow status fields with null safety
    final driverStatus = json['driverStatus']?.toString() ?? 'assigned';
    final hospitalStatus = json['hospitalStatus']?.toString() ?? 'pending';

    return Incident(
      id: json['_id'] ?? json['id'] ?? '',
      photos: json['photos'],
      location: exactAddress,
      exactAddress: exactAddress,
      coordinates: coordinates,
      time: time,
      patientPickupStatus: json['patientPickupStatus'], // Added to factory
      department: department,
      status: json['status'] ?? 'pending',
      priority: json['priority'] ?? 'medium',
      description: json['description'] ?? 'No description',
      reportedBy: 'Unknown',
      reportedById: json['reportedBy']?.toString(),
      locationData: json['location'] is Map ? json['location'] : null,
      assignedToData: json['assignedTo'] is Map ? json['assignedTo'] : null,
      patientStatus: json['patientStatus'] is Map ? json['patientStatus'] : null,
      similarIncidents: json['duplicateIncidents'] != null && json['duplicateIncidents'] is List 
          ? (json['duplicateIncidents'] as List).length 
          : 0,
      assignedTo: json['assignedTo'] is Map
          ? ((json['assignedTo'] as Map<String, dynamic>)?['driver']?['name']?.toString())
          : null,
      category: json['category'] ?? 'Other',
      duplicateIncidents: json['duplicateIncidents'],
      hospitalStatus: hospitalStatus,
      driverStatus: driverStatus,
      createdAt: json['createdAt'] is String ? DateTime.parse(json['createdAt']) : null,
      updatedAt: json['updatedAt'] is String ? DateTime.parse(json['updatedAt']) : null,
      timestamps: json['timestamps'] is Map ? Map<String, dynamic>.from(json['timestamps']) : null,
      actions: json['actions'] is List ? List<dynamic>.from(json['actions']) : null,
    );
  }

  Incident copyWith({
    String? id,
    String? imageUrl,
    String? location,
    DateTime? time,
    String? department,
    String? status,
    int? similarIncidents,
    bool? accepted,
    String? assignedTo,
    String? priority,
    String? description,
    String? reportedBy,
    String? reportedById,
    String? patientPickupStatus, // Added to copyWith
    List<dynamic>? photos,
    Map<String, dynamic>? locationData,
    Map<String, dynamic>? assignedToData,
    Map<String, dynamic>? patientStatus,
    String? category,
    List<dynamic>? duplicateIncidents,
    String? exactAddress,
    List<double>? coordinates,
    String? assignedDriverId,
    String? assignedDriverName,
    DateTime? createdAt,
    DateTime? updatedAt,
    Map<String, dynamic>? timestamps,
    List<dynamic>? actions,
    String? departmentStatus,
    String? hospitalStatus,
    String? driverStatus,
  }) {
    return Incident(
      id: id ?? this.id,
      imageUrl: imageUrl ?? this.imageUrl,
      location: location ?? this.location,
      time: time ?? this.time,
      department: department ?? this.department,
      status: status ?? this.status,
      similarIncidents: similarIncidents ?? this.similarIncidents,
      accepted: accepted ?? this.accepted,
      assignedTo: assignedTo ?? this.assignedTo,
      priority: priority ?? this.priority,
      description: description ?? this.description,
      reportedBy: reportedBy ?? this.reportedBy,
      reportedById: reportedById ?? this.reportedById,
      patientPickupStatus: patientPickupStatus ?? this.patientPickupStatus, // Added
      photos: photos ?? this.photos,
      locationData: locationData ?? this.locationData,
      assignedToData: assignedToData ?? this.assignedToData,
      patientStatus: patientStatus ?? this.patientStatus,
      category: category ?? this.category,
      duplicateIncidents: duplicateIncidents ?? this.duplicateIncidents,
      exactAddress: exactAddress ?? this.exactAddress,
      coordinates: coordinates ?? this.coordinates,
      assignedDriverId: assignedDriverId ?? this.assignedDriverId,
      assignedDriverName: assignedDriverName ?? this.assignedDriverName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      timestamps: timestamps ?? this.timestamps,
      actions: actions ?? this.actions,
      departmentStatus: departmentStatus ?? this.departmentStatus,
      hospitalStatus: hospitalStatus ?? this.hospitalStatus,
      driverStatus: driverStatus ?? this.driverStatus,
    );
  }

  // Helper methods for driver workflow
  bool get isAssigned => driverStatus == 'assigned';
  bool get hasArrived => driverStatus == 'arrived';
  bool get isTransporting => driverStatus == 'transporting';
  bool get isDelivered => driverStatus == 'delivered';
  bool get isDriverCompleted => driverStatus == 'completed';

  // Helper methods for hospital workflow
  bool get isIncoming => hospitalStatus == 'incoming';
  bool get isAdmitted => hospitalStatus == 'admitted';
  bool get isDischarged => hospitalStatus == 'discharged';

  // Helper methods for patient pickup status
  bool get isPatientPickedUp => patientPickupStatus == 'picked_up';
  bool get isPatientTakenBySomeone => patientPickupStatus == 'taken_by_someone';
  bool get isPatientExpired => patientPickupStatus == 'expired';
  
  // Status progression helpers
  bool get canMarkArrived => isAssigned;
  bool get canPickPatient => hasArrived && patientPickupStatus == null;
  bool get canStartTransporting => isPatientPickedUp;
  bool get canMarkDelivered => isTransporting;
  bool get canAdmitPatient => isIncoming;
  bool get canDischargePatient => isAdmitted;

  String get driverStatusLabel {
    switch (driverStatus?.toLowerCase()) {
      case 'assigned':
        return 'Assigned';
      case 'arrived':
        return 'Arrived at Scene';
      case 'transporting':
        return 'Transporting to Hospital';
      case 'delivered':
        return 'Delivered to Hospital';
      case 'completed':
        return 'Completed';
      default:
        return 'Unknown';
    }
  }

  String get hospitalStatusLabel {
    switch (hospitalStatus?.toLowerCase()) {
      case 'incoming':
        return 'Incoming Patient';
      case 'admitted':
        return 'Admitted';
      case 'discharged':
        return 'Discharged';
      default:
        return 'Unknown';
    }
  }

  String get patientPickupStatusLabel {
    switch (patientPickupStatus?.toLowerCase()) {
      case 'picked_up':
        return 'Patient Picked Up';
      case 'taken_by_someone':
        return 'Patient Taken by Someone';
      case 'expired':
        return 'Patient Expired';
      default:
        return 'Not Yet Determined';
    }
  }

  Color get driverStatusColor {
    switch (driverStatus?.toLowerCase()) {
      case 'assigned':
        return Colors.orange;
      case 'arrived':
        return Colors.blue;
      case 'transporting':
        return Colors.purple;
      case 'delivered':
        return Colors.green;
      case 'completed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  Color get hospitalStatusColor {
    switch (hospitalStatus?.toLowerCase()) {
      case 'incoming':
        return Colors.orange;
      case 'admitted':
        return Colors.blue;
      case 'discharged':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  Color get patientPickupStatusColor {
    switch (patientPickupStatus?.toLowerCase()) {
      case 'picked_up':
        return Colors.green;
      case 'taken_by_someone':
        return Colors.orange;
      case 'expired':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  // Get pickup status icon
  IconData get patientPickupStatusIcon {
    switch (patientPickupStatus?.toLowerCase()) {
      case 'picked_up':
        return Icons.check_circle;
      case 'taken_by_someone':
        return Icons.people;
      case 'expired':
        return Icons.warning;
      default:
        return Icons.help;
    }
  }

  // Get patient status summary
  String get patientStatusSummary {
    if (patientPickupStatus != null) {
      return patientPickupStatusLabel;
    }
    
    if (patientStatus != null && patientStatus!['condition'] != null) {
      return patientStatus!['condition'].toString();
    }
    
    return 'No patient status available';
  }
}