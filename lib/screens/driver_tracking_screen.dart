import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/socket_service.dart';
import '../../services/routing_service.dart';

class DriverTrackingScreen extends StatefulWidget {
  final String incidentId;
  final double incidentLat;
  final double incidentLng;

  const DriverTrackingScreen({
    super.key,
    required this.incidentId,
    required this.incidentLat,
    required this.incidentLng,
  });

  @override
  State<DriverTrackingScreen> createState() => _DriverTrackingScreenState();
}

class _DriverTrackingScreenState extends State<DriverTrackingScreen> {
  final MapController _mapController = MapController();
  LatLng? _driverLocation;
  List<LatLng> _routePoints = [];
  Timer? _locationTimer;

  @override
  void initState() {
    super.initState();
    _startLocationStreaming();
    _loadRoute();
  }

  void _startLocationStreaming() {
    // Send location every 3 seconds
    _locationTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      try {
        Position pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        setState(() {
          _driverLocation = LatLng(pos.latitude, pos.longitude);
        });
        // Send to all listening users via socket
        SocketService.sendDriverLocation(
          widget.incidentId,
          pos.latitude,
          pos.longitude,
        );
      } catch (e) {
        print('Location stream error: $e');
      }
    });
  }

  Future<void> _loadRoute() async {
    Position pos = await Geolocator.getCurrentPosition();
    final route = await RoutingService.getRoute(
      pos.latitude, pos.longitude,
      widget.incidentLat, widget.incidentLng,
    );
    setState(() => _routePoints = route);
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Active Case', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.red.shade900,
      ),
      body: _driverLocation == null
          ? const Center(child: CircularProgressIndicator(color: Colors.red))
          : FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                center: _driverLocation!,
                zoom: 15,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                  subdomains: const ['a', 'b', 'c'],
                ),
                // Route line
                if (_routePoints.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        color: Colors.blue,
                        strokeWidth: 4,
                      ),
                    ],
                  ),
                // Markers
                MarkerLayer(
                  markers: [
                    // Driver marker
                    Marker(
                      point: _driverLocation!,
                      width: 40, height: 40,
                      child: const Icon(Icons.local_shipping,
                          color: Colors.green, size: 35),
                    ),
                    // Incident marker
                    Marker(
                      point: LatLng(widget.incidentLat, widget.incidentLng),
                      width: 40, height: 40,
                      child: const Icon(Icons.warning,
                          color: Colors.red, size: 35),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}