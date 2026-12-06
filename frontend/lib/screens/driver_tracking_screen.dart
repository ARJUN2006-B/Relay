import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/checkpoint.dart';
import '../models/vehicle_route.dart';
import '../providers/auth_provider.dart';
import '../providers/routes_provider.dart';
import '../utils/time_format.dart';

/// Driver checkpoint tracking screen allowing live updates to reached status,
/// reached time, delay flag, and delay reason.
class DriverTrackingScreen extends ConsumerStatefulWidget {
  const DriverTrackingScreen({super.key});

  @override
  ConsumerState<DriverTrackingScreen> createState() =>
      _DriverTrackingScreenState();
}

class _DriverTrackingScreenState extends ConsumerState<DriverTrackingScreen> {
  final Map<String, TextEditingController> _reasonControllers = {};

  @override
  void dispose() {
    for (final controller in _reasonControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _reasonControllerFor(Checkpoint cp) {
    return _reasonControllers.putIfAbsent(
      cp.id,
      () => TextEditingController(text: cp.delayReason ?? ''),
    );
  }

  Future<TimeOfDay?> _pick24HourTime(TimeOfDay? initialTime) {
    return showTimePicker(
      context: context,
      initialTime: initialTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
  }

  void _updateCheckpoint(String vehiclePlate, Checkpoint updated) {
    ref.read(routesProvider.notifier).updateCheckpoint(
          vehiclePlate: vehiclePlate,
          updatedCheckpoint: updated,
          trackingUpdate: true,
        );
  }

  VehicleRoute? _findDriverRoute(
    List<VehicleRoute> routes,
    String vehiclePlate,
  ) {
    final normalized = vehiclePlate.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final route in routes) {
      if (route.vehiclePlate.trim().toLowerCase() == normalized) {
        return route;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).currentUser;
    final routes = ref.watch(routesProvider);
    final vehiclePlate = user?.vehiclePlate ?? '';
    final route = _findDriverRoute(routes, vehiclePlate);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Driver Tracking')),
      body: route == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  vehiclePlate.isEmpty
                      ? 'No vehicle plate is associated with your account.'
                      : 'No route assigned for vehicle plate "$vehiclePlate".',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: route.checkpoints.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Card(
                    color: theme.colorScheme.primaryContainer,
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Vehicle: ${route.vehiclePlate}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Final Estimated Time: ${formatTime24(route.finalEstimatedTime)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final cpIndex = index - 1;
                final cp = route.checkpoints[cpIndex];
                final reasonController = _reasonControllerFor(cp);

                return Card(
                  key: Key('driver_cp_card_${cp.id}'),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Checkpoint ${cpIndex + 1}: ${cp.placeName}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Estimated Time: ${formatTime24(cp.estimatedTime)}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const Divider(height: 20),
                        CheckboxListTile(
                          key: Key('driver_reached_checkbox_${cp.id}'),
                          value: cp.isReached,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Reached Checkpoint'),
                          onChanged: (checked) {
                            _updateCheckpoint(
                              route.vehiclePlate,
                              cp.copyWith(isReached: checked ?? false),
                            );
                          },
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          key: Key('driver_reached_time_button_${cp.id}'),
                          onPressed: () async {
                            final picked = await _pick24HourTime(
                              cp.reachedTime,
                            );
                            if (picked != null && mounted) {
                              _updateCheckpoint(
                                route.vehiclePlate,
                                cp.copyWith(reachedTime: picked),
                              );
                            }
                          },
                          icon: const Icon(Icons.access_time),
                          label: Text(
                            cp.reachedTime == null
                                ? 'Select Reached Time (24-hr)'
                                : 'Reached Time: ${formatTime24(cp.reachedTime)}',
                          ),
                        ),
                        const SizedBox(height: 6),
                        CheckboxListTile(
                          key: Key('driver_delayed_checkbox_${cp.id}'),
                          value: cp.isDelayed,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Delay Occurred'),
                          onChanged: (checked) {
                            final isDelayed = checked ?? false;
                            if (!isDelayed) {
                              reasonController.clear();
                            }
                            _updateCheckpoint(
                              route.vehiclePlate,
                              cp.copyWith(
                                isDelayed: isDelayed,
                                clearDelayReason: !isDelayed,
                              ),
                            );
                          },
                        ),
                        if (cp.isDelayed) ...[
                          const SizedBox(height: 8),
                          TextField(
                            key: Key('driver_delay_reason_field_${cp.id}'),
                            controller: reasonController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Delay Reason',
                              prefixIcon: Icon(Icons.report_problem_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          FilledButton(
                            key: Key('driver_submit_button_${cp.id}'),
                            onPressed: () {
                              _updateCheckpoint(
                                route.vehiclePlate,
                                cp.copyWith(
                                  delayReason: reasonController.text.trim(),
                                ),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Submitted update for "${cp.placeName}".',
                                  ),
                                ),
                              );
                            },
                            child: const Text('Submit'),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
