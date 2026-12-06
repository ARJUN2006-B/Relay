import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/checkpoint.dart';
import '../models/vehicle_route.dart';
import '../providers/routes_provider.dart';
import '../router/app_router.dart';
import '../utils/time_format.dart';

/// Holds per-checkpoint form input state while creating a route.
class CheckpointFormController {
  CheckpointFormController()
      : placeNameController = TextEditingController();

  final TextEditingController placeNameController;
  TimeOfDay? estimatedTime;

  void dispose() {
    placeNameController.dispose();
  }
}

/// Manager screen for creating a [VehicleRoute] with N dynamic checkpoints.
class AddVehicleCheckpointsScreen extends ConsumerStatefulWidget {
  const AddVehicleCheckpointsScreen({super.key});

  @override
  ConsumerState<AddVehicleCheckpointsScreen> createState() =>
      _AddVehicleCheckpointsScreenState();
}

class _AddVehicleCheckpointsScreenState
    extends ConsumerState<AddVehicleCheckpointsScreen> {
  final _vehiclePlateController = TextEditingController();
  final _driverNumberController = TextEditingController();
  final _checkpointCountController = TextEditingController();

  List<CheckpointFormController> _checkpointControllers = [];
  TimeOfDay? _finalEstimatedTime;

  @override
  void dispose() {
    _vehiclePlateController.dispose();
    _driverNumberController.dispose();
    _checkpointCountController.dispose();
    for (final controller in _checkpointControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onCheckpointCountChanged(String rawValue) {
    final parsed = int.tryParse(rawValue.trim()) ?? 0;
    final count = parsed.clamp(0, 50);

    setState(() {
      if (count == _checkpointControllers.length) return;

      if (count < _checkpointControllers.length) {
        for (var i = count; i < _checkpointControllers.length; i++) {
          _checkpointControllers[i].dispose();
        }
        _checkpointControllers = _checkpointControllers.sublist(0, count);
      } else {
        final additional = List.generate(
          count - _checkpointControllers.length,
          (_) => CheckpointFormController(),
        );
        _checkpointControllers = [..._checkpointControllers, ...additional];
      }
    });
  }

  Future<TimeOfDay?> _pick24HourTime({TimeOfDay? initialTime}) {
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

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _handleCreate() async {
    final vehiclePlate = _vehiclePlateController.text.trim();
    if (vehiclePlate.isEmpty) {
      _showError('Please enter a vehicle plate.');
      return;
    }

    if (_checkpointControllers.isEmpty) {
      _showError('Please enter at least 1 checkpoint.');
      return;
    }

    for (var i = 0; i < _checkpointControllers.length; i++) {
      if (_checkpointControllers[i].placeNameController.text.trim().isEmpty) {
        _showError('Please enter a place name for Checkpoint ${i + 1}.');
        return;
      }
    }

    final finalTime = _finalEstimatedTime;
    if (finalTime == null) {
      _showError('Please select a final estimated time (24-hr).');
      return;
    }

    final baseId = DateTime.now().microsecondsSinceEpoch;
    final checkpoints = [
      for (var i = 0; i < _checkpointControllers.length; i++)
        Checkpoint(
          id: '${baseId}_$i',
          placeName: _checkpointControllers[i].placeNameController.text.trim(),
          estimatedTime: _checkpointControllers[i].estimatedTime,
        ),
    ];

    final route = VehicleRoute(
      vehiclePlate: vehiclePlate,
      driverNumber: _driverNumberController.text.trim(),
      finalEstimatedTime: finalTime,
      checkpoints: checkpoints,
    );

    await ref.read(routesProvider.notifier).addRoute(route);
    if (!mounted) return;
    context.pushReplacement(AppRoutes.managerTracking);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Add Vehicle & Checkpoints')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('add_vehicle_plate_field'),
                controller: _vehiclePlateController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Plate',
                  prefixIcon: Icon(Icons.local_shipping_outlined),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('add_driver_number_field'),
                controller: _driverNumberController,
                decoration: const InputDecoration(
                  labelText: 'Driver Number / ID',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('add_checkpoint_count_field'),
                controller: _checkpointCountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: _onCheckpointCountChanged,
                decoration: const InputDecoration(
                  labelText: 'Number of Checkpoints (N)',
                  prefixIcon: Icon(Icons.format_list_numbered),
                ),
              ),
              const SizedBox(height: 16),
              if (_checkpointControllers.isNotEmpty) ...[
                Text(
                  'Checkpoints (${_checkpointControllers.length})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _checkpointControllers.length,
                  itemBuilder: (context, index) {
                    final item = _checkpointControllers[index];
                    return Card(
                      key: Key('checkpoint_form_card_$index'),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Checkpoint ${index + 1}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              key: Key('checkpoint_place_field_$index'),
                              controller: item.placeNameController,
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
                                    key: Key('checkpoint_time_button_$index'),
                                    onPressed: () async {
                                      final picked = await _pick24HourTime(
                                        initialTime: item.estimatedTime,
                                      );
                                      if (picked != null && mounted) {
                                        setState(() {
                                          item.estimatedTime = picked;
                                        });
                                      }
                                    },
                                    icon: const Icon(Icons.access_time),
                                    label: Text(
                                      item.estimatedTime == null
                                          ? 'Estimated Time (Optional, 24-hr)'
                                          : 'Est. Time: ${formatTime24(item.estimatedTime)}',
                                    ),
                                  ),
                                ),
                                if (item.estimatedTime != null) ...[
                                  const SizedBox(width: 8),
                                  IconButton(
                                    tooltip: 'Clear time',
                                    onPressed: () {
                                      setState(() {
                                        item.estimatedTime = null;
                                      });
                                    },
                                    icon: const Icon(Icons.clear),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            const CheckboxListTile(
                              value: false,
                              onChanged: null,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('Reached Checkpoint'),
                              subtitle: Text('Driver-only control (preview)'),
                            ),
                            const CheckboxListTile(
                              value: false,
                              onChanged: null,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('Delay Occurred'),
                              subtitle: Text('Driver-only control (preview)'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  key: const Key('final_estimated_time_tile'),
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Final Estimated Time (24-hr)'),
                  subtitle: Text(
                    _finalEstimatedTime == null
                        ? 'Tap to pick 24-hour arrival time'
                        : formatTime24(_finalEstimatedTime),
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () async {
                    final picked = await _pick24HourTime(
                      initialTime: _finalEstimatedTime,
                    );
                    if (picked != null && mounted) {
                      setState(() {
                        _finalEstimatedTime = picked;
                      });
                    }
                  },
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('create_route_button'),
                onPressed: _handleCreate,
                child: const Text('Create'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
