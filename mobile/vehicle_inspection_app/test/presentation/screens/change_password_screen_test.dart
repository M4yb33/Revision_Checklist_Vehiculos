import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/app/routes/app_routes.dart';
import 'package:vehicle_inspection_app/core/network/api_error.dart';
import 'package:vehicle_inspection_app/core/network/api_exception.dart';
import 'package:vehicle_inspection_app/core/sync/pending_sync_counter.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';
import 'package:vehicle_inspection_app/domain/entities/inspector_profile.dart';
import 'package:vehicle_inspection_app/domain/repositories/auth_repository.dart';
import 'package:vehicle_inspection_app/main.dart';
import 'package:vehicle_inspection_app/presentation/providers/auth_provider.dart';

InspectorProfile _profile({required bool mustChangePassword}) {
  return InspectorProfile(
    id: 1,
    identification: '0100000017',
    firstName: 'Carlos Andres',
    lastName: 'Mendoza Paredes',
    email: 'inspector1@empresa.local',
    phone: '0991112233',
    role: 'INSPECTOR',
    active: true,
    mustChangePassword: mustChangePassword,
  );
}

class _FakePasswordRepository implements AuthRepository {
  Future<AuthSession> Function(String current, String next)? onChangePassword;

  @override
  Future<bool> hasStoredToken() async => true;

  @override
  Future<String?> getStoredToken() async => null;

  @override
  Future<InspectorProfile> getCurrentProfile() async =>
      _profile(mustChangePassword: true);

  @override
  Future<InspectorProfile?> getCachedProfile() async =>
      _profile(mustChangePassword: true);

  @override
  Future<InspectorProfile> updateProfile({
    required String email,
    String? phone,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (onChangePassword != null) {
      return onChangePassword!(currentPassword, newPassword);
    }
    return AuthSession(
      profile: _profile(mustChangePassword: false),
      status: AuthSessionStatus.authenticated,
      expiresInSeconds: 43200,
    );
  }

  @override
  Future<AuthSession> login({
    required String identification,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> logoutLocal() async {}
}

void main() {
  Future<AuthProvider> buildPendingPasswordProvider(
    _FakePasswordRepository repository,
  ) async {
    final provider = AuthProvider(repository: repository);
    await provider.initialize();
    return provider;
  }

  Widget buildApp(AuthProvider provider) {
    return VehicleInspectionApp(
      authProvider: provider,
      pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
      initialRoute: AppRoutes.changePassword,
    );
  }

  testWidgets('validates password policy rules and confirmation mismatch locally', (tester) async {
    final repository = _FakePasswordRepository();
    final provider = await buildPendingPasswordProvider(repository);

    await tester.pumpWidget(buildApp(provider));

    await tester.enterText(
      find.byKey(const Key('change_current_password_field')),
      'TempPass123',
    );
    await tester.enterText(
      find.byKey(const Key('change_new_password_field')),
      'sinmayus1',
    );
    await tester.enterText(
      find.byKey(const Key('change_confirm_password_field')),
      'distinta1',
    );
    await tester.ensureVisible(
      find.byKey(const Key('change_password_submit_button')),
    );
    await tester.tap(find.byKey(const Key('change_password_submit_button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Debe incluir al menos una letra mayúscula.'),
      findsOneWidget,
    );
    expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);

    // Same password as current
    await tester.enterText(
      find.byKey(const Key('change_new_password_field')),
      'TempPass123',
    );
    await tester.enterText(
      find.byKey(const Key('change_confirm_password_field')),
      'TempPass123',
    );
    await tester.tap(find.byKey(const Key('change_password_submit_button')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'La nueva contraseña debe ser diferente a la contraseña actual.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows INVALID_CURRENT_PASSWORD without closing session', (tester) async {
    final repository = _FakePasswordRepository()
      ..onChangePassword = (_, _) async {
        throw const ApiException(
          error: ApiError(
            status: 400,
            code: 'INVALID_CURRENT_PASSWORD',
            message: 'La contraseña actual es incorrecta.',
          ),
        );
      };
    final provider = await buildPendingPasswordProvider(repository);

    await tester.pumpWidget(buildApp(provider));

    await tester.enterText(
      find.byKey(const Key('change_current_password_field')),
      'WrongTemp1',
    );
    await tester.enterText(
      find.byKey(const Key('change_new_password_field')),
      'NuevaClave2026',
    );
    await tester.enterText(
      find.byKey(const Key('change_confirm_password_field')),
      'NuevaClave2026',
    );
    await tester.ensureVisible(
      find.byKey(const Key('change_password_submit_button')),
    );
    await tester.tap(find.byKey(const Key('change_password_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('La contraseña actual es incorrecta.'), findsOneWidget);
    expect(provider.status, AuthStatus.passwordChangeRequired);
    expect(find.text('Cambiar contraseña'), findsOneWidget);
  });

  testWidgets('navigates to Home after successful password change confirms mustChangePassword = false', (tester) async {
    final repository = _FakePasswordRepository();
    final provider = await buildPendingPasswordProvider(repository);

    await tester.pumpWidget(buildApp(provider));

    await tester.enterText(
      find.byKey(const Key('change_current_password_field')),
      'TempPass123',
    );
    await tester.enterText(
      find.byKey(const Key('change_new_password_field')),
      'NuevaClave2026',
    );
    await tester.enterText(
      find.byKey(const Key('change_confirm_password_field')),
      'NuevaClave2026',
    );
    await tester.ensureVisible(
      find.byKey(const Key('change_password_submit_button')),
    );
    await tester.tap(find.byKey(const Key('change_password_submit_button')));
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.authenticated);
    expect(provider.profile?.mustChangePassword, isFalse);
    expect(find.text('Hola, Carlos Andres'), findsOneWidget);
  });
}
