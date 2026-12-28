import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Contract for persisting the JWT access token in platform-secure storage.
///
/// Passwords must never be stored through this interface.
abstract interface class TokenStorage {
  Future<void> saveToken(String token);

  Future<String?> readToken();

  Future<void> deleteToken();

  Future<bool> hasToken();
}

/// Stores the JWT access token using [FlutterSecureStorage] (Android Keystore / iOS Keychain).
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  static const String tokenKey = 'auth_access_token';

  final FlutterSecureStorage _storage;

  @override
  Future<void> saveToken(String token) async {
    final normalized = token.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('Access token must not be empty.');
    }
    await _storage.write(key: tokenKey, value: normalized);
  }

  @override
  Future<String?> readToken() async {
    final value = await _storage.read(key: tokenKey);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim();
  }

  @override
  Future<void> deleteToken() {
    return _storage.delete(key: tokenKey);
  }

  @override
  Future<bool> hasToken() async {
    final token = await readToken();
    return token != null;
  }
}

/// Strictly volatile in-memory token storage.
///
/// Never persists the JWT to disk, SharedPreferences, SQLite, or secure storage,
/// ensuring re-authentication is always required on restart or backgrounding.
class MemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> saveToken(String token) async {
    final normalized = token.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('Access token must not be empty.');
    }
    _token = normalized;
  }

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> deleteToken() async {
    _token = null;
  }

  @override
  Future<bool> hasToken() async => _token != null && _token!.isNotEmpty;
}
