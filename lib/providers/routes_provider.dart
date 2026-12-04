import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/checkpoint.dart';
import '../models/vehicle_route.dart';

/// Shared state notifier managing all vehicle routes and checkpoint updates.
class RoutesNotifier extends Notifier<List<VehicleRoute>> {
  @override
  List<VehicleRoute> build() => const [];

  /// Appends a new [VehicleRoute] (or replaces if plate matches).
  void addRoute(VehicleRoute route) {
    state = [...state, route];
  }

  /// Updates an existing route at [routeIndex].
  void updateRouteAt(int routeIndex, VehicleRoute updatedRoute) {
    if (routeIndex < 0 || routeIndex >= state.length) return;
    final next = [...state];
    next[routeIndex] = updatedRoute;
    state = next;
  }

  /// Updates a specific checkpoint inside the route matching [vehiclePlate].
  void updateCheckpoint({
    required String vehiclePlate,
    required Checkpoint updatedCheckpoint,
  }) {
    final normalizedPlate = vehiclePlate.trim().toLowerCase();
    state = state.map((route) {
      if (route.vehiclePlate.trim().toLowerCase() != normalizedPlate) {
        return route;
      }
      final updatedCheckpoints = route.checkpoints.map((cp) {
        return cp.id == updatedCheckpoint.id ? updatedCheckpoint : cp;
      }).toList();
      return route.copyWith(checkpoints: updatedCheckpoints);
    }).toList();
  }

  /// Removes a checkpoint by [checkpointId] from the route matching [vehiclePlate].
  void deleteCheckpoint({
    required String vehiclePlate,
    required String checkpointId,
  }) {
    final normalizedPlate = vehiclePlate.trim().toLowerCase();
    state = state.map((route) {
      if (route.vehiclePlate.trim().toLowerCase() != normalizedPlate) {
        return route;
      }
      final remaining = route.checkpoints
          .where((cp) => cp.id != checkpointId)
          .toList();
      return route.copyWith(checkpoints: remaining);
    }).toList();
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
