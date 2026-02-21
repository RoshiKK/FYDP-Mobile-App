import 'package:flutter/material.dart';

class _LogoutDialog extends StatelessWidget {
  final VoidCallback onLogout;

  const _LogoutDialog({required this.onLogout});

  static const Color kRed     = Color(0xFFC62828);
  static const Color kWhite   = Colors.white;
  static const Color kGreyDark= Color(0xFF212121);
  static const Color kGreyMid = Color(0xFF757575);
  static const Color kGreyBdr = Color(0xFFE0E0E0);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kWhite,
      surfaceTintColor: kWhite,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 8,
      contentPadding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icon
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: Color(0xFFFFEBEE),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.logout_rounded, color: kRed, size: 30),
          ),
          const SizedBox(height: 20),
          // Title
          const Text(
            'Are you sure?',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: kGreyDark,
            ),
          ),
          const SizedBox(height: 10),
          // Subtitle
          const Text(
            'You will be logged out of your\nactive session.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: kGreyMid,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),
          // Buttons
          Row(
            children: [
              // Cancel
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kGreyMid,
                    side: const BorderSide(color: kGreyBdr, width: 1.5),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF424242),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Logout
              Expanded(
                child: ElevatedButton(
                  onPressed: onLogout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kRed,
                    foregroundColor: kWhite,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Yes, logout',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
