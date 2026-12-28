import 'package:flutter/foundation.dart';

/// API base URL and timeout configuration across mobile, desktop, and web platforms.
class ApiConstants {
  ApiConstants._();

  /// Optional compile-time override passed via `--dart-define=API_BASE_URL=...`.
  /// Required when running on physical Android or iOS devices against a LAN host.
  static const String configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static const String androidEmulatorBaseUrl = 'http://10.0.2.2:8080/api/v1';
  static const String localhostBaseUrl = 'http://localhost:8080/api/v1';

  /// Resolves the appropriate API base URL for the current runtime platform.
  ///
  /// Priority:
  /// 1. Explicit `--dart-define=API_BASE_URL` (physical devices / staging / prod).
  /// 2. Web → `http://localhost:8080/api/v1`.
  /// 3. Android (emulator default) → `http://10.0.2.2:8080/api/v1`.
  /// 4. iOS simulator and desktop platforms → `http://localhost:8080/api/v1`.
  static String resolveBaseUrl({
    String? configuredOverride,
    bool? isWebOverride,
    TargetPlatform? platformOverride,
  }) {
    final explicit = (configuredOverride ?? configuredBaseUrl).trim();
    if (explicit.isNotEmpty) {
      return explicit;
    }

    final isWeb = isWebOverride ?? kIsWeb;
    if (isWeb) {
      return localhostBaseUrl;
    }

    final platform = platformOverride ?? defaultTargetPlatform;
    return switch (platform) {
      TargetPlatform.android => androidEmulatorBaseUrl,
      TargetPlatform.iOS ||
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia =>
        localhostBaseUrl,
    };
  }

  static String get baseUrl => resolveBaseUrl();

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration sendTimeout = Duration(seconds: 20);
}
