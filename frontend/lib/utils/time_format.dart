import 'package:flutter/material.dart';

/// Formats a [TimeOfDay] strictly in 24-hour `HH:mm` format.
String formatTime24(TimeOfDay? time, {String fallback = '--:--'}) {
  if (time == null) return fallback;
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// Converts a 24-hour [TimeOfDay] into total minutes since 00:00.
int timeOfDayToMinutes(TimeOfDay time) => time.hour * 60 + time.minute;

/// Formats a minute delta/total into 24-hour `HH:mm` (preserving `-` if negative).
String formatMinutesToHHmm(int totalMinutes) {
  final isNegative = totalMinutes < 0;
  final absMinutes = totalMinutes.abs();
  final hours = (absMinutes ~/ 60).toString().padLeft(2, '0');
  final minutes = (absMinutes % 60).toString().padLeft(2, '0');
  return isNegative ? '-$hours:$minutes' : '$hours:$minutes';
}
