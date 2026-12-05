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
import 'package:rostiq/features/quality/views/quality_compliance_hub_view.dart';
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
      'rostiq_compliance_hub_nav_',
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

  test(
    'auditor preset sees Quality & Compliance nav (read/export keys)',
    () {
      tokenStorage.claims = const JwtClaims(
        sub: 'auditor-1',
        tenantId: 't1',
        permissions: [
          'auth.session',
          'audit.domain.view',
          'quality.incidents.read',
          'quality.complaints.read',
          'quality.risk.read',
          'quality.rp.read',
          'quality.policies.read',
          'quality.audit_packs.export',
          'compliance.retention.read',
          'workforce.training.read',
        ],
        actorType: 'tenant_member',
        iat: 1,
        exp: 2,
      );

      final labels = StaffShellNav.destinations().map((d) => d.label).toList();
      expect(labels, contains('Quality & Compliance'));
      expect(labels, contains('Home'));
    },
  );

  test(
    'unauthorized user without quality/compliance keys does not see hub nav',
    () {
      tokenStorage.claims = const JwtClaims(
        sub: 'roster-1',
        tenantId: 't1',
        permissions: [
          'auth.session',
          'visits.read',
          'shifts.read',
          'clients.read',
        ],
        actorType: 'tenant_member',
        iat: 1,
        exp: 2,
      );

      final labels = StaffShellNav.destinations().map((d) => d.label).toList();
      expect(labels, isNot(contains('Quality & Compliance')));
      expect(labels, isNot(contains('Compliance')));
    },
  );

  testWidgets(
    'auditor hub is read-oriented: shows audit trail and packs, not manage-only gaps',
    (tester) async {
      tokenStorage.claims = const JwtClaims(
        sub: 'auditor-1',
        tenantId: 't1',
        permissions: [
          'auth.session',
          'audit.domain.view',
          'quality.incidents.read',
          'quality.complaints.read',
          'quality.risk.read',
          'quality.policies.read',
          'quality.audit_packs.export',
          'compliance.retention.read',
        ],
        actorType: 'tenant_member',
        iat: 1,
        exp: 2,
      );

      await tester.pumpWidget(
        const GetMaterialApp(home: QualityComplianceHubView()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quality & Compliance'), findsOneWidget);
      expect(find.text('Audit trail'), findsOneWidget);
      expect(find.text('Audit evidence packs'), findsOneWidget);
      expect(find.text('NDIS incidents'), findsOneWidget);
      expect(find.text('Complaints'), findsOneWidget);
      expect(find.text('Risk & continuous improvement'), findsOneWidget);
      expect(find.text('Retention & legal holds'), findsOneWidget);
      expect(find.text('Policies'), findsOneWidget);
      // OAIC data breaches require compliance.incidents.manage — auditor lacks it.
      expect(find.text('Data breaches (OAIC)'), findsNothing);
      // No create/edit CTAs on the hub itself.
      expect(find.text('Create'), findsNothing);
      expect(find.textContaining('Helps maintain records commonly sampled'), findsWidgets);
    },
  );
}
