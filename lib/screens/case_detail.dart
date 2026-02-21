//  CASE DETAIL SCREEN
// ═══════════════════════════════════════════════════════════════════════════
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
// ignore: depend_on_referenced_packages
import 'package:intl/src/intl/date_format.dart';

class CaseDetailScreen extends StatefulWidget {
  final Map<String, dynamic> incident;
  const CaseDetailScreen({super.key, required this.incident});

  @override
  State<CaseDetailScreen> createState() => _CaseDetailScreenState();
}

class _CaseDetailScreenState extends State<CaseDetailScreen> {
  static const Color kRed      = Color(0xFFB71C1C);
  static const Color kRedLight = Color(0xFFD32F2F);
  static const Color kWhite    = Colors.white;
  static const Color kGreyLight= Color(0xFFF5F5F5);
  static const Color kGreyMid  = Color(0xFF9E9E9E);
  static const Color kGreyDark = Color(0xFF616161);
  static const Color kGreen    = Color(0xFF388E3C);

  late MapController _mapController;
  LatLng? _incidentLatLng;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    final coords = widget.incident['location']?['coordinates'];
    if (coords != null && coords.length == 2) {
      _incidentLatLng = LatLng(coords[1].toDouble(), coords[0].toDouble());
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _timeline {
    final status = (widget.incident['status'] ?? '').toString().toLowerCase();
    final steps = [
      {'label': 'Incident Reported',     'key': 'reported'},
      {'label': 'Assigned to Department','key': 'assigned_dept'},
      {'label': 'Driver Assigned',       'key': 'driver_assigned'},
      {'label': 'Driver Arrived',        'key': 'arrived'},
      {'label': 'Patient Picked Up',     'key': 'picked_up'},
      {'label': 'Transporting',          'key': 'transporting'},
      {'label': 'Delivered to Hospital', 'key': 'delivered'},
      {'label': 'Admitted',              'key': 'admitted'},
      {'label': 'Discharged',            'key': 'discharged'},
    ];

    // Map status to step index
    int currentStep = 0;
    switch (status) {
      case 'pending':            currentStep = 0; break;
      case 'assigned':           currentStep = 2; break;
      case 'driver_assigned':    currentStep = 2; break;
      case 'arrived':            currentStep = 3; break;
      case 'picked_up':          currentStep = 4; break;
      case 'transporting':       currentStep = 5; break;
      case 'delivered':          currentStep = 6; break;
      case 'admitted':           currentStep = 7; break;
      case 'discharged':         currentStep = 8; break;
      default:                   currentStep = 0;
    }

    return steps.asMap().entries.map((e) {
      final idx = e.key;
      return {
        ...e.value,
        'state': idx < currentStep ? 'done' : idx == currentStep ? 'current' : 'pending',
      };
    }).toList();
  }

  String _formatDate(String? iso) {
    if (iso == null) return '—';
    try {
      return DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.parse(iso).toLocal());
    } catch (_) {
      return iso;
    }
  }

  Future<void> _openMaps() async {
    if (_incidentLatLng == null) return;
    final url = 'https://www.google.com/maps/search/?api=1&query=${_incidentLatLng!.latitude},${_incidentLatLng!.longitude}';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  @override
  Widget build(BuildContext context) {
    final incident = widget.incident;
    final location = incident['location'] ?? {};
    final address  = location['address'] ?? 'Unknown Location';
    final coords   = location['coordinates'];

    return Scaffold(
      backgroundColor: kGreyLight,
      appBar: AppBar(
        backgroundColor: kRed,
        foregroundColor: kWhite,
        title: const Text(
          'Case Details',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildIncidentInfo(incident, address, coords),
            const SizedBox(height: 16),
            _buildMapCard(),
            const SizedBox(height: 16),
            _buildTimeline(),
            const SizedBox(height: 16),
            _buildNotificationBanner(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ─── Incident Info Card ────────────────────────────────────────────────────
  Widget _buildIncidentInfo(Map<String, dynamic> inc, String address, dynamic coords) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('INCIDENT DETAILS'),
          const SizedBox(height: 12),
          _detailRow(Icons.category,       'Category',    inc['category'] ?? '—'),
          _detailRow(Icons.description,    'Description', inc['description'] ?? '—'),
          _detailRow(Icons.location_on,    'Address',     address),
          if (coords != null && coords.length == 2)
            _detailRow(Icons.gps_fixed, 'Coordinates',
                '${(coords[1] as num).toStringAsFixed(6)}, ${(coords[0] as num).toStringAsFixed(6)}'),
          _detailRow(Icons.access_time,    'Reported',    _formatDate(inc['createdAt'])),
          _detailRow(Icons.priority_high,  'Priority',    (inc['priority'] ?? '—').toString().toUpperCase()),
          if (inc['department'] != null)
            _detailRow(Icons.business,     'Department',  inc['department']?['name'] ?? '—'),
          if (inc['driver'] != null)
            _detailRow(Icons.drive_eta,    'Driver',      inc['driver']?['name'] ?? '—'),
          if (inc['hospital'] != null)
            _detailRow(Icons.local_hospital, 'Hospital',  inc['hospital']?['name'] ?? '—'),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: kRed),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(color: kGreyDark, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.black87, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Map Card ──────────────────────────────────────────────────────────────
  Widget _buildMapCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('INCIDENT LOCATION'),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 220,
              child: _incidentLatLng == null
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.location_off, color: kGreyMid, size: 36),
                          SizedBox(height: 8),
                          Text('Location unavailable', style: TextStyle(color: kGreyMid)),
                        ],
                      ),
                    )
                  : FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        center: _incidentLatLng!,
                        zoom: 15.0,
                        interactiveFlags: InteractiveFlag.all,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                          subdomains: const ['a', 'b', 'c'],
                          userAgentPackageName: 'com.incident.reporting.app',
                        ),
                        MarkerLayer(markers: [
                          Marker(
                            point: _incidentLatLng!,
                            width: 50,
                            height: 50,
                            child: Column(
                              children: [
                                const Icon(Icons.location_pin, color: kRed, size: 36),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: kWhite,
                                    borderRadius: BorderRadius.circular(6),
                                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 4)],
                                  ),
                                  child: const Text('Incident', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ),
                        ]),
                      ],
                    ),
            ),
          ),
          if (_incidentLatLng != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _openMaps,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.open_in_new, size: 14, color: kRed),
                  SizedBox(width: 6),
                  Text('Open in Google Maps', style: TextStyle(color: kRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── Timeline ──────────────────────────────────────────────────────────────
  Widget _buildTimeline() {
    final steps = _timeline;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('CASE JOURNEY'),
          const SizedBox(height: 16),
          ...steps.asMap().entries.map((e) {
            final i     = e.key;
            final step  = e.value;
            final state = step['state'] as String;
            final isLast = i == steps.length - 1;

            Color dotColor;
            Color lineColor;
            IconData dotIcon;
            switch (state) {
              case 'done':
                dotColor = kGreen; lineColor = kGreen; dotIcon = Icons.check;    break;
              case 'current':
                dotColor = kRed;   lineColor = kGreyMid; dotIcon = Icons.circle; break;
              default:
                dotColor = kGreyMid; lineColor = kGreyMid; dotIcon = Icons.circle_outlined;
            }

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dot + Line
                  SizedBox(
                    width: 36,
                    child: Column(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: state == 'done' ? kGreen : state == 'current' ? kRed : kGreyLight,
                            shape: BoxShape.circle,
                            border: Border.all(color: dotColor, width: 2),
                          ),
                          child: Icon(dotIcon, size: 14, color: state == 'pending' ? kGreyMid : kWhite),
                        ),
                        if (!isLast)
                          Expanded(
                            child: Container(width: 2, color: lineColor.withOpacity(0.4)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Label
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 20, top: 4),
                      child: Text(
                        step['label'] as String,
                        style: TextStyle(
                          color: state == 'pending' ? kGreyMid : Colors.black87,
                          fontWeight: state == 'current' ? FontWeight.bold : FontWeight.normal,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  // ─── Notification Banner ───────────────────────────────────────────────────
  Widget _buildNotificationBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3F3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFCDD2)),
      ),
      child: Row(
        children: const [
          Icon(Icons.notifications_outlined, color: kRed, size: 22),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'You will be notified once the patient reaches the hospital.',
              style: TextStyle(color: kRed, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────
  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: child,
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: kRed,
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  HELP SCREEN
// ═══════════════════════════════════════════════════════════════════════════
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const Color kRed      = Color(0xFFB71C1C);
  static const Color kGreyLight= Color(0xFFF5F5F5);
  static const Color kGreyDark = Color(0xFF616161);
  static const Color kWhite    = Colors.white;

  static const List<Map<String, String>> _emergency = [
    {'label': 'Ambulance',        'number': '115'},
    {'label': 'Police',           'number': '15'},
    {'label': 'Fire Brigade',     'number': '16'},
    {'label': 'Emergency Rescue', 'number': '1122'},
  ];

  static const List<Map<String, String>> _faqs = [
    {
      'q': 'How do I submit an incident report?',
      'a': 'Tap "Report Incident" on the dashboard, allow location access, capture photos, and tap Submit.',
    },
    {
      'q': 'Can I track my case?',
      'a': 'Yes. Tap on any case in "My Cases" to view the full journey timeline and map.',
    },
    {
      'q': 'What happens after I submit?',
      'a': 'Your report is reviewed by our team. A driver and hospital will be assigned and you will be notified.',
    },
    {
      'q': 'What if my location is wrong?',
      'a': 'Tap the Refresh button on the reporting screen to re-fetch your GPS location.',
    },
  ];

  Future<void> _call(String number) async {
    final uri = Uri.parse('tel:$number');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kGreyLight,
      appBar: AppBar(
        backgroundColor: kRed,
        foregroundColor: kWhite,
        title: const Text('Help & Emergency Contacts', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Emergency Numbers
          _sectionTitle('EMERGENCY NUMBERS'),
          const SizedBox(height: 10),
          ..._emergency.map((e) => _emergencyTile(e['label']!, e['number']!)),

          const SizedBox(height: 20),
          _sectionTitle('HOW TO REPORT PROPERLY'),
          const SizedBox(height: 10),
          _infoCard(
            icon: Icons.camera_alt,
            title: 'Capture Clear Photos',
            desc: 'Take clear photos of the incident scene from multiple angles.',
          ),
          _infoCard(
            icon: Icons.gps_fixed,
            title: 'Ensure GPS is Active',
            desc: 'Allow location access so responders can find you quickly.',
          ),
          _infoCard(
            icon: Icons.description,
            title: 'Add a Description',
            desc: 'Provide a brief description of what happened for faster response.',
          ),

          const SizedBox(height: 20),
          _sectionTitle('FREQUENTLY ASKED QUESTIONS'),
          const SizedBox(height: 10),
          ..._faqs.map((faq) => _faqTile(faq['q']!, faq['a']!)),

          const SizedBox(height: 20),
          _sectionTitle('SAFETY GUIDELINES'),
          const SizedBox(height: 10),
          _infoCard(
            icon: Icons.safety_check,
            title: 'Stay Safe',
            desc: 'Do not put yourself in danger while reporting. Stay at a safe distance.',
          ),
          _infoCard(
            icon: Icons.people,
            title: 'Keep the Area Clear',
            desc: 'Ensure the area is clear for emergency vehicles to arrive.',
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Text(
    text,
    style: const TextStyle(
      color: kRed,
      fontSize: 11,
      fontWeight: FontWeight.bold,
      letterSpacing: 1.5,
    ),
  );

  Widget _emergencyTile(String label, String number) {
    return Builder(builder: (context) {
      return GestureDetector(
        onTap: () => _call(number),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: kWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFFCDD2)),
          ),
          child: Row(
            children: [
              const Icon(Icons.call, color: kRed, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              ),
              Text(
                number,
                style: const TextStyle(color: kRed, fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: kRed, size: 18),
            ],
          ),
        ),
      );
    });
  }

  Widget _infoCard({required IconData icon, required String title, required String desc}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: kRed, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 4),
                Text(desc, style: const TextStyle(color: kGreyDark, fontSize: 12, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _faqTile(String question, String answer) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        iconColor: kRed,
        collapsedIconColor: kRed,
        title: Text(question, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        children: [
          Text(answer, style: const TextStyle(color: kGreyDark, fontSize: 12, height: 1.5)),
        ],
      ),
    );
  }
}