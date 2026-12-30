import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Exception thrown when secure token persistence fails at the platform level.
class TokenStorageException implements Exception {
  const TokenStorageException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'TokenStorageException: $message';
}

/// Contract for persisting the JWT access token in platform-secure storage.
///
/// Passwords must never be stored through this interface.
abstract interface class TokenStorage {
  Future<void> saveToken(String token);

  Future<String?> readToken();

  Future<void> deleteToken();

  Future<bool> hasToken();
}

/// Persists the JWT access token in platform-managed secure storage.
///
/// Uses Android Keystore (EncryptedSharedPreferences), iOS Keychain, and
/// Web Crypto API (SubtleCrypto + localStorage in secure contexts such as
/// `localhost`). Passwords are never persisted here.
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
    try {
      await _storage.write(key: tokenKey, value: normalized);
    } catch (error) {
      throw TokenStorageException(
        'No se pudo guardar la sesión de forma segura en el dispositivo.',
        error,
      );
    }
  }

  @override
  Future<String?> readToken() async {
    try {
      final value = await _storage.read(key: tokenKey);
      if (value == null || value.trim().isEmpty) {
        return null;
      }
      return value.trim();
    } catch (_) {
      // Treat unreadable/corrupted secure storage entries as absent session so
      // startup never crashes and safely falls back to Login.
      return null;
    }
  }

  @override
  Future<void> deleteToken() async {
    try {
      await _storage.delete(key: tokenKey);
    } catch (_) {
      // Never leave logout stuck if the platform keystore rejects a delete call.
    }
  }

  @override
  Future<bool> hasToken() async {
    final token = await readToken();
    return token != null;
  }
}

/// Strictly volatile in-memory token storage (used in isolated unit/widget tests).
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
