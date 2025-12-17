import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:io';
import 'package:incident_reporting_app/services/navigation_service.dart';
import 'package:incident_reporting_app/constants/route_names.dart';

class EnhancedIncidentScreen extends StatefulWidget {
  const EnhancedIncidentScreen({super.key});

  @override
  State<EnhancedIncidentScreen> createState() => _EnhancedIncidentScreenState();
}

class _EnhancedIncidentScreenState extends State<EnhancedIncidentScreen> 
    with TickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  List<File> _images = [];
  String _location = "Getting location...";
  String _exactAddress = "Fetching address...";
  double? _latitude;
  double? _longitude;
  bool _isLoading = false;
  bool _showOptionalFields = false;
  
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
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
    
    _getLocation();
  }

  @override
  void dispose() {
    _slideController.dispose();
    _pulseController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // Your existing methods (_getLocation, _takePhoto, etc.) remain the same
  Future<void> _getLocation() async {
    setState(() {
      _location = 'Getting your location...';
      _exactAddress = 'Fetching exact address...';
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _location = 'Location services disabled';
          _exactAddress = 'Enable location services';
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _location = 'Location permission denied';
            _exactAddress = 'Permission required';
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _location = 'Location permission permanently denied';
          _exactAddress = 'Enable in settings';
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      String exactAddress = 'Unknown Location';
      if (placemarks.isNotEmpty) {
        exactAddress = _formatAddress(placemarks.first);
      }

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _location = '${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}';
        _exactAddress = exactAddress;
      });

    } catch (e) {
      setState(() {
        _location = 'Error: $e';
        _exactAddress = 'Unable to get address';
      });
    }
  }

  String _formatAddress(Placemark placemark) {
    List<String> parts = [];
    if (placemark.street?.isNotEmpty ?? false) parts.add(placemark.street!);
    if (placemark.subLocality?.isNotEmpty ?? false) parts.add(placemark.subLocality!);
    if (placemark.locality?.isNotEmpty ?? false) parts.add(placemark.locality!);
    if (placemark.administrativeArea?.isNotEmpty ?? false) parts.add(placemark.administrativeArea!);
    if (placemark.country?.isNotEmpty ?? false) parts.add(placemark.country!);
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
            // Just close the dialog, stay on the same screen
            // Reset the form for new incident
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
  
  // Refresh location for new report
  _getLocation();
}

  // Custom glass container widget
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
      body: CustomScrollView(
        slivers: [
          // Header Section
          SliverAppBar(
            expandedHeight: 200,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.red.shade900, Colors.black],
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
                // Use NavigationService for consistent navigation
                NavigationService.navigateWithReplacement(RouteNames.roleSelection);
              },
            ),
          ),

          // Content Section (your existing content remains the same)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // Photo Section
                  _buildPhotoSection(),
                  const SizedBox(height: 24),

                  // Location Section
                  _buildLocationSection(),
                  const SizedBox(height: 24),

                  // Optional Fields Toggle
                  _buildOptionalFieldsToggle(),
                  const SizedBox(height: 16),

                  // Optional Fields
                  if (_showOptionalFields) _buildOptionalFields(),

                  // Submit Button
                  const SizedBox(height: 32),
                  _buildSubmitButton(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Your existing UI building methods remain the same...
  Widget _buildPhotoSection() {
    return _buildGlassContainer(
      borderColor: Colors.red,
      child: Container(
        height: 200,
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
        Icon(Icons.camera_alt, size: 50, color: Colors.white54),
        const SizedBox(height: 16),
        Text(
          'Add Photos for Evidence',
          style: TextStyle(color: Colors.white70, fontSize: 16),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildPhotoActionButton(
              Icons.camera_alt,
              'Camera',
              _takePhoto,
            ),
            const SizedBox(width: 16),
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
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: _images.length,
            itemBuilder: (context, index) {
              return Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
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
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.close, size: 16, color: Colors.white),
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.red.shade600, Colors.red.shade800],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: isSmall ? 16 : 20, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: isSmall ? 12 : 14,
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
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_on, color: Colors.blue.shade300),
                const SizedBox(width: 8),
                Text(
                  'Location Details',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildLocationInfo(
              'Exact Address',
              _exactAddress,
              Icons.place,
            ),
            const SizedBox(height: 12),
            _buildLocationInfo(
              'Coordinates',
              _location,
              Icons.gps_fixed,
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: _getLocation,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.blue.shade600, Colors.blue.shade800],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.refresh, size: 16, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        'Refresh Location',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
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
        Icon(icon, size: 16, color: Colors.blue.shade300),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOptionalFieldsToggle() {
    return GestureDetector(
      onTap: _toggleOptionalFields,
      child: _buildGlassContainer(
        borderColor: Colors.purple,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.tune,
                    color: Colors.purple.shade300,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Additional Details',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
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
                  color: Colors.purple.shade300,
                  size: 24,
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
          const SizedBox(height: 16),
          // Description Field
          _buildGlassContainer(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Incident Description (Optional)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _descriptionController,
                    maxLines: 3,
                    style: TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Describe the accident...',
                      hintStyle: TextStyle(color: Colors.white54),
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
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Only show priority, remove category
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
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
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
                style: TextStyle(color: Colors.white),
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
          scale: 1.0 + 0.05 * _pulseController.value,
          child: child,
        );
      },
      child: GestureDetector(
        onTap: _isLoading ? null : _submitReport,
        child: Container(
          width: double.infinity,
          height: 60,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: _isLoading 
                  ? [Colors.grey.shade600, Colors.grey.shade800]
                  : [Colors.red.shade600, Colors.red.shade800],
            ),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.red.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Animated background
              if (!_isLoading)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: LinearGradient(
                        colors: [
                          Colors.red.shade400.withOpacity(0.3),
                          Colors.red.shade800.withOpacity(0.1),
                        ],
                      ),
                    ),
                  ).animate(onPlay: (controller) => controller.repeat())
                   .shimmer(duration: 2000.ms),
                ),
              
              Center(
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.send, color: Colors.white),
                          const SizedBox(width: 12),
                          Text(
                            'SUBMIT REPORT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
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