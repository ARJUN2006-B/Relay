import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../screens/add_vehicle_checkpoints_screen.dart';
import '../screens/admin_placeholder_screen.dart';
import '../screens/driver_dashboard_screen.dart';
import '../screens/driver_tracking_screen.dart';
import '../screens/edit_checkpoints_screen.dart';
import '../screens/login_screen.dart';
import '../screens/manager_dashboard_screen.dart';
import '../screens/manager_tracking_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/signup_screen.dart';
import '../screens/time_analytics_screen.dart';

/// Centralized route path constants for role-based navigation.
class AppRoutes {
  const AppRoutes._();

  static const String login = '/login';
  static const String signup = '/signup';
  static const String settings = '/settings';

  // Manager routes
  static const String managerDashboard = '/manager';
  static const String addVehicleCheckpoints = '/manager/add-vehicle';
  static const String managerTracking = '/manager/tracking';
  static const String editCheckpoints = '/manager/edit-checkpoints';
  static const String timeAnalytics = '/manager/analytics';

  // Driver routes
  static const String driverDashboard = '/driver';
  static const String driverTracking = '/driver/tracking';

  // Admin route
  static const String adminPlaceholder = '/admin';

  static String homeForRole(UserRole role) {
    switch (role) {
      case UserRole.driver:
        return driverDashboard;
      case UserRole.manager:
        return managerDashboard;
      case UserRole.admin:
        return adminPlaceholder;
    }
  }
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

/// Provides the configured [GoRouter] with role-based access guards.
final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();

  ref.listen<AuthState>(authProvider, (_, _) {
    refreshNotifier.trigger();
  });

  final router = GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final user = authState.currentUser;
      final location = state.matchedLocation;

      final isAuthRoute =
          location == AppRoutes.login || location == AppRoutes.signup;

      // Redirect unauthenticated users to LoginScreen unless on auth pages.
      if (user == null) {
        return isAuthRoute ? null : AppRoutes.login;
      }

      // Authenticated users visiting login/signup go to their role dashboard.
      if (isAuthRoute) {
        return AppRoutes.homeForRole(user.role);
      }

      // Role-based route guards (settings is accessible to all signed-in users).
      if (location == AppRoutes.settings) {
        return null;
      }

      final isManagerPath = location.startsWith(AppRoutes.managerDashboard);
      final isDriverPath = location.startsWith(AppRoutes.driverDashboard);
      final isAdminPath = location.startsWith(AppRoutes.adminPlaceholder);

      if (user.role == UserRole.driver && !isDriverPath) {
        return AppRoutes.driverDashboard;
      }
      if (user.role == UserRole.manager && !isManagerPath) {
        return AppRoutes.managerDashboard;
      }
      if (user.role == UserRole.admin && !isAdminPath) {
        return AppRoutes.adminPlaceholder;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.signup,
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.managerDashboard,
        builder: (context, state) => const ManagerDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.addVehicleCheckpoints,
        builder: (context, state) => const AddVehicleCheckpointsScreen(),
      ),
      GoRoute(
        path: AppRoutes.managerTracking,
        builder: (context, state) => const ManagerTrackingScreen(),
      ),
      GoRoute(
        path: AppRoutes.editCheckpoints,
        builder: (context, state) => const EditCheckpointsScreen(),
      ),
      GoRoute(
        path: AppRoutes.timeAnalytics,
        builder: (context, state) => const TimeAnalyticsScreen(),
      ),
      GoRoute(
        path: AppRoutes.driverDashboard,
        builder: (context, state) => const DriverDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.driverTracking,
        builder: (context, state) => const DriverTrackingScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminPlaceholder,
        builder: (context, state) => const AdminPlaceholderScreen(),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refreshNotifier.dispose();
  });

  return router;
});
