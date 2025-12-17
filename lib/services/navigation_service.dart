import 'package:flutter/material.dart';
import 'auth_service.dart'; // Add this import
import 'package:incident_reporting_app/constants/route_names.dart';

class NavigationService {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static Future<dynamic> navigateTo(String routeName, {dynamic arguments}) {
    return navigatorKey.currentState!.pushNamed(routeName, arguments: arguments);
  }

  static void goBack() {
    if (navigatorKey.currentState!.canPop()) {
      navigatorKey.currentState!.pop();
    }
  }

  static Future<dynamic> navigateWithReplacement(String routeName, {dynamic arguments}) {
    return navigatorKey.currentState!.pushReplacementNamed(routeName, arguments: arguments);
  }

  // New method to navigate with token check
  static Future<dynamic> navigateToProtected(String routeName, {dynamic arguments}) async {
    final hasToken = await AuthService.hasToken();
    if (hasToken) {
      return navigateTo(routeName, arguments: arguments);
    } else {
      return navigateWithReplacement(RouteNames.login);
    }
  }
}