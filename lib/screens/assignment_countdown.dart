// widgets/assignment_countdown_timer.dart
//
// Drop-in widget that shows a 2-minute countdown on a pending incident card.
// Usage: place inside your driver screen's incident card when driverStatus == 'pending_acceptance'

import 'dart:async';
import 'package:flutter/material.dart';

class AssignmentCountdownTimer extends StatefulWidget {
  /// When the assignment was made (from 'assignmentCountdown' socket event: assignedAt)
  final DateTime assignedAt;

  /// Total window in seconds (default: 120 = 2 minutes)
  final int windowSeconds;

  /// Called when the timer reaches zero
  final VoidCallback? onExpired;

  const AssignmentCountdownTimer({
    Key? key,
    required this.assignedAt,
    this.windowSeconds = 120,
    this.onExpired,
  }) : super(key: key);

  @override
  State<AssignmentCountdownTimer> createState() =>
      _AssignmentCountdownTimerState();
}

class _AssignmentCountdownTimerState extends State<AssignmentCountdownTimer> {
  Timer? _timer;
  int _secondsLeft = 0;

  @override
  void initState() {
    super.initState();
    _computeRemaining();
    _startTimer();
  }

  void _computeRemaining() {
    final elapsed = DateTime.now().difference(widget.assignedAt).inSeconds;
    _secondsLeft = (widget.windowSeconds - elapsed).clamp(0, widget.windowSeconds);
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_secondsLeft > 0) {
          _secondsLeft--;
        } else {
          _timer?.cancel();
          widget.onExpired?.call();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _formatted {
    final m = _secondsLeft ~/ 60;
    final s = _secondsLeft % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Color get _color {
    if (_secondsLeft > 60) return const Color(0xFF4CAF50); // green
    if (_secondsLeft > 30) return const Color(0xFFFF9800); // orange
    return const Color(0xFFF44336);                         // red (urgent)
  }

  @override
  Widget build(BuildContext context) {
    if (_secondsLeft == 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF44336).withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF44336), width: 1),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_off_rounded, size: 14, color: Color(0xFFF44336)),
            SizedBox(width: 4),
            Text(
              'Expired',
              style: TextStyle(
                color: Color(0xFFF44336),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _color, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_rounded, size: 14, color: _color),
          const SizedBox(width: 4),
          Text(
            _formatted,
            style: TextStyle(
              color: _color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}