import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/secure_token_storage.dart';
import '../../models/user_profile_model.dart';

/// Contract for persisting local authentication data.
///
/// JWT tokens are stored exclusively in [TokenStorage]; non-sensitive inspector profile data
/// is cached in [SharedPreferences]. Passwords must never be persisted.
abstract interface class AuthLocalDataSource {
  Future<void> saveToken(String token);

  Future<String?> readToken();

  Future<bool> hasToken();

  Future<void> saveCachedProfile(UserProfileModel profile);

  Future<UserProfileModel?> readCachedProfile();

  /// Updates the cached profile flag when the backend reports `PASSWORD_CHANGE_REQUIRED`.
  Future<void> markPasswordChangeRequired();

  /// Deletes only the JWT and cached profile, preserving SQLite tables and `sync_queue`.
  Future<void> clearAuthData();
}

/// Default local auth store that separates sensitive and non-sensitive data:
/// - JWT access token -> [TokenStorage] (encrypted platform storage).
/// - Inspector profile -> [SharedPreferences] (non-sensitive display cache for
///   offline startup).
///
/// Never stores passwords and never modifies SQLite tables or `sync_queue`.
class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  AuthLocalDataSourceImpl({
    required TokenStorage tokenStorage,
    Future<SharedPreferences> Function()? preferencesProvider,
  })  : _tokenStorage = tokenStorage,
        _preferencesProvider =
            preferencesProvider ?? SharedPreferences.getInstance;

  static const String cachedProfileKey = 'auth_cached_profile';

  final TokenStorage _tokenStorage;
  final Future<SharedPreferences> Function() _preferencesProvider;

  @override
  Future<void> saveToken(String token) {
    return _tokenStorage.saveToken(token);
  }

  @override
  Future<String?> readToken() {
    return _tokenStorage.readToken();
  }

  @override
  Future<bool> hasToken() {
    return _tokenStorage.hasToken();
  }

  @override
  Future<void> saveCachedProfile(UserProfileModel profile) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(cachedProfileKey, jsonEncode(profile.toJson()));
  }

  @override
  Future<UserProfileModel?> readCachedProfile() async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(cachedProfileKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        await prefs.remove(cachedProfileKey);
        return null;
      }
      return UserProfileModel.fromJson(decoded);
    } on FormatException {
      await prefs.remove(cachedProfileKey);
      return null;
    }
  }

  @override
  Future<void> markPasswordChangeRequired() async {
    final cached = await readCachedProfile();
    if (cached == null || cached.mustChangePassword) {
      return;
    }
    final updated = UserProfileModel(
      id: cached.id,
      identification: cached.identification,
      firstName: cached.firstName,
      lastName: cached.lastName,
      email: cached.email,
      phone: cached.phone,
      role: cached.role,
      active: cached.active,
      mustChangePassword: true,
    );
    await saveCachedProfile(updated);
  }

  /// Removes only authentication data (JWT and cached profile).
  ///
  /// Operational SQLite data and pending `sync_queue` items are preserved so
  /// offline work is never lost on logout or session expiration.
  @override
  Future<void> clearAuthData() async {
    await _tokenStorage.deleteToken();
    final prefs = await _preferencesProvider();
    await prefs.remove(cachedProfileKey);
  }
}

/// In-memory authentication store used by unit/widget tests and strict-session
/// scenarios where persistence across restarts is intentionally disabled.
///
/// Keeps both the JWT and profile in RAM and never touches SQLite or `sync_queue`.
class InMemoryAuthLocalDataSource implements AuthLocalDataSource {
  InMemoryAuthLocalDataSource({required TokenStorage tokenStorage})
      : _tokenStorage = tokenStorage;

  final TokenStorage _tokenStorage;
  UserProfileModel? _profile;

  @override
  Future<void> saveToken(String token) => _tokenStorage.saveToken(token);

  @override
  Future<String?> readToken() => _tokenStorage.readToken();

  @override
  Future<bool> hasToken() => _tokenStorage.hasToken();

  @override
  Future<void> saveCachedProfile(UserProfileModel profile) async {
    _profile = profile;
  }

  @override
  Future<UserProfileModel?> readCachedProfile() async => _profile;

  @override
  Future<void> markPasswordChangeRequired() async {
    final current = _profile;
    if (current == null || current.mustChangePassword) {
      return;
    }
    _profile = UserProfileModel(
      id: current.id,
      identification: current.identification,
      firstName: current.firstName,
      lastName: current.lastName,
      email: current.email,
      phone: current.phone,
      role: current.role,
      active: current.active,
      mustChangePassword: true,
    );
  }

  /// Removes only authentication data (JWT and cached profile).
  ///
  /// Operational SQLite data and pending `sync_queue` items are preserved so
  /// offline work is never lost on logout or session expiration.
  @override
  Future<void> clearAuthData() async {
    await _tokenStorage.deleteToken();
    _profile = null;
  }
}
