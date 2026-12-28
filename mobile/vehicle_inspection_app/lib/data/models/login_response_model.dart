import '../../domain/entities/auth_session.dart';
import 'user_profile_model.dart';

/// JSON serialization model for the backend's `LoginResponse` DTO returned by
/// `POST /api/v1/auth/login` and `POST /api/v1/auth/change-password`.
class LoginResponseModel {
  const LoginResponseModel({
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
    required this.user,
  });

  final String accessToken;
  final String tokenType;
  final int expiresIn;
  final UserProfileModel user;

  factory LoginResponseModel.fromJson(Map<String, dynamic> json) {
    final rawToken = json['accessToken'];
    final rawTokenType = json['tokenType'];
    final rawExpiresIn = json['expiresIn'];
    final rawUser = json['user'];

    if (rawToken is! String || rawToken.trim().isEmpty) {
      throw const FormatException('Missing or invalid "accessToken" in login response.');
    }
    if (rawTokenType is! String || rawTokenType.trim().isEmpty) {
      throw const FormatException('Missing or invalid "tokenType" in login response.');
    }
    if (rawExpiresIn is! num || rawExpiresIn <= 0) {
      throw const FormatException('Missing or invalid "expiresIn" in login response.');
    }
    if (rawUser is! Map<String, dynamic>) {
      throw const FormatException('Missing or invalid "user" in login response.');
    }

    return LoginResponseModel(
      accessToken: rawToken.trim(),
      tokenType: rawTokenType.trim(),
      expiresIn: rawExpiresIn.toInt(),
      user: UserProfileModel.fromJson(rawUser),
    );
  }

  AuthSession toAuthSession({DateTime? now}) {
    final profile = user.toEntity();
    final issuedAt = (now ?? DateTime.now()).toUtc();
    return AuthSession(
      profile: profile,
      status: profile.mustChangePassword
          ? AuthSessionStatus.passwordChangeRequired
          : AuthSessionStatus.authenticated,
      expiresInSeconds: expiresIn,
      expiresAt: issuedAt.add(Duration(seconds: expiresIn)),
    );
  }
}
