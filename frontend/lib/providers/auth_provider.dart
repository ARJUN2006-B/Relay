import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user.dart';

/// Holds the active authenticated user and the in-memory registered user store.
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

  /// Registers a new user in the local mock store.
  /// Returns an error message if validation fails, or `null` on success.
  String? signUp(User user) {
    final normalizedUsername = user.username.trim().toLowerCase();
    final exists = state.registeredUsers.any(
      (u) => u.username.trim().toLowerCase() == normalizedUsername,
    );
    if (exists) {
      return 'Username "${user.username.trim()}" is already registered.';
    }

    final cleanedUser = user.copyWith(
      username: user.username.trim(),
      email: user.email.trim(),
      phone: user.phone.trim(),
      driverId: user.driverId?.trim().isEmpty == true
          ? null
          : user.driverId?.trim(),
      clearDriverId: user.driverId?.trim().isEmpty == true,
      vehiclePlate: user.vehiclePlate.trim(),
      adminPin: user.role == UserRole.admin ? user.adminPin?.trim() : null,
      clearAdminPin: user.role != UserRole.admin,
    );

    state = state.copyWith(
      registeredUsers: [...state.registeredUsers, cleanedUser],
    );
    return null;
  }

  /// Looks up a registered user by username (case-insensitive).
  User? findByUsername(String username) {
    final normalized = username.trim().toLowerCase();
    for (final user in state.registeredUsers) {
      if (user.username.trim().toLowerCase() == normalized) {
        return user;
      }
    }
    return null;
  }

  /// Validates credentials (and admin PIN when applicable) and logs in.
  /// Returns an error message on failure, or `null` on success.
  String? login({
    required String username,
    required String password,
    UserRole? expectedRole,
    String? adminPin,
  }) {
    final user = findByUsername(username);
    if (user == null || user.password != password) {
      return 'Invalid username or password.';
    }

    if (expectedRole != null && user.role != expectedRole) {
      return 'Account belongs to ${user.role.label}, not ${expectedRole.label}.';
    }

    if (user.role == UserRole.admin) {
      if (adminPin == null || adminPin.trim() != (user.adminPin ?? '')) {
        return 'Invalid Admin PIN.';
      }
    }

    state = state.copyWith(currentUser: user);
    return null;
  }

  /// Updates profile fields of the currently signed-in user.
  String? updateCurrentUser({
    required String username,
    required String phone,
    required String email,
    required String password,
  }) {
    final current = state.currentUser;
    if (current == null) return 'No active session.';

    final nextUsername = username.trim();
    final duplicate = state.registeredUsers.any(
      (u) =>
          u.username.trim().toLowerCase() == nextUsername.toLowerCase() &&
          u.username.trim().toLowerCase() !=
              current.username.trim().toLowerCase(),
    );
    if (duplicate) {
      return 'Username "$nextUsername" is already taken.';
    }

    final updated = current.copyWith(
      username: nextUsername,
      phone: phone.trim(),
      email: email.trim(),
      password: password,
    );

    final updatedUsers = state.registeredUsers.map((u) {
      if (u.username.trim().toLowerCase() ==
          current.username.trim().toLowerCase()) {
        return updated;
      }
      return u;
    }).toList();

    state = state.copyWith(
      currentUser: updated,
      registeredUsers: updatedUsers,
    );
    return null;
  }

  /// Clears the active user session.
  void logout() {
    state = state.copyWith(clearCurrentUser: true);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
