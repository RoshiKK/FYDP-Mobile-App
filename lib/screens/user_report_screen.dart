import 'dart:async';
import 'package:flutter/material.dart';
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

class _EnhancedIncidentScreenState extends State<EnhancedIncidentScreen> {
  // ─── Theme Constants (Unified Red & White) ────────────────────────────────
  static const Color primaryRed = Color(0xFFC62828);
  static const Color primaryRedLight = Color(0xFFFFEBEE);
  static const Color primaryRedExtraLight = Color(0xFFFFF5F5);
  static const Color white = Colors.white;
  static const Color backgroundGrey = Color(0xFFF5F5F5);
  static const Color textDark = Color(0xFF212121);
  static const Color textMedium = Color(0xFF757575);
  static const Color textLight = Color(0xFF9E9E9E);
  static const Color borderLight = Color(0xFFEEEEEE);
  static const Color successGreen = Color(0xFF2E7D32);

  // ─── State Variables ──────────────────────────────────────────────────────
  final ImagePicker _picker = ImagePicker();
  List<File> _images = [];
  String _location = 'Getting location...';
  String _exactAddress = 'Fetching address...';
  double? _latitude;
  double? _longitude;
  bool _isLoading = false;
  bool _isGettingLocation = false;
  LatLng? _currentLocation;
  late MapController _mapController;
  int _currentStep = 1; // 1: Details, 2: Location & Media, 3: Review

  final TextEditingController _descriptionController = TextEditingController();
  String _selectedPriority = 'High';
  String _selectedCategory = 'Accident';
  bool _termsAccepted = false;

  final List<String> _categories = [
    'Medical Emergency',
    'Fire',
    'Accident',
    'Crime',
    'Other'
  ];
  final List<String> _priorities = ['Low', 'Medium', 'High', 'Urgent'];

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _getLocation());
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  // ─── Location Methods ─────────────────────────────────────────────────────
  Future<void> _getLocation() async {
    if (_isGettingLocation) return;
    
    setState(() {
      _isGettingLocation = true;
      _location = 'Getting your location...';
      _exactAddress = 'Fetching exact address...';
    });

    try {
      bool enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        _setLocationError('Location services disabled', 'Enable in settings');
        return;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) {
          _setLocationError('Permission denied', 'Grant location permission');
          return;
        }
      }

      if (perm == LocationPermission.deniedForever) {
        _setLocationError('Permission permanently denied', 'Enable in app settings');
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 30));

      List<Placemark> placemarks = [];
      try {
        placemarks = await placemarkFromCoordinates(
          pos.latitude, 
          pos.longitude
        ).timeout(const Duration(seconds: 10));
      } catch (_) {}

      String addr = _formatAddress(placemarks.isNotEmpty ? placemarks.first : null);
      
      setState(() {
        _latitude = pos.latitude;
        _longitude = pos.longitude;
        _currentLocation = LatLng(pos.latitude, pos.longitude);
        _location = '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}';
        _exactAddress = addr;
        _isGettingLocation = false;
      });

      if (_currentLocation != null && mounted) {
        _mapController.move(_currentLocation!, 16.0);
      }
    } on TimeoutException {
      _setLocationError('Location timeout', 'Tap refresh to try again');
    } catch (e) {
      _setLocationError('Error getting location', 'Tap refresh to try again');
    }
  }

  void _setLocationError(String loc, String addr) {
    if (mounted) {
      setState(() {
        _location = loc;
        _exactAddress = addr;
        _isGettingLocation = false;
      });
    }
  }

  String _formatAddress(Placemark? p) {
    if (p == null) {
      return _latitude != null && _longitude != null
          ? 'Lat: ${_latitude!.toStringAsFixed(6)}, Lng: ${_longitude!.toStringAsFixed(6)}'
          : 'Location unavailable';
    }
    
    final parts = [
      if (p.street?.isNotEmpty == true) p.street!,
      if (p.subLocality?.isNotEmpty == true) p.subLocality!,
      if (p.locality?.isNotEmpty == true) p.locality!,
      if (p.administrativeArea?.isNotEmpty == true) p.administrativeArea!,
      if (p.country?.isNotEmpty == true) p.country!,
    ];
    return parts.isNotEmpty ? parts.join(', ') : 'Address unavailable';
  }

  // ─── Photo Methods ────────────────────────────────────────────────────────
  Future<void> _takePhoto() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (photo != null) {
        setState(() => _images.add(File(photo.path)));
      }
    } catch (e) {
      _showSnackBar('Camera error: $e');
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
        setState(() => _images.addAll(photos.map((f) => File(f.path))));
      }
    } catch (e) {
      _showSnackBar('Gallery error: $e');
    }
  }

  void _removeImage(int index) {
    setState(() => _images.removeAt(index));
  }

  // ─── Map Methods ──────────────────────────────────────────────────────────
  Future<void> _openInMaps() async {
    if (_latitude == null) return;
    final url = 'https://www.google.com/maps/search/?api=1&query=$_latitude,$_longitude';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else {
      _showSnackBar('Could not open maps');
    }
  }

  // ─── Navigation Methods ───────────────────────────────────────────────────
  void _nextStep() {
    if (_currentStep == 1 && !_validateStep1()) return;
    if (_currentStep == 2 && !_validateStep2()) return;
    
    setState(() {
      if (_currentStep < 3) {
        _currentStep++;
      }
    });
  }

  void _previousStep() {
    setState(() {
      if (_currentStep > 1) {
        _currentStep--;
      }
    });
  }

  bool _validateStep1() {
  if (_selectedCategory.isEmpty) {
    _showSnackBar('Please select a category');
    return false;
  }
  // Description is now optional - removed validation
  return true;
}

  bool _validateStep2() {
    if (_images.isEmpty) {
      _showSnackBar('Please capture at least one photo');
      return false;
    }
    if (_latitude == null || _longitude == null) {
      _showSnackBar('Please wait for location to be fetched');
      return false;
    }
    return true;
  }

  // ─── Submit Method ────────────────────────────────────────────────────────
  Future<void> _submitReport() async {
    if (!_termsAccepted) {
      _showSnackBar('Please accept the terms and conditions');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final data = {
        'description': _descriptionController.text,
        'category': _selectedCategory,
        'priority': _selectedPriority.toLowerCase(),
        'location': {
          'type': 'Point',
          'coordinates': [_longitude, _latitude],
          'address': _exactAddress,
        },
      };

      final result = await IncidentService.createIncidentWithPhotos(data, _images);
      
      setState(() => _isLoading = false);

      if (result['success']) {
        _showSuccessDialog();
      } else {
        _showSnackBar('Failed: ${result['error']}');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showSnackBar('Error: $e');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: primaryRed,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        surfaceTintColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: successGreen.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: successGreen,
                size: 48,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Report Submitted Successfully!',
              style: TextStyle(
                color: textDark,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Your incident report has been submitted and is under review. You can track its progress on the dashboard.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textMedium,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _resetForm();
                      NavigationService.navigateWithReplacement(
                        RouteNames.citizenDashboard,
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primaryRed,
                      side: const BorderSide(color: primaryRed),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Go to Dashboard',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _resetForm() {
    setState(() {
      _images.clear();
      _descriptionController.clear();
      _selectedCategory = 'Accident';
      _selectedPriority = 'High';
      _termsAccepted = false;
      _currentStep = 1;
      _isLoading = false;
    });
    _getLocation();
  }

  void _showCancelDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: white,
        surfaceTintColor: white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Cancel Report?',
          style: TextStyle(color: textDark, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'All entered information will be lost. Are you sure?',
          style: TextStyle(color: textMedium),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Continue Editing',
              style: TextStyle(color: textMedium),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryRed,
              foregroundColor: white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }

  // ─── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundGrey,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildProgressIndicator(),
          Expanded(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  if (_currentStep == 1) _buildStep1Details(),
                  if (_currentStep == 2) _buildStep2LocationMedia(),
                  if (_currentStep == 3) _buildStep3Review(),
                  const SizedBox(height: 20),
                  _buildNavigationButtons(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── App Bar ───────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: primaryRed,
      foregroundColor: white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: _showCancelDialog,
      ),
      title: const Text(
        'Report Incident',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      centerTitle: true,
    );
  }

  // ─── Progress Indicator ────────────────────────────────────────────────────
  Widget _buildProgressIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      color: white,
      child: Row(
        children: [
          _buildStepIndicator(1, 'Details'),
          Expanded(child: _buildProgressLine(1)),
          _buildStepIndicator(2, 'Location'),
          Expanded(child: _buildProgressLine(2)),
          _buildStepIndicator(3, 'Review'),
        ],
      ),
    );
  }

  Widget _buildStepIndicator(int step, String label) {
    final isCompleted = _currentStep > step;
    final isCurrent = _currentStep == step;
    
    return Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isCompleted || isCurrent ? primaryRed : backgroundGrey,
            shape: BoxShape.circle,
            border: Border.all(
              color: isCompleted || isCurrent ? primaryRed : borderLight,
              width: 2,
            ),
          ),
          child: Center(
            child: isCompleted
                ? const Icon(Icons.check_rounded, color: white, size: 16)
                : Text(
                    step.toString(),
                    style: TextStyle(
                      color: isCurrent ? white : textLight,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: isCurrent ? primaryRed : textLight,
            fontSize: 10,
            fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressLine(int step) {
    final isActive = _currentStep > step;
    return Container(
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isActive ? primaryRed : borderLight,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  // ─── Step 1: Incident Details ─────────────────────────────────────────────
  Widget _buildStep1Details() {
    return Column(
      children: [
        _buildSectionCard(
          title: 'Incident Category',
          icon: Icons.category_rounded,
          child: Column(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _categories.map((category) {
                  final isSelected = _selectedCategory == category;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedCategory = category),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? primaryRed : white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected ? primaryRed : borderLight,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        category,
                        style: TextStyle(
                          color: isSelected ? white : textDark,
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildSectionCard(
          title: 'Priority Level',
          icon: Icons.priority_high_rounded,
          child: Column(
            children: [
              Row(
                children: _priorities.map((priority) {
                  final isSelected = _selectedPriority == priority;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedPriority = priority),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected ? primaryRed : white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? primaryRed : borderLight,
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              priority == 'Urgent'
                                  ? Icons.warning_rounded
                                  : Icons.circle_rounded,
                              color: isSelected ? white : 
                                     priority == 'Urgent' ? primaryRed : textLight,
                              size: 16,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              priority,
                              style: TextStyle(
                                color: isSelected ? white : textDark,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
_buildSectionCard(
  title: 'Description (Optional)',
  icon: Icons.description_rounded,
  child: Column(
    children: [
      TextField(
        controller: _descriptionController,
        maxLines: 5,
        maxLength: 500, // Optional character limit
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Describe what happened (optional)',
          hintStyle: TextStyle(color: textLight, fontSize: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: backgroundGrey,
          contentPadding: const EdgeInsets.all(16),
          counterStyle: TextStyle(color: textLight, fontSize: 10),
        ),
      ),
    ],
  ),
),
      ],
    );
  }

  // ─── Step 2: Location & Media ─────────────────────────────────────────────
  Widget _buildStep2LocationMedia() {
    return Column(
      children: [
        _buildSectionCard(
          title: 'Photo Evidence',
          icon: Icons.camera_alt_rounded,
          child: Column(
            children: [
              if (_images.isEmpty) ...[
                Container(
                  height: 120,
                  decoration: BoxDecoration(
                    color: backgroundGrey,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderLight, style: BorderStyle.solid),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_rounded, size: 40, color: textLight),
                      const SizedBox(height: 8),
                      Text(
                        'Tap to add photos',
                        style: TextStyle(color: textLight, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _images.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, index) => Stack(
                      children: [
                        Container(
                          width: 100,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            image: DecorationImage(
                              image: FileImage(_images[index]),
                              fit: BoxFit.cover,
                            ),
                            border: Border.all(color: borderLight),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => _removeImage(index),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: primaryRed,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: white,
                                size: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      icon: Icons.camera_alt_rounded,
                      label: 'Camera',
                      onTap: _takePhoto,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildActionButton(
                      icon: Icons.photo_library_rounded,
                      label: 'Gallery',
                      onTap: _pickFromGallery,
                      outlined: true,
                    ),
                  ),
                ],
              ),
              if (_images.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '${_images.length}/5 photos added',
                  style: TextStyle(color: textLight, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildSectionCard(
          title: 'Location',
          icon: Icons.location_on_rounded,
          child: Column(
            children: [
              Container(
                height: 180,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderLight),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _currentLocation == null
                      ? Container(
                          color: backgroundGrey,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const CircularProgressIndicator(
                                  color: primaryRed,
                                  strokeWidth: 2,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Loading map...',
                                  style: TextStyle(color: textLight, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        )
                      : FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            center: _currentLocation!,
                            zoom: 16.0,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                              subdomains: const ['a', 'b', 'c'],
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: _currentLocation!,
                                  width: 40,
                                  height: 40,
                                  child: const Icon(
                                    Icons.location_pin,
                                    color: primaryRed,
                                    size: 40,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: backgroundGrey,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.my_location_rounded, color: primaryRed, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _exactAddress,
                            style: const TextStyle(
                              color: textDark,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _location,
                            style: TextStyle(
                              color: textLight,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.refresh_rounded,
                        color: _isGettingLocation ? textLight : primaryRed,
                        size: 20,
                      ),
                      onPressed: _isGettingLocation ? null : _getLocation,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      icon: Icons.map_rounded,
                      label: 'Open in Maps',
                      onTap: _openInMaps,
                      outlined: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── Step 3: Review & Submit ──────────────────────────────────────────────
  Widget _buildStep3Review() {
    return Column(
      children: [
        _buildSectionCard(
          title: 'Review Information',
          icon: Icons.receipt_rounded,
          child: Column(
            children: [
              _buildReviewItem(
                'Category',
                _selectedCategory,
                Icons.category_rounded,
              ),
              const Divider(height: 16, color: borderLight),
              _buildReviewItem(
                'Priority',
                _selectedPriority,
                Icons.priority_high_rounded,
              ),
              const Divider(height: 16, color: borderLight),
              _buildReviewItem(
                'Description',
                _descriptionController.text.length > 30
                    ? '${_descriptionController.text.substring(0, 30)}...'
                    : _descriptionController.text,
                Icons.description_rounded,
              ),
              const Divider(height: 16, color: borderLight),
              _buildReviewItem(
                'Photos',
                '${_images.length} photo(s)',
                Icons.camera_alt_rounded,
              ),
              const Divider(height: 16, color: borderLight),
              _buildReviewItem(
                'Location',
                _exactAddress.length > 40
                    ? '${_exactAddress.substring(0, 40)}...'
                    : _exactAddress,
                Icons.location_on_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildSectionCard(
          title: 'Terms & Conditions',
          icon: Icons.description_rounded,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: backgroundGrey,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'I confirm that the information provided is accurate to the best of my knowledge. I understand that providing false information may have legal consequences.',
                  style: TextStyle(color: textMedium, fontSize: 12, height: 1.5),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Checkbox(
                    value: _termsAccepted,
                    onChanged: (value) {
                      setState(() => _termsAccepted = value ?? false);
                    },
                    activeColor: primaryRed,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _termsAccepted = !_termsAccepted);
                      },
                      child: const Text(
                        'I accept the terms and conditions',
                        style: TextStyle(
                          color: textDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── Section Card Widget ───────────────────────────────────────────────────
  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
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
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: primaryRedLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: primaryRed, size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  color: textDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  // ─── Action Button ────────────────────────────────────────────────────────
  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool outlined = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: outlined ? white : primaryRed,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: outlined ? primaryRed : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: outlined ? primaryRed : white,
              size: 16,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: outlined ? primaryRed : white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Review Item ──────────────────────────────────────────────────────────
  Widget _buildReviewItem(String label, String value, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: primaryRedLight,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, color: primaryRed, size: 12),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: textLight,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: textDark,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── Navigation Buttons ───────────────────────────────────────────────────
  Widget _buildNavigationButtons() {
    return Row(
      children: [
        if (_currentStep > 1)
          Expanded(
            child: OutlinedButton(
              onPressed: _previousStep,
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryRed,
                side: const BorderSide(color: primaryRed),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Back',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        if (_currentStep > 1) const SizedBox(width: 12),
        Expanded(
          child: _currentStep < 3
              ? ElevatedButton(
                  onPressed: _nextStep,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryRed,
                    foregroundColor: white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Next',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                )
              : ElevatedButton(
                  onPressed: _isLoading ? null : _submitReport,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryRed,
                    foregroundColor: white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Submit Report',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                ),
        ),
      ],
    );
  }
}