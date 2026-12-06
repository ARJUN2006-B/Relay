import 'package:flutter/material.dart';

import 'checkpoint.dart';

/// Represents a vehicle route with an assigned driver number and checkpoints.
class VehicleRoute {
  const VehicleRoute({
    required this.vehiclePlate,
    required this.driverNumber,
    required this.finalEstimatedTime,
    required this.checkpoints,
  });

  final String vehiclePlate;
  final String driverNumber;
  final TimeOfDay finalEstimatedTime;
  final List<Checkpoint> checkpoints;

  VehicleRoute copyWith({
    String? vehiclePlate,
    String? driverNumber,
    TimeOfDay? finalEstimatedTime,
    List<Checkpoint>? checkpoints,
  }) {
    return VehicleRoute(
      vehiclePlate: vehiclePlate ?? this.vehiclePlate,
      driverNumber: driverNumber ?? this.driverNumber,
      finalEstimatedTime: finalEstimatedTime ?? this.finalEstimatedTime,
      checkpoints: checkpoints ?? this.checkpoints,
    );
  }
}
