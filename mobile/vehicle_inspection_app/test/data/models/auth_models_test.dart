import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/data/models/login_response_model.dart';
import 'package:vehicle_inspection_app/data/models/user_profile_model.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';

void main() {
  group('UserProfileModel', () {
    test('parses and serializes full backend UserProfileResponse JSON', () {
      const json = <String, dynamic>{
        'id': 1,
        'identification': '0100000017',
        'firstName': 'Carlos Andres',
        'lastName': 'Mendoza Paredes',
        'email': 'inspector1@empresa.local',
        'phone': '0991112233',
        'role': 'INSPECTOR',
        'active': true,
        'mustChangePassword': false,
      };

      final model = UserProfileModel.fromJson(json);
      final entity = model.toEntity();

      expect(entity.id, 1);
      expect(entity.identification, '0100000017');
      expect(entity.fullName, 'Carlos Andres Mendoza Paredes');
      expect(entity.email, 'inspector1@empresa.local');
      expect(entity.phone, '0991112233');
      expect(entity.role, 'INSPECTOR');
      expect(entity.active, isTrue);
      expect(entity.mustChangePassword, isFalse);
      expect(model.toJson(), json);
    });

    test('handles nullable phone and mustChangePassword = true', () {
      const json = <String, dynamic>{
        'id': 2,
        'identification': '0100000025',
        'firstName': 'Maria Fernanda',
        'lastName': 'Salazar Vera',
        'email': 'inspector2@empresa.local',
        'phone': null,
        'role': 'INSPECTOR',
        'active': true,
        'mustChangePassword': true,
      };

      final model = UserProfileModel.fromJson(json);

      expect(model.phone, isNull);
      expect(model.mustChangePassword, isTrue);
    });

    test('throws FormatException when required fields are missing', () {
      expect(
        () => UserProfileModel.fromJson({'id': 1}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('LoginResponseModel & AuthSession', () {
    test('maps LoginResponse JSON to authenticated AuthSession with expiration', () {
      final now = DateTime.utc(2026, 12, 28, 10, 0, 0);
      const json = <String, dynamic>{
        'accessToken': 'jwt-token-sample',
        'tokenType': 'Bearer',
        'expiresIn': 43200,
        'user': {
          'id': 1,
          'identification': '0100000017',
          'firstName': 'Carlos Andres',
          'lastName': 'Mendoza Paredes',
          'email': 'inspector1@empresa.local',
          'phone': '0991112233',
          'role': 'INSPECTOR',
          'active': true,
          'mustChangePassword': false,
        },
      };

      final model = LoginResponseModel.fromJson(json);
      final session = model.toAuthSession(now: now);

      expect(model.accessToken, 'jwt-token-sample');
      expect(model.tokenType, 'Bearer');
      expect(model.expiresIn, 43200);
      expect(session.status, AuthSessionStatus.authenticated);
      expect(session.requiresPasswordChange, isFalse);
      expect(session.expiresInSeconds, 43200);
      expect(session.expiresAt, DateTime.utc(2026, 12, 28, 22, 0, 0));
    });

    test('enforces passwordChangeRequired status whenever mustChangePassword is true', () {
      final profile = UserProfileModel.fromJson(const {
        'id': 3,
        'identification': '1700000019',
        'firstName': 'Juan Carlos',
        'lastName': 'Perez Lopez',
        'email': 'juan@empresa.local',
        'phone': null,
        'role': 'INSPECTOR',
        'active': true,
        'mustChangePassword': true,
      }).toEntity();

      final session = AuthSession(
        profile: profile,
        status: AuthSessionStatus.offlineLimited,
      );

      expect(session.status, AuthSessionStatus.passwordChangeRequired);
      expect(session.requiresPasswordChange, isTrue);
      expect(session.isOffline, isFalse);
    });
  });
}
