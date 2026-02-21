import 'package:flutter/material.dart';
import 'package:incident_reporting_app/models/incident_model.dart';
import 'package:shimmer/shimmer.dart';
import 'package:incident_reporting_app/services/incident_service.dart';
import 'package:intl/intl.dart';

class IncidentCard extends StatefulWidget {
  final Incident incident;
  final bool isShimmer;
  final bool isPending;
  final bool isAdminView;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onAssignDepartment;
  final VoidCallback? onViewDetails;

  const IncidentCard({
    super.key,
    required this.incident,
    this.isShimmer = false,
    this.isPending = false,
    this.isAdminView = false,
    this.onApprove,
    this.onReject,
    this.onAssignDepartment,
    this.onViewDetails,
  });

  @override
  State<IncidentCard> createState() => _IncidentCardState();
}

class _IncidentCardState extends State<IncidentCard>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _expandController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _expandAnimation;
  bool _isExpanded = false;

  // Theme colors
  static const Color primaryRed = Color(0xFFC62828);
  static const Color primaryRedLight = Color(0xFFFFEBEE);
  static const Color white = Colors.white;
  static const Color backgroundGrey = Color(0xFFF5F5F5);
  static const Color textDark = Color(0xFF212121);
  static const Color textMedium = Color(0xFF757575);
  static const Color textLight = Color(0xFF9E9E9E);
  static const Color borderLight = Color(0xFFEEEEEE);
  static const Color successGreen = Color(0xFF2E7D32);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _expandController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.98).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _expandAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _expandController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _expandController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isShimmer) {
      return _buildShimmerCard();
    }

    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      onTap: widget.isAdminView ? _toggleExpanded : widget.onViewDetails,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildImageSection(),
              _buildContentSection(),
              if (widget.isAdminView && _isExpanded) _buildExpandedSection(),
              if (widget.isAdminView && widget.isPending) _buildActionButtons(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShimmerCard() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(20),
        ),
        height: widget.isAdminView ? 320 : 250,
      ),
    );
  }

  Widget _buildImageSection() {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Stack(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _buildIncidentImage(),
          ),
          // Incident ID Badge
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '#${widget.incident.id.substring(0, 6)}',
                style: const TextStyle(
                  color: white,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          // Priority Badge (Admin View Only)
          if (widget.isAdminView)
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getPriorityColor(widget.incident.priority),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getPriorityIcon(widget.incident.priority),
                      color: white,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.incident.priority.toUpperCase(),
                      style: const TextStyle(
                        color: white,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Status Badge
          Positioned(
            bottom: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: widget.incident.statusColor,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    widget.incident.statusIcon,
                    color: white,
                    size: 10,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    widget.incident.displayStatus,
                    style: const TextStyle(
                      color: white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncidentImage() {
    // Check if we have photos
    if (widget.incident.photos.isNotEmpty) {
      final photo = widget.incident.photos.first;
      
      if (photo.url.isNotEmpty) {
        print('🖼️ Image URL for ${widget.incident.id}: ${photo.url}');
        
        return Image.network(
          photo.url,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) {
              return child;
            }
            return Container(
              color: backgroundGrey,
              child: Center(
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                      : null,
                  color: primaryRed,
                  strokeWidth: 2,
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            print('❌ Image load error for ${widget.incident.id}: $error');
            return _buildDefaultImage();
          },
        );
      }
    }
    
    print('📸 No valid photos found for incident ${widget.incident.id}');
    return _buildDefaultImage();
  }

  Widget _buildDefaultImage() {
    return Container(
      color: backgroundGrey,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.image_not_supported_rounded,
              color: textLight,
              size: 40,
            ),
            const SizedBox(height: 8),
            Text(
              widget.incident.category,
              style: TextStyle(
                color: textMedium,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentSection() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.incident.category,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.incident.description.length > 50
                          ? '${widget.incident.description.substring(0, 50)}...'
                          : widget.incident.description,
                      style: TextStyle(
                        color: textMedium,
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (widget.isAdminView)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  child: Icon(
                    _isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: textMedium,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Location
          _buildInfoRow(
            Icons.location_on_rounded,
            widget.incident.location.address,
            primaryRed,
          ),
          const SizedBox(height: 8),
          
          // Time
          _buildInfoRow(
            Icons.access_time_rounded,
            _formatDateTime(widget.incident.createdAt),
            Colors.blue,
          ),
          
          // Reporter (Admin View)
          if (widget.isAdminView) ...[
            const SizedBox(height: 8),
            _buildInfoRow(
              Icons.person_outline_rounded,
              'Reporter: ${_getReporterName()}',
              Colors.green,
            ),
          ],
          
          // Assigned Info (if available)
          if (widget.incident.assignedTo != null) ...[
            const SizedBox(height: 8),
            _buildInfoRow(
              Icons.business_rounded,
              'Dept: ${widget.incident.assignedDepartment}',
              Colors.purple,
            ),
            if (widget.incident.assignedDriverName != 'Not assigned')
              _buildInfoRow(
                Icons.drive_eta_rounded,
                'Driver: ${widget.incident.assignedDriverName}',
                Colors.orange,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildExpandedSection() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child: FadeTransition(
        opacity: _expandAnimation,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(color: borderLight),
              const SizedBox(height: 12),
              
              // Patient Status
              if (widget.incident.patientStatus != null) ...[
                _buildInfoRow(
                  Icons.medical_services_rounded,
                  'Patient: ${widget.incident.patientCondition}',
                  Colors.teal,
                ),
                const SizedBox(height: 8),
                if (widget.incident.assignedHospital != 'Not assigned')
                  _buildInfoRow(
                    Icons.local_hospital_rounded,
                    'Hospital: ${widget.incident.assignedHospital}',
                    Colors.teal,
                  ),
              ],
              
              // Driver Status
              _buildInfoRow(
                Icons.sync_rounded,
                'Driver Status: ${widget.incident.driverStatus}',
                widget.incident.isActive ? primaryRed : textMedium,
              ),
              const SizedBox(height: 8),
              
              // Hospital Status
              _buildInfoRow(
                Icons.local_hospital_rounded,
                'Hospital Status: ${widget.incident.hospitalStatus}',
                widget.incident.hospitalStatus == 'admitted' 
                    ? successGreen 
                    : textMedium,
              ),
              
              // Full Description
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: backgroundGrey,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Full Description:',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.incident.description,
                      style: TextStyle(
                        color: textMedium,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              
              // Coordinates (if available)
              if (widget.incident.location.coordinates.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildInfoRow(
                  Icons.gps_fixed_rounded,
                  'Lat: ${widget.incident.location.latitude?.toStringAsFixed(4) ?? "N/A"}, Lng: ${widget.incident.location.longitude?.toStringAsFixed(4) ?? "N/A"}',
                  Colors.grey,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: successGreen,
                    foregroundColor: white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text(
                    'Approve',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onPressed: widget.onApprove,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryRed,
                    foregroundColor: white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text(
                    'Reject',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onPressed: widget.onReject,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                side: BorderSide(color: primaryRed.withOpacity(0.5)),
              ),
              icon: Icon(
                Icons.assignment_turned_in_rounded,
                size: 18,
                color: primaryRed,
              ),
              label: Text(
                'Assign to Department',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: primaryRed,
                ),
              ),
              onPressed: widget.onAssignDepartment,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text, Color iconColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 14, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: textDark,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
    if (_isExpanded) {
      _expandController.forward();
    } else {
      _expandController.reverse();
    }
  }

  Object _getReporterName() {
    return  widget.incident.reportedBy ?? 'Anonymous';
       
  }

  String _formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return 'Unknown time';
    
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} minute${difference.inMinutes == 1 ? '' : 's'} ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hour${difference.inHours == 1 ? '' : 's'} ago';
    } else {
      return DateFormat('MMM d, yyyy • hh:mm a').format(dateTime);
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return primaryRed;
      case 'high':
        return Colors.orange;
      case 'medium':
        return Colors.amber;
      case 'low':
        return Colors.green;
      default:
        return Colors.blue;
    }
  }

  IconData _getPriorityIcon(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return Icons.warning_rounded;
      case 'high':
        return Icons.priority_high_rounded;
      case 'medium':
        return Icons.remove_circle_outline_rounded;
      case 'low':
        return Icons.arrow_downward_rounded;
      default:
        return Icons.info_rounded;
    }
  }
}