import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../router/app_router.dart';

/// Reusable AppBar with a top-left profile [CircleAvatar] leading action
/// that navigates to [SettingsScreen] on tap.
class CustomAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const CustomAppBar({
    super.key,
    required this.title,
    this.actions,
    this.onAvatarTap,
  });

  final String title;
  final List<Widget>? actions;
  final VoidCallback? onAvatarTap;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  String _initialsFor(String? username) {
    final trimmed = username?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    return trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).currentUser;
    final initials = _initialsFor(user?.username);
    final colorScheme = Theme.of(context).colorScheme;

    return AppBar(
      title: Text(title),
      actions: actions,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: GestureDetector(
          key: const Key('custom_app_bar_avatar_gesture'),
          onTap: onAvatarTap ?? () => context.push(AppRoutes.settings),
          child: CircleAvatar(
            backgroundColor: colorScheme.primaryContainer,
            foregroundColor: colorScheme.onPrimaryContainer,
            child: initials.isNotEmpty
                ? Text(
                    initials,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  )
                : const Icon(Icons.person_outline),
          ),
        ),
      ),
    );
  }
}
