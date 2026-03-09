// lib/constants/theme_v2.dart

import 'package:flutter/material.dart';

class AppTheme {
  // Primary Colors - Red Family
  static const Color primaryRed = Color(0xFFC62828);
  static const Color primaryRedLight = Color(0xFFFFEBEE);
  static const Color primaryRedExtraLight = Color(0xFFFFF5F5);
  static const Color primaryRedDark = Color(0xFF8B0000);
  static const Color primaryRedAccent = Color(0xFFE53935);
  
  // Status Colors
  static const Color successGreen = Color(0xFF2E7D32);
  static const Color warningOrange = Color(0xFFED6C02);
  static const Color infoBlue = Color(0xFF1565C0);
  static const Color pendingYellow = Color(0xFFF9A825);
  static const Color rejectedRed = Color(0xFFC62828);
  
  // Neutral Colors
  static const Color white = Colors.white;
  static const Color backgroundGrey = Color(0xFFF5F7FA);
  static const Color cardGrey = Color(0xFFFAFAFA);
  static const Color borderLight = Color(0xFFEEEEEE);
  static const Color borderMedium = Color(0xFFE0E0E0);
  
  // Text Colors
  static const Color textDark = Color(0xFF212121);
  static const Color textMedium = Color(0xFF757575);
  static const Color textLight = Color(0xFF9E9E9E);
  static const Color textHint = Color(0xFFBDBDBD);
  
  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryRed, primaryRedAccent],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  static const LinearGradient successGradient = LinearGradient(
    colors: [successGreen, Color(0xFF43A047)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  static const LinearGradient warningGradient = LinearGradient(
    colors: [warningOrange, Color(0xFFFFB74D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  // Shadows
  static List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Colors.black.withOpacity(0.03),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];
  
  static List<BoxShadow> elevatedShadow = [
    BoxShadow(
      color: Colors.black.withOpacity(0.08),
      blurRadius: 15,
      offset: const Offset(0, 6),
    ),
  ];
  
  static List<BoxShadow> subtleShadow = [
    BoxShadow(
      color: Colors.black.withOpacity(0.02),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];
  
  // Border Radius
  static const BorderRadius borderRadiusSmall = BorderRadius.all(Radius.circular(8));
  static const BorderRadius borderRadiusMedium = BorderRadius.all(Radius.circular(12));
  static const BorderRadius borderRadiusLarge = BorderRadius.all(Radius.circular(16));
  static const BorderRadius borderRadiusXLarge = BorderRadius.all(Radius.circular(20));
  
  // Padding
  static const EdgeInsets paddingSmall = EdgeInsets.all(8);
  static const EdgeInsets paddingMedium = EdgeInsets.all(12);
  static const EdgeInsets paddingLarge = EdgeInsets.all(16);
  static const EdgeInsets paddingXLarge = EdgeInsets.all(20);
  
  // Typography
  static const TextStyle heading1 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: textDark,
  );
  
  static const TextStyle heading2 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.bold,
    color: textDark,
  );
  
  static const TextStyle heading3 = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: textDark,
  );
  
  static const TextStyle titleMedium = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: textDark,
  );
  
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.normal,
    color: textDark,
  );
  
  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.normal,
    color: textMedium,
  );
  
  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: textLight,
  );
  
  static const TextStyle overline = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w600,
    color: textLight,
    letterSpacing: 0.5,
  );
  
  // AppBar Theme
  static AppBarTheme appBarTheme = const AppBarTheme(
    elevation: 0,
    centerTitle: false,
    backgroundColor: primaryRed,
    foregroundColor: white,
    titleTextStyle: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      color: white,
    ),
  );
  
  // Card Theme
  static CardThemeData cardTheme = CardThemeData(
    elevation: 2,
    shape: RoundedRectangleBorder(
      borderRadius: borderRadiusMedium,
    ),
    color: white,
    shadowColor: Colors.black.withOpacity(0.05),
  );
  
  // Button Themes
  static ElevatedButtonThemeData elevatedButtonTheme = ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: primaryRed,
      foregroundColor: white,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: borderRadiusMedium,
      ),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
  
  static OutlinedButtonThemeData outlinedButtonTheme = OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: primaryRed,
      side: const BorderSide(color: primaryRed, width: 1.5),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: borderRadiusMedium,
      ),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
  
  static TextButtonThemeData textButtonTheme = TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: primaryRed,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
  
  // Input Decoration Theme
  static InputDecorationTheme inputDecorationTheme = InputDecorationTheme(
    filled: true,
    fillColor: backgroundGrey,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: borderRadiusMedium,
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: borderRadiusMedium,
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: borderRadiusMedium,
      borderSide: const BorderSide(color: primaryRed, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: borderRadiusMedium,
      borderSide: const BorderSide(color: rejectedRed, width: 1),
    ),
    hintStyle: const TextStyle(color: textHint, fontSize: 14),
    labelStyle: const TextStyle(color: textMedium, fontSize: 14),
  );
  
  // Chip Theme
  static ChipThemeData chipTheme = ChipThemeData(
    backgroundColor: primaryRedLight,
    disabledColor: backgroundGrey,
    selectedColor: primaryRed,
    secondarySelectedColor: primaryRed,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
    secondaryLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
    brightness: Brightness.light,
    shape: RoundedRectangleBorder(
      borderRadius: borderRadiusSmall,
    ),
  );
  
  // Divider Theme
  static DividerThemeData dividerTheme = DividerThemeData(
    color: borderLight,
    thickness: 1,
    space: 1,
  );
  
  // Bottom Navigation Bar Theme
  static BottomNavigationBarThemeData bottomNavBarTheme = BottomNavigationBarThemeData(
    backgroundColor: white,
    selectedItemColor: primaryRed,
    unselectedItemColor: textLight,
    selectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
    unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.normal),
    elevation: 8,
    type: BottomNavigationBarType.fixed,
  );
  
  // Tab Bar Theme
  static TabBarThemeData tabBarTheme = TabBarThemeData(
    labelColor: primaryRed,
    unselectedLabelColor: textLight,
    indicatorColor: primaryRed,
    labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal),
  );
  
  // Main Theme Data
  static ThemeData lightTheme = ThemeData(
    primaryColor: primaryRed,
    scaffoldBackgroundColor: backgroundGrey,
    appBarTheme: appBarTheme,
    cardTheme: cardTheme,
    elevatedButtonTheme: elevatedButtonTheme,
    outlinedButtonTheme: outlinedButtonTheme,
    textButtonTheme: textButtonTheme,
    inputDecorationTheme: inputDecorationTheme,
    chipTheme: chipTheme,
    dividerTheme: dividerTheme,
    bottomNavigationBarTheme: bottomNavBarTheme,
    tabBarTheme: tabBarTheme,
    fontFamily: 'Roboto',
    useMaterial3: true,
  );
}

// Status Helpers
class StatusHelper {
  static Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'admitted':
      case 'delivered':
      case 'completed':
        return AppTheme.successGreen;
      case 'rejected':
        return AppTheme.rejectedRed;
      case 'pending':
        return AppTheme.pendingYellow;
      case 'assigned':
      case 'in progress':
      case 'transporting':
        return AppTheme.primaryRed;
      default:
        return AppTheme.textLight;
    }
  }
  
  static IconData getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'completed':
        return Icons.check_circle_rounded;
      case 'rejected':
        return Icons.cancel_rounded;
      case 'pending':
        return Icons.schedule_rounded;
      case 'assigned':
      case 'in progress':
      case 'transporting':
        return Icons.sync_rounded;
      case 'admitted':
        return Icons.local_hospital_rounded;
      case 'delivered':
        return Icons.done_all_rounded;
      default:
        return Icons.info_rounded;
    }
  }
  
  static String getStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'in progress':
        return 'In Progress';
      case 'transporting':
        return 'Transporting';
      default:
        return status[0].toUpperCase() + status.substring(1);
    }
  }
}

// Priority Helpers
class PriorityHelper {
  static Color getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
      case 'critical':
        return AppTheme.primaryRed;
      case 'high':
        return AppTheme.warningOrange;
      case 'medium':
        return AppTheme.pendingYellow;
      case 'low':
        return AppTheme.successGreen;
      default:
        return AppTheme.infoBlue;
    }
  }
  
  static IconData getPriorityIcon(String priority) {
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

// Department Helper
class DepartmentHelper {
  static const List<String> departments = [
    'Edhi Foundation',
    'Chippa Ambulance',
    'Rescue 1122',
    'Fire Brigade',
    'Traffic Police',
    'Civil Defence',
  ];
  
  static Color getDepartmentColor(String department) {
    final index = departments.indexOf(department) % 5;
    switch (index) {
      case 0:
        return AppTheme.primaryRed;
      case 1:
        return AppTheme.successGreen;
      case 2:
        return AppTheme.infoBlue;
      case 3:
        return AppTheme.warningOrange;
      case 4:
        return Colors.purple;
      default:
        return AppTheme.textMedium;
    }
  }
  
  static IconData getDepartmentIcon(String department) {
    if (department.contains('Edhi') || department.contains('Chippa') || department.contains('Rescue')) {
      return Icons.local_hospital_rounded;
    } else if (department.contains('Fire')) {
      return Icons.fire_truck_rounded;
    } else if (department.contains('Police')) {
      return Icons.local_police_rounded;
    } else if (department.contains('Civil')) {
      return Icons.security_rounded;
    }
    return Icons.business_rounded;
  }
}