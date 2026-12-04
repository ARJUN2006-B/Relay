import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/routes_provider.dart';
import '../router/app_router.dart';
import '../widgets/custom_app_bar.dart';

/// Manager home dashboard providing navigation to tracking, editing, analytics,
/// and adding new vehicle routes.
class ManagerDashboardScreen extends ConsumerWidget {
  const ManagerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routeCount = ref.watch(routesProvider).length;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: const CustomAppBar(title: 'Manager Dashboard'),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add Vehicle & Checkpoints',
        onPressed: () => context.push(AppRoutes.addVehicleCheckpoints),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Fleet Operations ($routeCount ${routeCount == 1 ? 'route' : 'routes'})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              _DashboardBoxCard(
                key: const Key('manager_tracking_box'),
                title: 'Tracking Box',
                subtitle: 'View vehicle routes and read-only checkpoint progress',
                icon: Icons.track_changes_outlined,
                onTap: () => context.push(AppRoutes.managerTracking),
              ),
              const SizedBox(height: 12),
              _DashboardBoxCard(
                key: const Key('manager_edit_checkpoints_box'),
                title: 'Edit Checkpoints Box',
                subtitle: 'Update checkpoint names, times, or delete stops',
                icon: Icons.edit_location_alt_outlined,
                onTap: () => context.push(AppRoutes.editCheckpoints),
              ),
              const SizedBox(height: 12),
              _DashboardBoxCard(
                key: const Key('manager_time_delay_box'),
                title: 'Time & Delay Box',
                subtitle: 'Search driver/plate to calculate delays & reasons',
                icon: Icons.timer_outlined,
                onTap: () => context.push(AppRoutes.timeAnalytics),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardBoxCard extends StatelessWidget {
  const _DashboardBoxCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: theme.colorScheme.secondaryContainer,
                foregroundColor: theme.colorScheme.onSecondaryContainer,
                child: Icon(icon),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
