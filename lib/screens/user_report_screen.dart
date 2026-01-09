import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:io';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class EnhancedIncidentScreen extends StatefulWidget {
  const EnhancedIncidentScreen({super.key});

  @override
  State<EnhancedIncidentScreen> createState() => _EnhancedIncidentScreenState();
}

class _EnhancedIncidentScreenState extends State<EnhancedIncidentScreen> 
    with TickerProviderStateMixin {
  // Color constants
  static const Color red700 = Color(0xFFD32F2F);
  static const Color red900 = Color(0xFFB71C1C);
  static const Color blue300 = Color(0xFF64B5F6);
  static const Color blue700 = Color(0xFF1976D2);
  static const Color blue900 = Color(0xFF0D47A1);
  static const Color orange700 = Color(0xFFF57C00);
  static const Color orange900 = Color(0xFFE65100);
  static const Color purple300 = Color(0xFFBA68C8);
  static const Color grey700 = Color(0xFF616161);
  static const Color grey900 = Color(0xFF212121);
  
  final ImagePicker _picker = ImagePicker();
  List<File> _images = [];
  String _location = "Getting location...";
  String _exactAddress = "Fetching address...";
  double? _latitude;
  double? _longitude;
  bool _isLoading = false;
  bool _showOptionalFields = false;
  LatLng? _currentLocation;
  late MapController _mapController;
  bool _isGettingLocation = false;
  
  // Optional fields
  final TextEditingController _descriptionController = TextEditingController();
  String _selectedCategory = "Accident";
  String _selectedPriority = "High";
  
  // Animation controllers
  late AnimationController _slideController;
  late AnimationController _pulseController;

  final List<String> _categories = ["Accident"];
  final List<String> _priorities = ["Low", "Medium", "High", "Urgent"];

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
    
    // Get location after a small delay to ensure widgets are built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _getLocation();
    });
  }

  @override
  void dispose() {
    _slideController.dispose();
    _pulseController.dispose();
    _descriptionController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _getLocation() async {
    if (_isGettingLocation) return;
    
    setState(() {
      _isGettingLocation = true;
      _location = 'Getting your location...';
      _exactAddress = 'Fetching exact address...';
    });

    try {
      // First check location services
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _location = 'Location services disabled';
          _exactAddress = 'Enable location services in settings';
          _isGettingLocation = false;
        });
        return;
      }

      // Check and request permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _location = 'Location permission denied';
            _exactAddress = 'Please grant location permission';
            _isGettingLocation = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _location = 'Location permission permanently denied';
          _exactAddress = 'Enable in app settings';
          _isGettingLocation = false;
        });
        return;
      }

      // Get current position with timeout
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 30));

      // Get address from coordinates
      List<Placemark> placemarks = [];
      try {
        placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        ).timeout(const Duration(seconds: 10));
      } catch (e) {
        print('Error getting placemarks: $e');
      }

      String exactAddress = 'Lat: ${position.latitude.toStringAsFixed(6)}, Lng: ${position.longitude.toStringAsFixed(6)}';
      if (placemarks.isNotEmpty) {
        exactAddress = _formatAddress(placemarks.first);
      }

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _currentLocation = LatLng(position.latitude, position.longitude);
        _location = '${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}';
        _exactAddress = exactAddress;
        _isGettingLocation = false;
      });

      // Center map on current location after a small delay
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_currentLocation != null && mounted) {
          _mapController.move(_currentLocation!, 16.0);
        }
      });

    } on TimeoutException {
      setState(() {
        _location = 'Location timeout';
        _exactAddress = 'Please try refreshing';
        _isGettingLocation = false;
      });
    } catch (e) {
      print('Location error: $e');
      setState(() {
        _location = 'Error getting location';
        _exactAddress = 'Tap refresh to try again';
        _isGettingLocation = false;
      });
    }
  }

  String _formatAddress(Placemark placemark) {
    List<String> parts = [];
    
    // Add street information
    if (placemark.street != null && placemark.street!.isNotEmpty) {
      parts.add(placemark.street!);
    }
    
    // Add locality/subLocality
    if (placemark.subLocality != null && placemark.subLocality!.isNotEmpty) {
      parts.add(placemark.subLocality!);
    } else if (placemark.locality != null && placemark.locality!.isNotEmpty) {
      parts.add(placemark.locality!);
    }
    
    // Add administrative area
    if (placemark.administrativeArea != null && placemark.administrativeArea!.isNotEmpty) {
      parts.add(placemark.administrativeArea!);
    }
    
    // Add country
    if (placemark.country != null && placemark.country!.isNotEmpty) {
      parts.add(placemark.country!);
    }
    
    // If no address parts were found, use coordinates
    if (parts.isEmpty) {
      return 'Lat: ${_latitude?.toStringAsFixed(6) ?? '?'}, Lng: ${_longitude?.toStringAsFixed(6) ?? '?'}';
    }
    
    return parts.join(', ');
  }

  Future<void> _takePhoto() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (photo != null) {
        setState(() {
          _images.add(File(photo.path));
        });
      }
    } catch (e) {
      _showErrorSnackBar('Camera error: $e');
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final List<XFile> photos = await _picker.pickMultiImage(
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (photos.isNotEmpty) {
        setState(() {
          _images.addAll(photos.map((file) => File(file.path)));
        });
      }
    } catch (e) {
      _showErrorSnackBar('Gallery error: $e');
    }
  }

  void _removeImage(int index) {
    setState(() {
      _images.removeAt(index);
    });
  }

  void _toggleOptionalFields() {
    setState(() {
      _showOptionalFields = !_showOptionalFields;
    });
    if (_showOptionalFields) {
      _slideController.forward();
    } else {
      _slideController.reverse();
    }
  }

  Future<void> _openInMaps() async {
    if (_latitude == null || _longitude == null) return;
    
    final url = 'https://www.google.com/maps/search/?api=1&query=$_latitude,$_longitude';
    
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else {
      _showErrorSnackBar('Could not open maps');
    }
  }

  Future<void> _submitReport() async {
    if (_images.isEmpty) {
      _showErrorSnackBar('Please capture at least one photo');
      return;
    }

    if (_latitude == null || _longitude == null) {
      _showErrorSnackBar('Please wait for location to be fetched');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final incidentData = {
        'description': _descriptionController.text.isNotEmpty 
            ? _descriptionController.text 
            : 'Incident reported with photo evidence',
        'category': _selectedCategory,
        'priority': _selectedPriority.toLowerCase(),
        'location': {
          'type': 'Point',
          'coordinates': [_longitude, _latitude],
          'address': _exactAddress,
        },
      };

      final result = await IncidentService.createIncidentWithPhotos(
        incidentData,
        _images,
      );

      setState(() => _isLoading = false);

      if (result['success']) {
        _showSuccessDialog();
      } else {
        _showErrorSnackBar('Failed to submit: ${result['error']}');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorSnackBar('Error: $e');
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.black87,
        title: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 24),
            const SizedBox(width: 8),
            Text(
              'Report Submitted!',
              style: TextStyle(
                color: Colors.green,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, size: 60, color: Colors.green),
            const SizedBox(height: 16),
            Text(
              'Your incident report has been successfully submitted and is under review.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _resetForm();
            },
            child: Text('OK', style: TextStyle(color: Colors.green)),
          ),
        ],
      ),
    );
  }

  void _resetForm() {
    setState(() {
      _images.clear();
      _descriptionController.clear();
      _selectedCategory = "Accident";
      _selectedPriority = "High";
      _showOptionalFields = false;
      _isLoading = false;
    });
    
    _getLocation();
  }

  Widget _buildGlassContainer({required Widget child, Color borderColor = Colors.white30}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: const ColorFilter.mode(Colors.transparent, BlendMode.srcOver),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverAppBar(
                expandedHeight: 200,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.red.shade900, 
                          Colors.black
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Opacity(
                            opacity: 0.1,
                            child: Image.asset(
                              'assets/images/pattern.png',
                              fit: BoxFit.cover,
                              color: Colors.red,
                              colorBlendMode: BlendMode.srcIn,
                            ),
                          ),
                        ),
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.warning_amber, size: 50, color: Colors.white),
                              const SizedBox(height: 16),
                              Text(
                                'REPORT INCIDENT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                pinned: true,
                backgroundColor: Colors.transparent,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () {
                    NavigationService.navigateWithReplacement(RouteNames.roleSelection);
                  },
                ),
              ),
            ];
          },
          body: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildPhotoSection(),
                const SizedBox(height: 16),
                _buildLocationSection(),
                const SizedBox(height: 16),
                _buildMapSection(),
                const SizedBox(height: 12),
                _buildMapControls(),
                const SizedBox(height: 16),
                _buildOptionalFieldsToggle(),
                const SizedBox(height: 12),
                if (_showOptionalFields) _buildOptionalFields(),
                const SizedBox(height: 24),
                _buildSubmitButton(),
                const SizedBox(height: 30), // Extra bottom padding
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection() {
    return _buildGlassContainer(
      borderColor: Colors.red,
      child: Container(
        height: 180,
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: _images.isEmpty
            ? _buildEmptyPhotoState()
            : _buildPhotoGrid(),
      ),
    );
  }

  Widget _buildEmptyPhotoState() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.camera_alt, size: 40, color: Colors.white54),
        const SizedBox(height: 12),
        Text(
          'Add Photos for Evidence',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildPhotoActionButton(
              Icons.camera_alt,
              'Camera',
              _takePhoto,
            ),
            const SizedBox(width: 12),
            _buildPhotoActionButton(
              Icons.photo_library,
              'Gallery',
              _pickFromGallery,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPhotoGrid() {
    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
            ),
            itemCount: _images.length,
            itemBuilder: (context, index) {
              return Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      image: DecorationImage(
                        image: FileImage(_images[index]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => _removeImage(index),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.close, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildPhotoActionButton(
                Icons.add_a_photo,
                'Add More',
                _takePhoto,
                isSmall: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoActionButton(IconData icon, String label, VoidCallback onTap, {bool isSmall = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isSmall ? 12 : 16,
          vertical: isSmall ? 6 : 8,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              red700,
              red900,
            ],
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: isSmall ? 14 : 18, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: isSmall ? 11 : 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationSection() {
    return _buildGlassContainer(
      borderColor: Colors.blue,
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_on, size: 20, color: blue300),
                const SizedBox(width: 8),
                Text(
                  'Location Details',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildLocationInfo(
              'Exact Address',
              _exactAddress,
              Icons.place,
            ),
            const SizedBox(height: 10),
            _buildLocationInfo(
              'Coordinates',
              _location,
              Icons.gps_fixed,
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildLocationActionButton(
                  Icons.refresh,
                  'Refresh',
                  _getLocation,
                  Colors.blue,
                ),
                _buildLocationActionButton(
                  Icons.map_outlined,
                  'Open Maps',
                  _openInMaps,
                  Colors.orange,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationActionButton(IconData icon, String label, VoidCallback onTap, Color color) {
    Color colorDark;
    Color colorDarker;
    
    if (color == Colors.blue) {
      colorDark = blue700;
      colorDarker = blue900;
    } else if (color == Colors.orange) {
      colorDark = orange700;
      colorDarker = orange900;
    } else {
      colorDark = color;
      colorDarker = color;
    }
    
    return GestureDetector(
      onTap: _isGettingLocation ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _isGettingLocation 
                ? [Colors.grey, Colors.grey.shade700]
                : [colorDark, colorDarker],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isGettingLocation && color == Colors.blue)
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: Colors.white, 
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationInfo(String title, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: blue300),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMapSection() {
    return _buildGlassContainer(
      borderColor: Colors.green,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: 200, // Reduced to prevent overflow
        ),
        width: double.infinity,
        child: Stack(
          children: [
            // Map Background
            Positioned.fill(
              child: _currentLocation == null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: Colors.green),
                          const SizedBox(height: 12),
                          Text(
                            'Loading map...',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    )
                  : FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        center: _currentLocation!,
                        zoom: 16.0,
                        interactiveFlags: InteractiveFlag.all,
                        maxZoom: 19.0,
                        minZoom: 3.0,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                          subdomains: const ['a', 'b', 'c'],
                          userAgentPackageName: 'com.incident.reporting.app',
                          maxZoom: 19,
                          backgroundColor: Colors.black,
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _currentLocation!,
                              width: 60,
                              height: 60,
                              child: Container(
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.location_pin,
                                      color: Colors.red,
                                      size: 35,
                                    ),
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.2),
                                            blurRadius: 4,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        'Incident',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
            // Map overlay for loading indicator
            if (_currentLocation == null)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withOpacity(0.5),
                  child: Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.green),
                      strokeWidth: 2.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapControls() {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        _buildMapControlButton(
          Icons.zoom_in,
          'Zoom In',
          () => _mapController.move(_mapController.center, _mapController.zoom + 1),
          Colors.green,
        ),
        _buildMapControlButton(
          Icons.zoom_out,
          'Zoom Out',
          () => _mapController.move(_mapController.center, _mapController.zoom - 1),
          Colors.green,
        ),
        _buildMapControlButton(
          Icons.my_location,
          'My Location',
          () {
            if (_currentLocation != null) {
              _mapController.move(_currentLocation!, 16.0);
            }
          },
          Colors.blue,
        ),
        _buildMapControlButton(
          Icons.fullscreen,
          'Full View',
          () => _openInMaps(),
          Colors.orange,
        ),
      ],
    );
  }

  Widget _buildMapControlButton(IconData icon, String label, VoidCallback onPressed, Color color) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.2),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.4)),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.2),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionalFieldsToggle() {
    return GestureDetector(
      onTap: _toggleOptionalFields,
      child: _buildGlassContainer(
        borderColor: Colors.purple,
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.tune,
                    size: 20,
                    color: purple300,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Additional Details',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              AnimatedRotation(
                turns: _showOptionalFields ? 0.5 : 0,
                duration: const Duration(milliseconds: 300),
                child: Icon(
                  Icons.arrow_drop_down,
                  color: purple300,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionalFields() {
    return SizeTransition(
      sizeFactor: _slideController,
      child: Column(
        children: [
          const SizedBox(height: 12),
          _buildGlassContainer(
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Incident Description (Optional)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _descriptionController,
                    maxLines: 3,
                    style: TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Describe the accident...',
                      hintStyle: TextStyle(color: Colors.white54, fontSize: 13),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.white30),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.white30),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.white),
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildDropdownField(
            'Priority',
            _selectedPriority,
            _priorities,
            (value) => setState(() => _selectedPriority = value!),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownField(
    String label,
    String value,
    List<String> items,
    Function(String?) onChanged,
  ) {
    return _buildGlassContainer(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white30),
              ),
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                dropdownColor: Colors.black87,
                style: TextStyle(color: Colors.white, fontSize: 13),
                underline: const SizedBox(),
                items: items.map((String item) {
                  return DropdownMenuItem<String>(
                    value: item,
                    child: Text(item),
                  );
                }).toList(),
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Transform.scale(
          scale: 1.0 + 0.03 * _pulseController.value,
          child: child,
        );
      },
      child: GestureDetector(
        onTap: _isLoading ? null : _submitReport,
        child: Container(
          width: double.infinity,
          height: 56,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: _isLoading 
                  ? [grey700, grey900]
                  : [red700, red900],
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.red.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            children: [
              if (!_isLoading)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        colors: [
                          Colors.red.withOpacity(0.3),
                          Colors.red.withOpacity(0.1),
                        ],
                      ),
                    ),
                  ).animate(onPlay: (controller) => controller.repeat())
                   .shimmer(duration: 2000.ms),
                ),
              
              Center(
                child: _isLoading
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.send, size: 22, color: Colors.white),
                          const SizedBox(width: 10),
                          Text(
                            'SUBMIT REPORT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}