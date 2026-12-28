import '../../domain/entities/inspector_profile.dart';

/// JSON serialization model for the backend's `UserProfileResponse` DTO.
class UserProfileModel {
  const UserProfileModel({
    required this.id,
    required this.identification,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.phone,
    required this.role,
    required this.active,
    required this.mustChangePassword,
  });

  final int id;
  final String identification;
  final String firstName;
  final String lastName;
  final String email;
  final String? phone;
  final String role;
  final bool active;
  final bool mustChangePassword;

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    if (rawId is! num) {
      throw const FormatException('Missing or invalid "id" in user profile.');
    }

    return UserProfileModel(
      id: rawId.toInt(),
      identification: _requireString(json, 'identification'),
      firstName: _requireString(json, 'firstName'),
      lastName: _requireString(json, 'lastName'),
      email: _requireString(json, 'email'),
      phone: json['phone']?.toString(),
      role: _requireString(json, 'role'),
      active: _requireBool(json, 'active'),
      mustChangePassword: _requireBool(json, 'mustChangePassword'),
    );
  }

  factory UserProfileModel.fromEntity(InspectorProfile entity) {
    return UserProfileModel(
      id: entity.id,
      identification: entity.identification,
      firstName: entity.firstName,
      lastName: entity.lastName,
      email: entity.email,
      phone: entity.phone,
      role: entity.role,
      active: entity.active,
      mustChangePassword: entity.mustChangePassword,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'identification': identification,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'phone': phone,
      'role': role,
      'active': active,
      'mustChangePassword': mustChangePassword,
    };
  }

  InspectorProfile toEntity() {
    return InspectorProfile(
      id: id,
      identification: identification,
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
      role: role,
      active: active,
      mustChangePassword: mustChangePassword,
    );
  }

  static String _requireString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Missing or invalid "$key" in user profile.');
    }
    return value;
  }

  static bool _requireBool(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! bool) {
      throw FormatException('Missing or invalid "$key" in user profile.');
    }
    return value;
  }
}
