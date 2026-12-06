import 'package:flutter/material.dart';

/// Represents a single checkpoint along a vehicle route.
class Checkpoint {
  const Checkpoint({
    required this.id,
    required this.placeName,
    this.estimatedTime,
    this.reachedTime,
    this.isReached = false,
    this.isDelayed = false,
    this.delayReason,
  });

  final String id;
  final String placeName;
  final TimeOfDay? estimatedTime;
  final TimeOfDay? reachedTime;
  final bool isReached;
  final bool isDelayed;
  final String? delayReason;

  Checkpoint copyWith({
    String? id,
    String? placeName,
    TimeOfDay? estimatedTime,
    bool clearEstimatedTime = false,
    TimeOfDay? reachedTime,
    bool clearReachedTime = false,
    bool? isReached,
    bool? isDelayed,
    String? delayReason,
    bool clearDelayReason = false,
  }) {
    return Checkpoint(
      id: id ?? this.id,
      placeName: placeName ?? this.placeName,
      estimatedTime: clearEstimatedTime
          ? null
          : (estimatedTime ?? this.estimatedTime),
      reachedTime: clearReachedTime ? null : (reachedTime ?? this.reachedTime),
      isReached: isReached ?? this.isReached,
      isDelayed: isDelayed ?? this.isDelayed,
      delayReason: clearDelayReason ? null : (delayReason ?? this.delayReason),
    );
  }
}
