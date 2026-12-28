import 'inspector_profile.dart';

/// Authentication state associated with an active [AuthSession].
enum AuthSessionStatus {
  /// Verified online session with full inspector access.
  authenticated,

  /// Inspector must change the temporary password before accessing protected features.
  passwordChangeRequired,

  /// Session restored locally without network access; limited to previously synced data.
  offlineLimited,
}

/// Represents the current inspector session and its expiration metadata when provided by the API.
class AuthSession {
  AuthSession({
    required this.profile,
    required AuthSessionStatus status,
    this.expiresInSeconds,
    this.expiresAt,
  }) : status = profile.mustChangePassword
            ? AuthSessionStatus.passwordChangeRequired
            : status;

  final InspectorProfile profile;
  final AuthSessionStatus status;

  /// Token lifetime in seconds as returned by `POST /auth/login` or `POST /auth/change-password`.
  final int? expiresInSeconds;

  /// Computed UTC expiration timestamp derived from [expiresInSeconds], when available.
  final DateTime? expiresAt;

  bool get requiresPasswordChange =>
      status == AuthSessionStatus.passwordChangeRequired ||
      profile.mustChangePassword;

  bool get isOffline => status == AuthSessionStatus.offlineLimited;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AuthSession &&
        other.profile == profile &&
        other.status == status &&
        other.expiresInSeconds == expiresInSeconds &&
        other.expiresAt == expiresAt;
  }

  @override
  int get hashCode => Object.hash(
        profile,
        status,
        expiresInSeconds,
        expiresAt,
      );
}
