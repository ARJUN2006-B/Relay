import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../router/app_router.dart';

/// Authentication login screen with role-based navigation and conditional Admin PIN.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _adminPinController = TextEditingController();

  UserRole _selectedRole = UserRole.driver;
  bool _roleManuallySelected = false;
  bool _obscurePassword = true;
  bool _obscureAdminPin = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _adminPinController.dispose();
    super.dispose();
  }

  bool get _isAdminSelectedOrMatched {
    if (_selectedRole == UserRole.admin) return true;
    final matched = ref
        .read(authProvider.notifier)
        .findByUsername(_usernameController.text);
    return matched?.role == UserRole.admin;
  }

  void _onUsernameChanged(String value) {
    final matched = ref.read(authProvider.notifier).findByUsername(value);
    if (matched != null && !_roleManuallySelected) {
      setState(() {
        _selectedRole = matched.role;
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _handleLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final error = await ref.read(authProvider.notifier).login(
          username: _usernameController.text.trim(),
          password: _passwordController.text,
          expectedRole: _roleManuallySelected ? _selectedRole : null,
          adminPin: _isAdminSelectedOrMatched
              ? _adminPinController.text.trim()
              : null,
        );

    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    final user = ref.read(authProvider).currentUser;
    if (user != null) {
      context.go(AppRoutes.homeForRole(user.role));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showAdminPin = _isAdminSelectedOrMatched;

    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.local_shipping_rounded,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Fleet Checkpoint Tracker',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Role',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<UserRole>(
                    segments: const [
                      ButtonSegment(
                        value: UserRole.driver,
                        label: Text('Driver'),
                        icon: Icon(Icons.directions_car_outlined),
                      ),
                      ButtonSegment(
                        value: UserRole.manager,
                        label: Text('Manager'),
                        icon: Icon(Icons.manage_accounts_outlined),
                      ),
                      ButtonSegment(
                        value: UserRole.admin,
                        label: Text('Admin'),
                        icon: Icon(Icons.admin_panel_settings_outlined),
                      ),
                    ],
                    selected: {_selectedRole},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _selectedRole = selection.first;
                        _roleManuallySelected = true;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _usernameController,
                    onChanged: _onUsernameChanged,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter your username';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    textInputAction: showAdminPin
                        ? TextInputAction.next
                        : TextInputAction.done,
                    onFieldSubmitted: (_) {
                      if (!showAdminPin) _handleLogin();
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your password';
                      }
                      return null;
                    },
                  ),
                  if (showAdminPin) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _adminPinController,
                      obscureText: _obscureAdminPin,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Admin PIN',
                        prefixIcon: const Icon(Icons.pin_outlined),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(
                              () => _obscureAdminPin = !_obscureAdminPin,
                            );
                          },
                          icon: Icon(
                            _obscureAdminPin
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _handleLogin(),
                      validator: (value) {
                        if (showAdminPin &&
                            (value == null || value.trim().isEmpty)) {
                          return 'Admin PIN is required';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _handleLogin,
                    child: const Text('Log In'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.go(AppRoutes.signup),
                    child: const Text("Don't have an account? Sign Up"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
