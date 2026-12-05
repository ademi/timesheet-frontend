import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/app/data/repositories/auth_repository.dart';
import 'package:rostiq/core/auth/jwt_claims.dart';
import 'package:rostiq/core/services/session_service.dart';
import 'package:rostiq/core/services/token_storage.dart';
import 'package:rostiq/features/contractor_onboarding/data/onboarding_progress_store.dart';
import 'package:rostiq/features/shell/staff_shell.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _FakeTokenStorage extends Fake implements TokenStorage {
  JwtClaims? claims;

  @override
  JwtClaims? get jwtClaims => claims;

  @override
  String? get accessToken => claims == null ? null : 'token';

  @override
  String? get lastTenantId => null;

  @override
  Future<void> persistLastTenantSelection({
    required String tenantId,
    String? engagementId,
  }) async {}

  @override
  Future<void> clearLastTenantSelection() async {}
}

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp(
      'rostiq_staff_shell_nav_',
    );
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getApplicationDocumentsDirectory') {
            return storageDirectory.path;
          }
          return null;
        });
    await GetStorage.init();
  });

  tearDownAll(() async {
    try {
      await storageDirectory.delete(recursive: true);
    } on PathAccessException {
      // Windows may keep GetStorage handles open until process exit.
    }
  });

  setUp(() {
    Get.reset();
    Get.testMode = true;
    tokenStorage = _FakeTokenStorage();
    session = SessionService(
      tokenStorage: tokenStorage,
      authRepository: _MockAuthRepository(),
      onboardingProgressStore: OnboardingProgressStore(),
    );
    Get.put<SessionService>(session);
  });

  tearDown(Get.reset);

  test('destinations include Workforce when contractors.read present', () {
    tokenStorage.claims = const JwtClaims(
      sub: 'u1',
      tenantId: 't1',
      permissions: ['auth.session', 'contractors.read', 'jobs.read'],
      actorType: 'tenant_member',
      iat: 1,
      exp: 2,
    );
    final labels = StaffShellNav.destinations().map((d) => d.label).toList();
    expect(labels, contains('Home'));
    expect(labels, contains('Support workers'));
    expect(labels, isNot(contains('Jobs')));
  });

  test('destinations do not include Jobs label', () {
    tokenStorage.claims = const JwtClaims(
      sub: 'u1',
      tenantId: 't1',
      permissions: ['auth.session', 'clients.read', 'jobs.read', 'shifts.read'],
      actorType: 'tenant_member',
      iat: 1,
      exp: 2,
    );
    final labels = StaffShellNav.destinations().map((d) => d.label).toList();
    expect(labels, isNot(contains('Jobs')));
    expect(labels, contains('Participants'));
    expect(labels, contains('Roster'));
  });

  test(
    'destinations show Quality & Compliance when compliance perms are present',
    () {
      tokenStorage.claims = const JwtClaims(
        sub: 'u1',
        tenantId: 't1',
        permissions: [
          'auth.session',
          'credentials.review',
          'compliance.rights.manage',
          'compliance.incidents.manage',
          'compliance.audit.view',
        ],
        actorType: 'tenant_member',
        iat: 1,
        exp: 2,
      );
      final labels = StaffShellNav.destinations().map((d) => d.label).toList();
      expect(labels, contains('Quality & Compliance'));
      expect(labels, isNot(contains('Compliance')));
      expect(labels, contains('Home'));
      expect(labels, contains('Settings'));
    },
  );

  test('destinations fall back to Home+Settings when no claims', () {
    tokenStorage.claims = null;
    final labels = StaffShellNav.destinations().map((d) => d.label).toList();
    expect(labels, contains('Home'));
    expect(labels, contains('Settings'));
    expect(labels, isNot(contains('Support workers')));
  });

  testWidgets(
    'phone width shows bottom NavigationBar with Workforce and More',
    (tester) async {
      tokenStorage.claims = const JwtClaims(
        sub: 'u1',
        tenantId: 't1',
        permissions: [
          'auth.session',
          'contractors.read',
          'clients.read',
          'visits.read',
          'payments.view',
        ],
        actorType: 'tenant_member',
        iat: 1,
        exp: 2,
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(home: StaffShell(child: const SizedBox())),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Support workers'), findsOneWidget);
      expect(find.text('More'), findsOneWidget);
      expect(find.text('Payments'), findsNothing);
    },
  );

  test('destination order is Home Roster Clients Workforce then overflow', () {
    tokenStorage.claims = const JwtClaims(
      sub: 'u1',
      tenantId: 't1',
      permissions: [
        'auth.session',
        'contractors.read',
        'clients.read',
        'visits.read',
        'payments.view',
        'billing.view',
      ],
      actorType: 'tenant_member',
      iat: 1,
      exp: 2,
    );
    final labels = StaffShellNav.destinations().map((d) => d.label).toList();
    expect(labels.take(4).toList(), [
      'Home',
      'Roster',
      'Participants',
      'Support workers',
    ]);
    expect(labels.skip(4), containsAll(['Payments', 'Billing', 'Settings']));
  });
}
