import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/checkpoint.dart';
import '../providers/routes_provider.dart';
import '../utils/time_format.dart';

/// Manager screen for editing or deleting checkpoints across all vehicle routes.
class EditCheckpointsScreen extends ConsumerStatefulWidget {
  const EditCheckpointsScreen({super.key});

  @override
  ConsumerState<EditCheckpointsScreen> createState() =>
      _EditCheckpointsScreenState();
}

class _EditCheckpointsScreenState
    extends ConsumerState<EditCheckpointsScreen> {
  final Map<String, TextEditingController> _placeControllers = {};
  final Map<String, TimeOfDay?> _estimatedTimes = {};
  final Set<String> _editedTimeIds = {};

  @override
  void dispose() {
    for (final controller in _placeControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(Checkpoint cp) {
    return _placeControllers.putIfAbsent(
      cp.id,
      () => TextEditingController(text: cp.placeName),
    );
  }

  TimeOfDay? _timeFor(Checkpoint cp) {
    if (_editedTimeIds.contains(cp.id)) {
      return _estimatedTimes[cp.id];
    }
    return cp.estimatedTime;
  }

  Future<TimeOfDay?> _pick24HourTime(TimeOfDay? initialTime) {
    return showTimePicker(
      context: context,
      initialTime: initialTime ?? const TimeOfDay(hour: 9, minute: 0),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
  }

  Future<void> _saveCheckpoint(String vehiclePlate, Checkpoint cp) async {
    final nextPlace = _controllerFor(cp).text.trim();
    if (nextPlace.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Place name cannot be empty.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    final nextTime = _timeFor(cp);
    final updated = cp.copyWith(
      placeName: nextPlace,
      estimatedTime: nextTime,
      clearEstimatedTime: nextTime == null,
    );

    await ref.read(routesProvider.notifier).updateCheckpoint(
          vehiclePlate: vehiclePlate,
          updatedCheckpoint: updated,
        );
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Updated "${updated.placeName}".')),
    );
  }

  Future<void> _deleteCheckpoint(String vehiclePlate, Checkpoint cp) async {
    await ref.read(routesProvider.notifier).deleteCheckpoint(
          vehiclePlate: vehiclePlate,
          checkpointId: cp.id,
        );
    if (!mounted) return;

    _placeControllers.remove(cp.id)?.dispose();
    _estimatedTimes.remove(cp.id);
    _editedTimeIds.remove(cp.id);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted "${cp.placeName}".')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final routes = ref.watch(routesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Checkpoints')),
      body: routes.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No vehicle routes available to edit.',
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
                      color: theme.colorScheme.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Vehicle: ${route.vehiclePlate}'
                          '${route.driverNumber.isNotEmpty ? ' • Driver: ${route.driverNumber}' : ''}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (route.checkpoints.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text('All checkpoints removed for this route.'),
                      ),
                    for (var i = 0; i < route.checkpoints.length; i++)
                      Builder(
                        builder: (context) {
                          final cp = route.checkpoints[i];
                          final controller = _controllerFor(cp);
                          final estTime = _timeFor(cp);

                          return Card(
                            key: Key('edit_cp_card_${cp.id}'),
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Checkpoint ${i + 1}',
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                      IconButton(
                                        key: Key('delete_cp_button_${cp.id}'),
                                        tooltip: 'Delete Checkpoint',
                                        color: theme.colorScheme.error,
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => _deleteCheckpoint(
                                          route.vehiclePlate,
                                          cp,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    key: Key('edit_place_field_${cp.id}'),
                                    controller: controller,
                                    decoration: const InputDecoration(
                                      labelText: 'Place Name',
                                      prefixIcon: Icon(Icons.place_outlined),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          key: Key('edit_time_button_${cp.id}'),
                                          onPressed: () async {
                                            final picked =
                                                await _pick24HourTime(estTime);
                                            if (picked != null && mounted) {
                                              setState(() {
                                                _editedTimeIds.add(cp.id);
                                                _estimatedTimes[cp.id] = picked;
                                              });
                                            }
                                          },
                                          icon: const Icon(Icons.access_time),
                                          label: Text(
                                            estTime == null
                                                ? 'Estimated Time (Not set)'
                                                : 'Est. Time: ${formatTime24(estTime)}',
                                          ),
                                        ),
                                      ),
                                      if (estTime != null) ...[
                                        const SizedBox(width: 8),
                                        IconButton(
                                          tooltip: 'Clear estimated time',
                                          onPressed: () {
                                            setState(() {
                                              _editedTimeIds.add(cp.id);
                                              _estimatedTimes[cp.id] = null;
                                            });
                                          },
                                          icon: const Icon(Icons.clear),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    key: Key('save_cp_button_${cp.id}'),
                                    onPressed: () => _saveCheckpoint(
                                      route.vehiclePlate,
                                      cp,
                                    ),
                                    icon: const Icon(Icons.save_outlined),
                                    label: const Text('Save / Update'),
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
