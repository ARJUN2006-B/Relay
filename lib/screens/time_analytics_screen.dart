import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/vehicle_route.dart';
import '../providers/routes_provider.dart';
import '../utils/time_format.dart';

/// Manager analytics screen for searching routes and computing 24-hour delay totals.
class TimeAnalyticsScreen extends ConsumerStatefulWidget {
  const TimeAnalyticsScreen({super.key});

  @override
  ConsumerState<TimeAnalyticsScreen> createState() =>
      _TimeAnalyticsScreenState();
}

class _TimeAnalyticsScreenState extends ConsumerState<TimeAnalyticsScreen> {
  final _searchController = TextEditingController();
  String _activeQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _handleSearch() {
    setState(() {
      _activeQuery = _searchController.text.trim();
    });
  }

  VehicleRoute? _findMatchingRoute(List<VehicleRoute> routes, String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final route in routes) {
      if (route.vehiclePlate.trim().toLowerCase() == normalized ||
          route.driverNumber.trim().toLowerCase() == normalized) {
        return route;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final routes = ref.watch(routesProvider);
    final matchedRoute = _findMatchingRoute(routes, _activeQuery);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Time & Delay Analytics')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('analytics_search_field'),
                controller: _searchController,
                decoration: const InputDecoration(
                  labelText: 'Driver Number or Vehicle Plate',
                  prefixIcon: Icon(Icons.search),
                ),
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _handleSearch(),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('analytics_search_button'),
                onPressed: _handleSearch,
                icon: const Icon(Icons.analytics_outlined),
                label: const Text('Search'),
              ),
              const SizedBox(height: 20),
              if (_activeQuery.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Enter a driver number or vehicle plate and tap Search to view delay analytics.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else if (matchedRoute == null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No route found matching "$_activeQuery".',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                )
              else
                _AnalyticsResultSection(route: matchedRoute),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalyticsResultSection extends StatelessWidget {
  const _AnalyticsResultSection({required this.route});

  final VehicleRoute route;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final overallReachedMinutes = route.checkpoints.fold<int>(
      0,
      (sum, cp) => cp.reachedTime == null
          ? sum
          : sum + timeOfDayToMinutes(cp.reachedTime!),
    );
    final overallEstimatedMinutes = timeOfDayToMinutes(
      route.finalEstimatedTime,
    );
    final totalDelayMinutes = overallReachedMinutes - overallEstimatedMinutes;
    final formattedTotalDelay = formatMinutesToHHmm(totalDelayMinutes);

    final delayReasons = route.checkpoints
        .where(
          (cp) => cp.delayReason != null && cp.delayReason!.trim().isNotEmpty,
        )
        .toList();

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
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Delay Summary',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                _MetricRow(
                  label: 'Overall Reached Minutes',
                  value: '$overallReachedMinutes min',
                ),
                const SizedBox(height: 8),
                _MetricRow(
                  label: 'Overall Estimated Minutes',
                  value: '$overallEstimatedMinutes min',
                ),
                const Divider(height: 24),
                _MetricRow(
                  label: 'Total Delay (HH:mm)',
                  value: formattedTotalDelay,
                  valueKey: const Key('analytics_total_delay_value'),
                  highlight: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delay Reasons (${delayReasons.length})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                if (delayReasons.isEmpty)
                  Text(
                    'No delay reasons submitted.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  for (final cp in delayReasons)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.warning_amber_rounded,
                          color: theme.colorScheme.error,
                        ),
                        title: Text(cp.delayReason!.trim()),
                        subtitle: Text('Checkpoint: ${cp.placeName}'),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.valueKey,
    this.highlight = false,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: theme.textTheme.bodyMedium),
        Text(
          value,
          key: valueKey,
          style: (highlight
                  ? theme.textTheme.titleLarge
                  : theme.textTheme.titleSmall)
              ?.copyWith(
                fontWeight: FontWeight.bold,
                color: highlight ? theme.colorScheme.primary : null,
              ),
        ),
      ],
    );
  }
}
