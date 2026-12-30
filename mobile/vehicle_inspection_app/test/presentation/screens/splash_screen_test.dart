import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/sync/pending_sync_counter.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';
import 'package:vehicle_inspection_app/domain/entities/inspector_profile.dart';
import 'package:vehicle_inspection_app/domain/repositories/auth_repository.dart';
import 'package:vehicle_inspection_app/main.dart';
import 'package:vehicle_inspection_app/presentation/providers/auth_provider.dart';
import 'package:vehicle_inspection_app/presentation/screens/splash_screen.dart';
import 'package:vehicle_inspection_app/presentation/widgets/emapa_logo_badge.dart';

class _SplashStubRepository implements AuthRepository {
  @override
  Future<bool> hasStoredToken() async => false;

  @override
  Future<String?> getStoredToken() async => null;

  @override
  Future<InspectorProfile?> getCachedProfile() async => null;

  @override
  Future<InspectorProfile> getCurrentProfile() =>
      Future<InspectorProfile>.error('no-token');

  @override
  Future<AuthSession> login({
    required String identification,
    required String password,
  }) =>
      throw UnimplementedError();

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
  }) =>
      throw UnimplementedError();

  @override
  Future<void> logoutLocal() async {}
}

void main() {
  testWidgets(
      'SplashScreen never uses ClipOval and renders Emapa.png unclipped once reveal completes',
      (tester) async {
    final authProvider = AuthProvider(
      repository: _SplashStubRepository(),
    );

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: authProvider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
      ),
    );

    // Stage 1: water drop phase (t ~ 0.16)
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(ClipOval), findsNothing);

    // Stage 2: ripple + reveal phase (t ~ 0.50)
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.byType(ClipOval), findsNothing);
    expect(find.byKey(const Key('splash_primary_logo')), findsOneWidget);

    // Stage 3: post-reveal lift phase (t ~ 0.85) — logo must be unclipped
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.byType(ClipOval), findsNothing);
    expect(find.byKey(const Key('splash_reveal_clip')), findsNothing);

    final badge = tester.widget<EmapaLogoBadge>(
      find.byKey(const Key('splash_primary_logo')),
    );
    expect(badge.circular, isFalse);
    expect(badge.horizontal, isFalse);

    // Stage 4: finishes animation and transitions cleanly to Login
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    expect(find.byKey(const Key('login_hero_emblem')), findsOneWidget);

    authProvider.dispose();
  });

  testWidgets(
      'SplashScreen adapts cleanly across small, standard, and large resolutions with font scaling',
      (tester) async {
    final viewports = <Size>[
      const Size(320, 480),
      const Size(390, 844),
      const Size(800, 1280),
    ];

    for (final size in viewports) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      final authProvider = AuthProvider(
        repository: _SplashStubRepository(),
      );

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: const TextScaler.linear(1.25),
          ),
          child: VehicleInspectionApp(
            key: ValueKey<Size>(size),
            authProvider: authProvider,
            pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
            connectivityProbeInterval: null,
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('splash_primary_logo')), findsOneWidget);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);

      authProvider.dispose();
    }

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  testWidgets('SplashScreen respects reduced motion preference', (tester) async {
    final authProvider = AuthProvider(
      repository: _SplashStubRepository(),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: VehicleInspectionApp(
          authProvider: authProvider,
          pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
          connectivityProbeInterval: null,
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    authProvider.dispose();
  });
}
