import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/routes_provider.dart';
import '../utils/time_format.dart';

/// Read-only manager view displaying all vehicle routes and checkpoint status.
class ManagerTrackingScreen extends ConsumerWidget {
  const ManagerTrackingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Manager Tracking')),
      body: routes.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No vehicle routes available yet.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: routes.length,
              itemBuilder: (context, routeIndex) {
                final route = routes[routeIndex];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      color: theme.colorScheme.primaryContainer,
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
                              'Driver: ${route.driverNumber.isEmpty ? 'Unassigned' : route.driverNumber}'
                              ' • Final ETA: ${formatTime24(route.finalEstimatedTime)}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (route.checkpoints.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text('No checkpoints on this route.'),
                      ),
                    for (var i = 0; i < route.checkpoints.length; i++)
                      Builder(
                        builder: (context) {
                          final cp = route.checkpoints[i];
                          final estText = formatTime24(cp.estimatedTime);
                          final reachedText = formatTime24(cp.reachedTime);
                          final reasonText =
                              (cp.delayReason == null || cp.delayReason!.isEmpty)
                                  ? 'None'
                                  : cp.delayReason!;

                          return Card(
                            key: Key('manager_tracking_cp_${cp.id}'),
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Checkpoint ${i + 1}',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextFormField(
                                    key: ValueKey('ro_place_${cp.id}_${cp.placeName}'),
                                    initialValue: cp.placeName,
                                    enabled: false,
                                    decoration: const InputDecoration(
                                      labelText: 'Place Name',
                                      prefixIcon: Icon(Icons.place_outlined),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          key: ValueKey('ro_est_${cp.id}_$estText'),
                                          initialValue: estText,
                                          enabled: false,
                                          decoration: const InputDecoration(
                                            labelText: 'Estimated Time',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: TextFormField(
                                          key: ValueKey('ro_reached_${cp.id}_$reachedText'),
                                          initialValue: reachedText,
                                          enabled: false,
                                          decoration: const InputDecoration(
                                            labelText: 'Reached Time',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  CheckboxListTile(
                                    value: cp.isReached,
                                    onChanged: null,
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('Reached Checkpoint'),
                                  ),
                                  CheckboxListTile(
                                    value: cp.isDelayed,
                                    onChanged: null,
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('Delay Occurred'),
                                  ),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    key: ValueKey('ro_reason_${cp.id}_$reasonText'),
                                    initialValue: reasonText,
                                    enabled: false,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'Delay Reason',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    const SizedBox(height: 8),
                  ],
                );
              },
            ),
    );
  }
}
