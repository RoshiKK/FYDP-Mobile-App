import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/services/driver_service.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

// Theme Constants
const Color primaryRed = Color(0xFFC62828);
const Color primaryRedLight = Color(0xFFFFEBEE);
const Color white = Colors.white;
const Color backgroundGrey = Color(0xFFF5F5F5);
const Color textDark = Color(0xFF212121);
const Color textMedium = Color(0xFF757575);
const Color textLight = Color(0xFF9E9E9E);
const Color borderLight = Color(0xFFEEEEEE);
const Color successGreen = Color(0xFF2E7D32);
const Color warningOrange = Color(0xFFE65100);

class DriverIncidentDetailScreen extends StatefulWidget {
  final Incident incident;
  final LatLng? currentLocation;
   final LatLng? driverLocation; // Changed from currentLocation
  final String? driverAddress; // Added for display
  final Function(Incident, String, {String? hospital}) onStatusUpdate;

  const DriverIncidentDetailScreen({
    super.key,
    required this.incident,
    this.currentLocation,
     this.driverLocation, // Now using stored driver location
    this.driverAddress,
    required this.onStatusUpdate,
  });

  @override
  State<DriverIncidentDetailScreen> createState() => _DriverIncidentDetailScreenState();
}

class _DriverIncidentDetailScreenState extends State<DriverIncidentDetailScreen> {
  late MapController _mapController;
  String? _selectedHospital;
  List<LatLng> _routePoints = [];
  bool _isLoading = false;

 @override
void initState() {
  super.initState();
  _mapController = MapController();
  // Use a microtask to ensure the widget is built before calculating route
  Future.microtask(() {
    if (mounted) {
      _calculateRoute();
    }
  });
}
  void _calculateRoute() {
  if (widget.currentLocation == null) return;

  final start = widget.currentLocation!;
  final end = _getIncidentLocation();

  setState(() {
    _routePoints = [start, end];
  });

  // Fit camera to show both points after the map is built
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_mapController != null) {
      try {
        final bounds = LatLngBounds.fromPoints([start, end]);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.all(50),
          ),
        );
      } catch (e) {
        print('Error fitting camera: $e');
      }
    }
  });
}
  LatLng _getIncidentLocation() {
    final incident = widget.incident;
    if (incident.location != null) {
      if (incident.location.latitude != null && incident.location.longitude != null) {
        return LatLng(incident.location.latitude!, incident.location.longitude!);
      }
      if (incident.location.coordinates != null && incident.location.coordinates!.length >= 2) {
        return LatLng(
          incident.location.coordinates![1],
          incident.location.coordinates![0],
        );
      }
    }
    return const LatLng(24.8607, 67.0011);
  }

  Future<void> _openInMaps() async {
    final dest = _getIncidentLocation();
    final url = 'https://www.google.com/maps/dir/?api=1&origin=${widget.currentLocation?.latitude},${widget.currentLocation?.longitude}&destination=${dest.latitude},${dest.longitude}&travelmode=driving';
    
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  Future<void> _updateStatus(String status) async {
    setState(() => _isLoading = true);

    try {
      String? hospital;
      if (status == 'transporting') {
        hospital = _selectedHospital;
        if (hospital == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please select a hospital')),
          );
          setState(() => _isLoading = false);
          return;
        }
      }

      await DriverService.updateIncidentStatus(
        widget.incident.id,
        status,
        hospital!,
        'Patient in transit',
      );

      widget.onStatusUpdate(widget.incident, status, hospital: hospital);
      
      if (status == 'completed' || status == 'delivered') {
        Navigator.pop(context);
      }

      setState(() => _isLoading = false);
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: primaryRed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: primaryRed,
      statusBarIconBrightness: Brightness.light,
    ));

    return Scaffold(
      backgroundColor: backgroundGrey,
      appBar: AppBar(
        backgroundColor: primaryRed,
        foregroundColor: white,
        elevation: 0,
        title: const Text('Incident Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.navigation_rounded),
            onPressed: _openInMaps,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryRed))
          : CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _buildMapSection()),
                SliverToBoxAdapter(child: _buildIncidentInfo()),
                SliverToBoxAdapter(child: _buildTimeline()),
                SliverToBoxAdapter(child: _buildActionButtons()),
                const SliverToBoxAdapter(child: SizedBox(height: 30)),
              ],
            ),
    );
  }

  Widget _buildMapSection() {
    return Container(
      height: 300,
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            if (widget.currentLocation != null)
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: widget.currentLocation!,
                  initialZoom: 13,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                    subdomains: const ['a', 'b', 'c'],
                    userAgentPackageName: 'com.incident.reporting.app',
                  ),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        color: primaryRed,
                        strokeWidth: 4,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      // Driver marker
                      Marker(
                        point: widget.currentLocation!,
                        width: 50,
                        height: 50,
                        child: Column(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: primaryRed,
                                shape: BoxShape.circle,
                                border: Border.all(color: white, width: 2),
                              ),
                              child: const Icon(Icons.local_hospital_rounded,
                                  color: white, size: 18),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: primaryRed,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'YOU',
                                style: TextStyle(color: white, fontSize: 7, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Incident marker
                      Marker(
                        point: _getIncidentLocation(),
                        width: 50,
                        height: 50,
                        child: Column(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: warningOrange,
                                shape: BoxShape.circle,
                                border: Border.all(color: white, width: 2),
                              ),
                              child: const Icon(Icons.warning_amber_rounded,
                                  color: white, size: 18),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: warningOrange,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'INC',
                                style: TextStyle(color: white, fontSize: 7, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            Positioned(
              bottom: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildDistanceInfo(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDistanceInfo() {
    if (widget.currentLocation == null) return const SizedBox.shrink();

    final dest = _getIncidentLocation();
    final distance = _calculateDistance(
      widget.currentLocation!.latitude,
      widget.currentLocation!.longitude,
      dest.latitude,
      dest.longitude,
    );

    final etaMinutes = (distance / 40) * 60; // 40 km/h average speed

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: primaryRedLight,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.timer_rounded, color: primaryRed, size: 16),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${distance.toStringAsFixed(1)} km',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            Text(
              'ETA: ${etaMinutes.toStringAsFixed(0)} min',
              style: TextStyle(
                color: textLight,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    );
  }

  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371;
    final dLat = (lat2 - lat1) * (3.14159 / 180);
    final dLon = (lon2 - lon1) * (3.14159 / 180);
    final a = 
      sin(dLat / 2) * sin(dLat / 2) +
      cos(lat1 * pi / 180) * cos(lat2 * pi / 180) * 
      sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  Widget _buildIncidentInfo() {
  final incident = widget.incident;

  return Container(
    margin: const EdgeInsets.all(16),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.03),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primaryRedLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _getCategoryIcon(incident.category),
                color: primaryRed,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    incident.category ?? 'Incident',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getPriorityColor(incident.priority).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      (incident.priority ?? 'MEDIUM').toUpperCase(),
                      style: TextStyle(
                        color: _getPriorityColor(incident.priority),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _buildDetailSection(
          'Location',
          incident.location?.address ?? 'Unknown location',
          Icons.location_on_rounded,
        ),
        const SizedBox(height: 12),
        _buildDetailSection(
          'Description',
          incident.description ?? 'No description',
          Icons.description_rounded,
        ),
        // 🔧 FIXED: Handle PatientStatus object properly
        if (incident.patientStatus != null) ...[
          const SizedBox(height: 12),
          _buildDetailSection(
            'Patient Status',
            _getPatientStatusText(incident.patientStatus!),
            Icons.personal_injury_rounded,
          ),
          if (incident.patientStatus!.hospital != null) ...[
            const SizedBox(height: 12),
            _buildDetailSection(
              'Hospital',
              incident.patientStatus!.hospital!,
              Icons.local_hospital_rounded,
            ),
          ],
          if (incident.patientStatus!.condition != null) ...[
            const SizedBox(height: 12),
            _buildDetailSection(
              'Condition',
              incident.patientStatus!.condition!,
              Icons.medical_information_rounded,
            ),
          ],
          if (incident.patientStatus!.doctor != null) ...[
            const SizedBox(height: 12),
            _buildDetailSection(
              'Doctor',
              incident.patientStatus!.doctor!,
              Icons.person_rounded,
            ),
          ],
          if (incident.patientStatus!.bedNumber != null) ...[
            const SizedBox(height: 12),
            _buildDetailSection(
              'Bed Number',
              incident.patientStatus!.bedNumber!,
              Icons.bed_rounded,
            ),
          ],
        ],
      ],
    ),
  );
}

// 🔧 Add this helper method
String _getPatientStatusText(PatientStatus status) {
  if (status.condition != null && status.condition!.isNotEmpty) {
    return status.condition!;
  }
  if (status.hospital != null && status.hospital!.isNotEmpty) {
    return 'Being transported to ${status.hospital}';
  }
  return 'Status information available';
}
  Widget _buildDetailSection(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: backgroundGrey,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: textMedium),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: textLight,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: textDark,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTimeline() {
  final status = widget.incident.driverStatus ?? 'assigned';
  
  return Container(
    margin: const EdgeInsets.all(16),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.03),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'JOURNEY TIMELINE',
          style: TextStyle(
            color: textLight,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 16),
        _buildTimelineItem(
          'Assigned',
          _formatDateTime(widget.incident.createdAt),
          true,
          isFirst: true,
        ),
        _buildTimelineItem(
          'En Route',
          _getStatusTime(status, 'assigned'),
          status != 'assigned',
        ),
        _buildTimelineItem(
          'Arrived at Scene',
          _getStatusTime(status, 'arrived'),
          status == 'arrived' || status == 'transporting' || status == 'delivered' || status == 'completed',
        ),
        _buildTimelineItem(
          'Patient Picked Up',
          _getStatusTime(status, 'transporting'),
          status == 'transporting' || status == 'delivered' || status == 'completed',
        ),
        _buildTimelineItem(
          'Delivered to Hospital',
          _getStatusTime(status, 'delivered'),
          status == 'delivered' || status == 'completed',
        ),
        _buildTimelineItem(
          'Completed',
          _getStatusTime(status, 'completed'),
          status == 'completed',
          isLast: true,
        ),
      ],
    ),
  );
}

// 🔧 Add this helper method
String _getStatusTime(String currentStatus, String targetStatus) {
  if (currentStatus == targetStatus || 
      (targetStatus == 'assigned' && currentStatus != 'assigned') ||
      (targetStatus == 'arrived' && (currentStatus == 'arrived' || currentStatus == 'transporting' || currentStatus == 'delivered' || currentStatus == 'completed')) ||
      (targetStatus == 'transporting' && (currentStatus == 'transporting' || currentStatus == 'delivered' || currentStatus == 'completed')) ||
      (targetStatus == 'delivered' && (currentStatus == 'delivered' || currentStatus == 'completed')) ||
      (targetStatus == 'completed' && currentStatus == 'completed')) {
    return 'Completed';
  }
  return 'Pending';
}
  Widget _buildTimelineItem(String title, String time, bool isCompleted, {
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            if (!isFirst)
              Container(
                width: 2,
                height: 20,
                color: isCompleted ? primaryRed : borderLight,
              ),
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: isCompleted ? primaryRed : borderLight,
                shape: BoxShape.circle,
                border: isCompleted ? null : Border.all(color: textLight),
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 40,
                color: isCompleted ? primaryRed : borderLight,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: isFirst ? 0 : 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isCompleted ? textDark : textLight,
                    fontSize: 13,
                    fontWeight: isCompleted ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
                Text(
                  time,
                  style: TextStyle(
                    color: isCompleted ? textMedium : textLight,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    final status = widget.incident.driverStatus;

    return Container(
      margin: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (status == 'assigned')
            _buildActionButton(
              'Mark as Arrived',
              Icons.location_on_rounded,
              warningOrange,
              () => _updateStatus('arrived'),
            ),
          if (status == 'arrived')
            Column(
              children: [
                _buildHospitalSelector(),
                const SizedBox(height: 12),
                _buildActionButton(
                  'Start Transport',
                  Icons.local_shipping_rounded,
                  Colors.blue,
                  () => _updateStatus('transporting'),
                ),
              ],
            ),
          if (status == 'transporting')
            _buildActionButton(
              'Delivered to Hospital',
              Icons.medical_services_rounded,
              successGreen,
              () => _updateStatus('delivered'),
            ),
          if (status == 'delivered')
            _buildActionButton(
              'Complete Mission',
              Icons.check_circle_rounded,
              Colors.purple,
              () => _updateStatus('completed'),
            ),
        ],
      ),
    );
  }

  Widget _buildActionButton(String label, IconData icon, Color color, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildHospitalSelector() {
    final hospitals = [
      'Jinnah Hospital',
      'Aga Khan Hospital',
      'Civil Hospital',
      'Indus Hospital',
      'South City Hospital',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderLight),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedHospital,
          isExpanded: true,
          hint: const Text('Select Hospital'),
          icon: const Icon(Icons.arrow_drop_down),
          items: hospitals.map((hospital) {
            return DropdownMenuItem(
              value: hospital,
              child: Text(hospital),
            );
          }).toList(),
          onChanged: (value) => setState(() => _selectedHospital = value),
        ),
      ),
    );
  }

  IconData _getCategoryIcon(String? category) {
    switch (category?.toLowerCase()) {
      case 'accident':
        return Icons.car_crash_rounded;
      case 'fire':
        return Icons.fire_truck_rounded;
      case 'medical':
        return Icons.medical_services_rounded;
      default:
        return Icons.warning_amber_rounded;
    }
  }

  Color _getPriorityColor(String? priority) {
    switch (priority?.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return primaryRed;
      case 'high':
        return warningOrange;
      case 'medium':
        return Colors.blue;
      default:
        return textMedium;
    }
  }

  String _formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return 'Unknown';
    return DateFormat('MMM d, h:mm a').format(dateTime);
  }
}