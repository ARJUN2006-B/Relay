/// Roles supported for role-based authentication and routing.
enum UserRole {
  driver('Driver'),
  manager('Manager'),
  admin('Admin');

  const UserRole(this.label);

  final String label;
}

/// Frontend user account and session model.
class User {
  const User({
    required this.username,
    required this.email,
    required this.phone,
    required this.password,
    required this.role,
    this.driverId,
    required this.vehiclePlate,
    this.adminPin,
  });

  final String username;
  final String email;
  final String phone;
  final String password;
  final UserRole role;
  final String? driverId;
  final String vehiclePlate;
  final String? adminPin;

  User copyWith({
    String? username,
    String? email,
    String? phone,
    String? password,
    UserRole? role,
    String? driverId,
    bool clearDriverId = false,
    String? vehiclePlate,
    String? adminPin,
    bool clearAdminPin = false,
  }) {
    return User(
      username: username ?? this.username,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      password: password ?? this.password,
      role: role ?? this.role,
      driverId: clearDriverId ? null : (driverId ?? this.driverId),
      vehiclePlate: vehiclePlate ?? this.vehiclePlate,
      adminPin: clearAdminPin ? null : (adminPin ?? this.adminPin),
    );
  }
}
