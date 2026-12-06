import 'package:flutter/material.dart';

import 'checkpoint.dart';

/// Represents a vehicle route with an assigned driver number and checkpoints.
class VehicleRoute {
  const VehicleRoute({
    this.id,
    required this.vehiclePlate,
    required this.driverNumber,
    required this.finalEstimatedTime,
    required this.checkpoints,
  });

  final String? id;
  final String vehiclePlate;
  final String driverNumber;
  final TimeOfDay finalEstimatedTime;
  final List<Checkpoint> checkpoints;

  VehicleRoute copyWith({
    String? id,
    String? vehiclePlate,
    String? driverNumber,
    TimeOfDay? finalEstimatedTime,
    List<Checkpoint>? checkpoints,
  }) {
    return VehicleRoute(
      id: id ?? this.id,
      vehiclePlate: vehiclePlate ?? this.vehiclePlate,
      driverNumber: driverNumber ?? this.driverNumber,
      finalEstimatedTime: finalEstimatedTime ?? this.finalEstimatedTime,
      checkpoints: checkpoints ?? this.checkpoints,
    );
  }
}
