import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RoutingService {
  // Free OSRM routing - no API key needed
  static const String _osrmBase = 'http://router.project-osrm.org/route/v1/driving';

  static Future<List<LatLng>> getRoute(
    double startLat, double startLng,
    double endLat, double endLng,
  ) async {
    try {
      final url = '$_osrmBase/$startLng,$startLat;$endLng,$endLat'
          '?overview=full&geometries=geojson';

      final response = await http.get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final coords = data['routes'][0]['geometry']['coordinates'] as List;

        return coords.map((coord) =>
          LatLng(coord[1].toDouble(), coord[0].toDouble())
        ).toList();
      }
    } catch (e) {
      print('Routing error: $e');
    }
    return [];
  }
}