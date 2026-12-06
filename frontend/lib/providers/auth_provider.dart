import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user.dart';
import '../services/api_client.dart';
import 'routes_provider.dart';

/// Holds the active authenticated user and cached session users.
class AuthState {
  const AuthState({
    this.currentUser,
    this.registeredUsers = const [],
  });

  final User? currentUser;
  final List<User> registeredUsers;

  bool get isAuthenticated => currentUser != null;

  AuthState copyWith({
    User? currentUser,
    bool clearCurrentUser = false,
    List<User>? registeredUsers,
  }) {
    return AuthState(
      currentUser: clearCurrentUser ? null : (currentUser ?? this.currentUser),
      registeredUsers: registeredUsers ?? this.registeredUsers,
    );
  }
}

/// Manages authentication, registration, profile updates, and session state.
class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState();

  /// Registers a new user on the backend.
  /// Returns an error message if validation fails, or `null` on success.
  Future<String?> signUp(User user) async {
    try {
      await apiClient.signUp(user);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to reach server. Please ensure the backend is running.';
    }
  }

  /// Looks up a cached user by username (case-insensitive).
  User? findByUsername(String username) {
    final normalized = username.trim().toLowerCase();
    for (final user in state.registeredUsers) {
      if (user.username.trim().toLowerCase() == normalized) {
        return user;
      }
    }
    return null;
  }

  /// Validates credentials (and admin PIN when applicable) against the backend and logs in.
  /// Returns an error message on failure, or `null` on success.
  Future<String?> login({
    required String username,
    required String password,
    UserRole? expectedRole,
    String? adminPin,
  }) async {
    try {
      final user = await apiClient.login(
        username: username,
        password: password,
        expectedRole: expectedRole,
        adminPin: adminPin,
      );
      state = state.copyWith(currentUser: user);
      await ref.read(routesProvider.notifier).loadRoutesForRole(user.role);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to reach server. Please ensure the backend is running.';
    }
  }

  /// Updates profile fields of the currently signed-in user on the backend.
  Future<String?> updateCurrentUser({
    required String username,
    required String phone,
    required String email,
    required String password,
  }) async {
    final current = state.currentUser;
    if (current == null) return 'No active session.';

    try {
      final updated = await apiClient.updateProfile(
        currentUser: current,
        username: username,
        phone: phone,
        email: email,
        password: password,
      );
      state = state.copyWith(currentUser: updated);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to reach server. Please ensure the backend is running.';
    }
  }

  /// Clears the active user session and revokes tokens on the backend.
  Future<void> logout() async {
    try {
      await apiClient.logout();
    } catch (_) {
      apiClient.clearTokens();
    }
    ref.read(routesProvider.notifier).clear();
    state = state.copyWith(clearCurrentUser: true);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
