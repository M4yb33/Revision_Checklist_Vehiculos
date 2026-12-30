import 'dart:convert';

/// Decodes the `exp` claim from a JWT payload on the client to enforce local
/// expiration checks during session restoration and offline usage.
///
/// Security note: this check only reads the unencrypted Base64URL payload to
/// prevent restoring or continuing an expired session offline. It NEVER verifies
/// cryptographic signatures and NEVER replaces backend JWT validation.
class JwtExpirationDecoder {
  JwtExpirationDecoder._();

  /// Extracts the UTC expiration timestamp from a JWT `exp` claim (Unix seconds).
  ///
  /// Returns `null` if the token is malformed or does not contain a numeric `exp`.
  static DateTime? extractExpirationUtc(String token) {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final parts = trimmed.split('.');
    if (parts.length != 3 || parts[1].isEmpty) {
      return null;
    }

    try {
      final normalized = base64Url.normalize(parts[1]);
      final payloadBytes = base64Url.decode(normalized);
      final decoded = jsonDecode(utf8.decode(payloadBytes));
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final exp = decoded['exp'];
      if (exp is int) {
        return DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true);
      }
      if (exp is num) {
        return DateTime.fromMillisecondsSinceEpoch(
          (exp * 1000).round(),
          isUtc: true,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Returns `true` when the token is malformed, lacks `exp`, or its UTC
  /// expiration is at or before [now].
  ///
  /// Both timestamps are compared in UTC so local timezone offsets cannot
  /// falsely extend or shorten session lifetime. Malformed tokens fail closed.
  static bool isExpired(String token, {DateTime? now}) {
    final expiresAtUtc = extractExpirationUtc(token);
    if (expiresAtUtc == null) {
      return true;
    }
    final currentUtc = (now ?? DateTime.now()).toUtc();
    return !currentUtc.isBefore(expiresAtUtc);
  }

  /// Returns the remaining validity duration, or [Duration.zero] if expired/invalid.
  static Duration remainingDuration(String token, {DateTime? now}) {
    final expiresAtUtc = extractExpirationUtc(token);
    if (expiresAtUtc == null) {
      return Duration.zero;
    }
    final currentUtc = (now ?? DateTime.now()).toUtc();
    final diff = expiresAtUtc.difference(currentUtc);
    return diff.isNegative ? Duration.zero : diff;
  }
}
