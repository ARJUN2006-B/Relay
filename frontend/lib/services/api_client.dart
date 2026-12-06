import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/checkpoint.dart';
import '../models/user.dart';
import '../models/vehicle_route.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        baseUrl = baseUrl ??
            const String.fromEnvironment(
              'API_BASE_URL',
              defaultValue: 'http://localhost:8080',
            );

  final http.Client _client;
  final String baseUrl;

  String? _accessToken;
  String? _refreshToken;

  bool get hasSession => _accessToken != null;

  void clearTokens() {
    _accessToken = null;
    _refreshToken = null;
  }

  Future<void> signUp(User user) async {
    final response = await _send(
      'POST',
      '/api/v1/auth/signup',
      authenticated: false,
      body: {
        'username': user.username.trim(),
        'email': user.email.trim(),
        'phone': user.phone.trim(),
        'password': user.password,
        'role': user.role.name.toUpperCase(),
        'driverId': user.driverId?.trim().isEmpty == true
            ? null
            : user.driverId?.trim(),
        'vehiclePlate': user.vehiclePlate.trim().isEmpty
            ? null
            : user.vehiclePlate.trim(),
        'adminPin': user.role == UserRole.admin
            ? user.adminPin?.trim()
            : null,
      },
    );
    _ensureSuccess(response);
  }

  Future<User> login({
    required String username,
    required String password,
    UserRole? expectedRole,
    String? adminPin,
  }) async {
    final response = await _send(
      'POST',
      '/api/v1/auth/login',
      authenticated: false,
      body: {
        'username': username.trim(),
        'password': password,
        if (expectedRole != null)
          'expectedRole': expectedRole.name.toUpperCase(),
        if (adminPin != null && adminPin.trim().isNotEmpty)
          'adminPin': adminPin.trim(),
      },
    );
    _ensureSuccess(response);

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    _accessToken = data['accessToken'] as String?;
    _refreshToken = data['refreshToken'] as String?;

    final userMap = data['user'] as Map<String, dynamic>;
    return _userFromJson(userMap, password: password, adminPin: adminPin);
  }

  Future<User> updateProfile({
    required User currentUser,
    required String username,
    required String phone,
    required String email,
    required String password,
  }) async {
    final passwordChanged = password.isNotEmpty && password != currentUser.password;
    final response = await _send(
      'PUT',
      '/api/v1/users/me',
      body: {
        'username': username.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        if (passwordChanged) 'currentPassword': currentUser.password,
        if (passwordChanged) 'newPassword': password,
      },
    );
    _ensureSuccess(response);

    final userMap = jsonDecode(response.body) as Map<String, dynamic>;
    return _userFromJson(
      userMap,
      password: passwordChanged ? password : currentUser.password,
      adminPin: currentUser.adminPin,
    );
  }

  Future<void> logout() async {
    try {
      if (_accessToken != null) {
        await _send(
          'POST',
          '/api/v1/auth/logout',
          body: _refreshToken != null ? {'refreshToken': _refreshToken} : null,
        );
      }
    } finally {
      clearTokens();
    }
  }

  Future<List<VehicleRoute>> fetchRoutes() async {
    final response = await _send('GET', '/api/v1/routes?size=100');
    _ensureSuccess(response);

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final content = (data['content'] as List<dynamic>? ?? const []);
    return content
        .map((item) => _routeFromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<VehicleRoute?> fetchMyRoute() async {
    final response = await _send('GET', '/api/v1/routes/my-route');
    if (response.statusCode == 404 || response.statusCode == 400) {
      return null;
    }
    _ensureSuccess(response);

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return _routeFromJson(data);
  }

  Future<VehicleRoute> createRoute(VehicleRoute route) async {
    final response = await _send(
      'POST',
      '/api/v1/routes',
      body: {
        'vehiclePlate': route.vehiclePlate.trim(),
        'driverNumber': route.driverNumber.trim(),
        'finalEstimatedTime': _formatTime(route.finalEstimatedTime),
        'checkpoints': [
          for (final cp in route.checkpoints)
            {
              'placeName': cp.placeName.trim(),
              if (cp.estimatedTime != null)
                'estimatedTime': _formatTime(cp.estimatedTime!),
            },
        ],
      },
    );
    _ensureSuccess(response);

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return _routeFromJson(data);
  }

  Future<Checkpoint> updateCheckpoint({
    required String routeId,
    required Checkpoint checkpoint,
  }) async {
    final response = await _send(
      'PUT',
      '/api/v1/routes/$routeId/checkpoints/${checkpoint.id}',
      body: {
        'placeName': checkpoint.placeName.trim(),
        'estimatedTime': checkpoint.estimatedTime != null
            ? _formatTime(checkpoint.estimatedTime!)
            : null,
      },
    );
    _ensureSuccess(response);

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return _checkpointFromJson(data);
  }

  Future<Checkpoint> updateCheckpointTracking({
    required String routeId,
    required Checkpoint checkpoint,
  }) async {
    final response = await _send(
      'PATCH',
      '/api/v1/routes/$routeId/checkpoints/${checkpoint.id}/tracking',
      body: {
        'isReached': checkpoint.isReached,
        'reachedTime': checkpoint.reachedTime != null
            ? _formatTime(checkpoint.reachedTime!)
            : null,
        'clearReachedTime': checkpoint.reachedTime == null,
        'isDelayed': checkpoint.isDelayed,
        'delayReason': checkpoint.isDelayed ? checkpoint.delayReason : null,
      },
    );
    _ensureSuccess(response);

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return _checkpointFromJson(data);
  }

  Future<void> deleteCheckpoint({
    required String routeId,
    required String checkpointId,
  }) async {
    final response = await _send(
      'DELETE',
      '/api/v1/routes/$routeId/checkpoints/$checkpointId',
    );
    _ensureSuccess(response);
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool retryOnUnauthorized = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (authenticated && _accessToken != null)
        'Authorization': 'Bearer $_accessToken',
    };
    final encodedBody = body != null ? jsonEncode(body) : null;

    late http.Response response;
    switch (method) {
      case 'GET':
        response = await _client.get(uri, headers: headers);
      case 'POST':
        response = await _client.post(uri, headers: headers, body: encodedBody);
      case 'PUT':
        response = await _client.put(uri, headers: headers, body: encodedBody);
      case 'PATCH':
        response = await _client.patch(uri, headers: headers, body: encodedBody);
      case 'DELETE':
        response = await _client.delete(uri, headers: headers);
      default:
        throw ArgumentError('Unsupported HTTP method: $method');
    }

    if (authenticated &&
        retryOnUnauthorized &&
        response.statusCode == 401 &&
        _refreshToken != null) {
      final refreshed = await _tryRefreshToken();
      if (refreshed) {
        return _send(
          method,
          path,
          body: body,
          authenticated: true,
          retryOnUnauthorized: false,
        );
      }
    }

    return response;
  }

  Future<bool> _tryRefreshToken() async {
    final token = _refreshToken;
    if (token == null) return false;

    final response = await _client.post(
      Uri.parse('$baseUrl/api/v1/auth/refresh'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'refreshToken': token}),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      _accessToken = data['accessToken'] as String?;
      _refreshToken = data['refreshToken'] as String?;
      return _accessToken != null;
    }

    clearTokens();
    return false;
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    String message = 'Request failed (${response.statusCode}).';
    if (response.body.isNotEmpty) {
      try {
        final json = jsonDecode(response.body);
        if (json is Map<String, dynamic>) {
          final errors = json['errors'];
          if (errors is Map && errors.isNotEmpty) {
            message = errors.values.first.toString();
          } else if (json['detail'] is String &&
              (json['detail'] as String).isNotEmpty) {
            message = json['detail'] as String;
          } else if (json['title'] is String &&
              (json['title'] as String).isNotEmpty) {
            message = json['title'] as String;
          }
        }
      } catch (_) {
        // Keep fallback message
      }
    }

    throw ApiException(message, statusCode: response.statusCode);
  }

  User _userFromJson(
    Map<String, dynamic> json, {
    required String password,
    String? adminPin,
  }) {
    final roleStr = (json['role'] as String? ?? 'DRIVER').toLowerCase();
    final role = UserRole.values.firstWhere(
      (r) => r.name.toLowerCase() == roleStr,
      orElse: () => UserRole.driver,
    );

    return User(
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      password: password,
      role: role,
      driverId: json['driverId'] as String?,
      vehiclePlate: json['vehiclePlate'] as String? ?? '',
      adminPin: adminPin,
    );
  }

  VehicleRoute _routeFromJson(Map<String, dynamic> json) {
    final checkpointsJson = json['checkpoints'] as List<dynamic>? ?? const [];
    return VehicleRoute(
      id: json['id'] as String?,
      vehiclePlate: json['vehiclePlate'] as String? ?? '',
      driverNumber: json['driverNumber'] as String? ?? '',
      finalEstimatedTime:
          _parseTime(json['finalEstimatedTime'] as String?) ??
              const TimeOfDay(hour: 0, minute: 0),
      checkpoints: checkpointsJson
          .map((item) => _checkpointFromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  Checkpoint _checkpointFromJson(Map<String, dynamic> json) {
    return Checkpoint(
      id: json['id'] as String? ?? '',
      placeName: json['placeName'] as String? ?? '',
      estimatedTime: _parseTime(json['estimatedTime'] as String?),
      reachedTime: _parseTime(json['reachedTime'] as String?),
      isReached: json['isReached'] as bool? ?? false,
      isDelayed: json['isDelayed'] as bool? ?? false,
      delayReason: json['delayReason'] as String?,
    );
  }

  String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  TimeOfDay? _parseTime(String? value) {
    if (value == null || value.isEmpty) return null;
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }
}

final apiClient = ApiClient();
