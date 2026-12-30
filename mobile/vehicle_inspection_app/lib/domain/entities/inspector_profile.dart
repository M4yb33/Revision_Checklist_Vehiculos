/// Authenticated inspector profile returned by the backend.
///
/// Pure domain entity independent of transport, storage, and UI frameworks.
class InspectorProfile {
  const InspectorProfile({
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

  String get fullName => '$firstName $lastName'.trim();

  InspectorProfile copyWith({
    int? id,
    String? identification,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    bool clearPhone = false,
    String? role,
    bool? active,
    bool? mustChangePassword,
  }) {
    return InspectorProfile(
      id: id ?? this.id,
      identification: identification ?? this.identification,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: clearPhone ? null : (phone ?? this.phone),
      role: role ?? this.role,
      active: active ?? this.active,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is InspectorProfile &&
        other.id == id &&
        other.identification == identification &&
        other.firstName == firstName &&
        other.lastName == lastName &&
        other.email == email &&
        other.phone == phone &&
        other.role == role &&
        other.active == active &&
        other.mustChangePassword == mustChangePassword;
  }

  @override
  int get hashCode => Object.hash(
        id,
        identification,
        firstName,
        lastName,
        email,
        phone,
        role,
        active,
        mustChangePassword,
      );
}
