import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/checkpoint.dart';
import '../models/user.dart';
import '../models/vehicle_route.dart';
import '../services/api_client.dart';

/// Shared state notifier managing all vehicle routes and checkpoint updates.
class RoutesNotifier extends Notifier<List<VehicleRoute>> {
  @override
  List<VehicleRoute> build() => const [];

  /// Loads routes from the backend based on the authenticated user's role.
  Future<void> loadRoutesForRole(UserRole role) async {
    try {
      if (role == UserRole.driver) {
        final route = await apiClient.fetchMyRoute();
        state = route != null ? [route] : const [];
      } else {
        state = await apiClient.fetchRoutes();
      }
    } catch (_) {
      // Keep existing state if fetch fails
    }
  }

  /// Clears all cached routes (e.g. on logout).
  void clear() {
    state = const [];
  }

  /// Persists a new [VehicleRoute] on the backend and appends it to state.
  Future<void> addRoute(VehicleRoute route) async {
    try {
      final created = await apiClient.createRoute(route);
      state = [created, ...state];
    } catch (_) {
      state = [...state, route];
    }
  }

  /// Updates an existing route at [routeIndex].
  void updateRouteAt(int routeIndex, VehicleRoute updatedRoute) {
    if (routeIndex < 0 || routeIndex >= state.length) return;
    final next = [...state];
    next[routeIndex] = updatedRoute;
    state = next;
  }

  /// Updates a specific checkpoint inside the route matching [vehiclePlate].
  Future<void> updateCheckpoint({
    required String vehiclePlate,
    required Checkpoint updatedCheckpoint,
    bool trackingUpdate = false,
  }) async {
    final normalizedPlate = vehiclePlate.trim().toLowerCase();
    String? routeId;
    state = state.map((route) {
      if (route.vehiclePlate.trim().toLowerCase() != normalizedPlate) {
        return route;
      }
      routeId = route.id;
      final updatedCheckpoints = route.checkpoints.map((cp) {
        return cp.id == updatedCheckpoint.id ? updatedCheckpoint : cp;
      }).toList();
      return route.copyWith(checkpoints: updatedCheckpoints);
    }).toList();

    if (routeId != null) {
      try {
        if (trackingUpdate) {
          await apiClient.updateCheckpointTracking(
            routeId: routeId!,
            checkpoint: updatedCheckpoint,
          );
        } else {
          await apiClient.updateCheckpoint(
            routeId: routeId!,
            checkpoint: updatedCheckpoint,
          );
        }
      } catch (_) {
        // Optimistic state already updated
      }
    }
  }

  /// Removes a checkpoint by [checkpointId] from the route matching [vehiclePlate].
  Future<void> deleteCheckpoint({
    required String vehiclePlate,
    required String checkpointId,
  }) async {
    final normalizedPlate = vehiclePlate.trim().toLowerCase();
    String? routeId;
    state = state.map((route) {
      if (route.vehiclePlate.trim().toLowerCase() != normalizedPlate) {
        return route;
      }
      routeId = route.id;
      final remaining = route.checkpoints
          .where((cp) => cp.id != checkpointId)
          .toList();
      return route.copyWith(checkpoints: remaining);
    }).toList();

    if (routeId != null) {
      try {
        await apiClient.deleteCheckpoint(
          routeId: routeId!,
          checkpointId: checkpointId,
        );
      } catch (_) {
        // Optimistic state already updated
      }
    }
  }

  /// Finds the first route matching [vehiclePlate] (case-insensitive).
  VehicleRoute? findByVehiclePlate(String vehiclePlate) {
    final normalized = vehiclePlate.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final route in state) {
      if (route.vehiclePlate.trim().toLowerCase() == normalized) {
        return route;
      }
    }
    return null;
  }

  /// Finds the first route matching either [driverNumber] or [vehiclePlate].
  VehicleRoute? findByDriverOrPlate(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final route in state) {
      if (route.vehiclePlate.trim().toLowerCase() == normalized ||
          route.driverNumber.trim().toLowerCase() == normalized) {
        return route;
      }
    }
    return null;
  }
}

final routesProvider = NotifierProvider<RoutesNotifier, List<VehicleRoute>>(
  RoutesNotifier.new,
);
