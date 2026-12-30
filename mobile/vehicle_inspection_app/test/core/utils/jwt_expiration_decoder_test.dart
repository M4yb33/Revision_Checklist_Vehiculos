import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/utils/jwt_expiration_decoder.dart';

String _buildTestJwt(Map<String, dynamic> payload) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final body = base64Url.encode(utf8.encode(jsonEncode(payload)));
  return '$header.$body.fake-signature';
}

void main() {
  test('extracts UTC expiration and validates non-expired token across timezones',
      () {
    final expUtc = DateTime.utc(2026, 12, 29, 20, 0, 0);
    final token = _buildTestJwt({
      'sub': '0100000017',
      'exp': expUtc.millisecondsSinceEpoch ~/ 1000,
    });

    expect(JwtExpirationDecoder.extractExpirationUtc(token), expUtc);

    // Local DateTime before expUtc (even if non-UTC offset) is valid
    final beforeUtc = DateTime.utc(2026, 12, 29, 19, 59, 0);
    expect(JwtExpirationDecoder.isExpired(token, now: beforeUtc.toLocal()),
        isFalse);
    expect(
      JwtExpirationDecoder.remainingDuration(token, now: beforeUtc),
      const Duration(minutes: 1),
    );
  });

  test('detects expired token at or after exp boundary', () {
    final expUtc = DateTime.utc(2026, 12, 29, 20, 0, 0);
    final token = _buildTestJwt({
      'sub': '0100000017',
      'exp': expUtc.millisecondsSinceEpoch ~/ 1000,
    });

    expect(JwtExpirationDecoder.isExpired(token, now: expUtc), isTrue);
    expect(
      JwtExpirationDecoder.isExpired(
        token,
        now: expUtc.add(const Duration(seconds: 1)),
      ),
      isTrue,
    );
    expect(
      JwtExpirationDecoder.remainingDuration(
        token,
        now: expUtc.add(const Duration(minutes: 5)),
      ),
      Duration.zero,
    );
  });

  test('treats malformed tokens or tokens without exp as expired', () {
    expect(JwtExpirationDecoder.isExpired(''), isTrue);
    expect(JwtExpirationDecoder.isExpired('not-a-jwt'), isTrue);
    expect(JwtExpirationDecoder.isExpired('a.!!!.c'), isTrue);
    expect(
      JwtExpirationDecoder.isExpired(_buildTestJwt({'sub': '0100000017'})),
      isTrue,
    );
  });
}
