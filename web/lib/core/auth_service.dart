import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';

// ---------------------------------------------------------------------------
// Models (match the Login API documentation)
// ---------------------------------------------------------------------------

/// The organization of a client user. Admins have none.
class ClientOrg {
  const ClientOrg({
    required this.id,
    required this.name,
    this.status,
    this.contactNumber,
    this.logoUrl,
  });

  final int id;
  final String name;
  final String? status;
  final String? contactNumber;
  final String? logoUrl;

  factory ClientOrg.fromJson(Map<String, dynamic> j) => ClientOrg(
    id: (j['id'] as num).toInt(),
    name: j['name'] as String,
    status: j['status'] as String?,
    contactNumber: j['contact_number'] as String?,
    logoUrl: j['logo_url'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'status': status,
    'contact_number': contactNumber,
    'logo_url': logoUrl,
  };
}

/// A logged-in web user: an admin or a client.
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.role,
    required this.status,
    this.clientId,
    this.profileImg,
    this.client,
  });

  final int id;
  final int? clientId; // null for admins
  final String email;
  final String role; // 'admin' or 'client'
  final String status;
  final String? profileImg;
  final ClientOrg? client; // null for admins

  bool get isAdmin => role == 'admin';
  bool get isClient => role == 'client';

  /// The users table has no personal name. Clients show their organization
  /// name, and admins show their email.
  String get displayName => client?.name ?? email;

  /// One letter for the avatar.
  String get initial =>
      displayName.isEmpty ? '?' : displayName[0].toUpperCase();

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
    id: (j['id'] as num).toInt(),
    clientId: (j['client_id'] as num?)?.toInt(),
    email: j['email'] as String,
    role: j['role'] as String,
    status: (j['status'] as String?) ?? 'active',
    profileImg: j['profile_img'] as String?,
    client: j['client'] is Map<String, dynamic>
        ? ClientOrg.fromJson(j['client'] as Map<String, dynamic>)
        : null,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'client_id': clientId,
    'email': email,
    'role': role,
    'status': status,
    'profile_img': profileImg,
    'client': client?.toJson(),
  };
}

// ---------------------------------------------------------------------------
// Auth service
// ---------------------------------------------------------------------------

/// Login, logout and the saved session for admins and clients.
///
/// Field officers do NOT use this. They log in with a token on the mobile app.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';

  final ApiClient _api = ApiClient.instance;

  /// The logged-in user, or null. Widgets can listen to this.
  final ValueNotifier<AppUser?> user = ValueNotifier<AppUser?>(null);

  bool get isLoggedIn => user.value != null && _api.token != null;

  /// Where each role lands after login.
  /// TODO: change these if your route names are different.
  String homeRouteFor(AppUser u) => u.isAdmin ? '/admin' : '/dashboard';

  /// Call once at startup, before runApp. Loads the saved session and checks
  /// it with the server. A 401 ends the session. If the server cannot be
  /// reached, the saved session is kept.
  Future<void> restore() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      final raw = await _storage.read(key: _userKey);
      if (token == null || raw == null) return;

      _api.token = token;
      user.value = AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await clearSession();
      return;
    }

    try {
      final res = await _api.get('/me');
      final data = res['data'];
      // TODO: check the shape of GET /me. This accepts {data: user} and
      // {data: {user: ...}}.
      if (data is Map<String, dynamic>) {
        final map = data['user'] is Map<String, dynamic>
            ? data['user'] as Map<String, dynamic>
            : data;
        final fresh = AppUser.fromJson(map);
        user.value = fresh;
        await _save(_api.token!, fresh);
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized) await clearSession();
      // Other errors (no connection, server down): keep the saved session.
    } catch (_) {
      // Unexpected response shape: keep the saved session.
    }
  }

  /// Logs in an admin or a client.
  ///
  /// Throws [ApiException] for a wrong email or password (422), a pending,
  /// rejected or deactivated account (403, with the reason in the message),
  /// or no connection. Show `e.message` to the user.
  ///
  /// With [remember] true the session is saved on this device, so a page
  /// refresh or a restart keeps the user logged in. With false the session
  /// lives in memory only, and the user logs in again after a refresh.
  Future<AppUser> login(
    String email,
    String password, {
    bool remember = true,
  }) async {
    final res = await _api.post(
      '/login',
      body: {'email': email.trim(), 'password': password},
    );

    final AppUser loggedIn;
    final String token;
    try {
      final data = res['data'] as Map<String, dynamic>;
      loggedIn = AppUser.fromJson(data['user'] as Map<String, dynamic>);
      token = data['token'] as String;
    } catch (_) {
      throw ApiException(500, 'Unexpected response from the server.');
    }

    if (!loggedIn.isAdmin && !loggedIn.isClient) {
      throw ApiException(403, 'This account cannot log in on the web app.');
    }

    _api.token = token;
    if (remember) {
      await _save(token, loggedIn);
    } else {
      await _deleteSaved(); // do not leave an older saved session behind
    }
    user.value = loggedIn;
    return loggedIn;
  }

  /// Ends the session on the server (best effort) and on this device.
  Future<void> logout() async {
    try {
      await _api.post('/logout');
    } catch (_) {
      // Even if the server cannot be reached, log out on this device.
    }
    await clearSession();
  }

  /// Removes the saved session on this device only.
  Future<void> clearSession() async {
    _api.token = null;
    user.value = null;
    await _deleteSaved();
  }

  /// Removes the saved session from device storage only.
  Future<void> _deleteSaved() async {
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (_) {}
  }

  Future<void> _save(String token, AppUser u) async {
    try {
      await _storage.write(key: _tokenKey, value: token);
      await _storage.write(key: _userKey, value: jsonEncode(u.toJson()));
    } catch (e) {
      // The session still works until the page is closed.
      debugPrint('Could not save the session: $e');
    }
  }
}
