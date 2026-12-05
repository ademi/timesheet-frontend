import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/app/data/repositories/auth_repository.dart';
import 'package:rostiq/core/auth/jwt_claims.dart';
import 'package:rostiq/core/services/session_service.dart';
import 'package:rostiq/core/services/token_storage.dart';
import 'package:rostiq/features/contractor_onboarding/data/onboarding_progress_store.dart';
import 'package:rostiq/features/quality/controllers/retention_controller.dart';
import 'package:rostiq/features/quality/data/models/retention_models.dart';
import 'package:rostiq/features/quality/data/repositories/quality_repository.dart';
import 'package:rostiq/features/quality/views/retention_view.dart';
import 'package:rostiq/features/quality/widgets/quality_read_only_banner.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockQualityRepository extends Mock implements QualityRepository {}

class _FakeTokenStorage extends Fake implements TokenStorage {
  JwtClaims? claims;

  @override
  JwtClaims? get jwtClaims => claims;

  @override
  String? get accessToken => claims == null ? null : 'token';
}

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockQualityRepository repository;

  setUp(() {
    Get.reset();
    Get.testMode = true;
    tokenStorage = _FakeTokenStorage();
    repository = _MockQualityRepository();

    when(() => repository.listRetentionPolicies()).thenAnswer(
      (_) async => const [
        RetentionPolicyOut(
          policyKey: 'worker_engagement_7y',
          recordClass: 'worker_engagement',
          durationDays: 2555,
          durationYears: 7,
          disposalAction: 'delete',
          counselPending: true,
        ),
      ],
    );
    when(
      () => repository.listLegalHolds(
        activeOnly: any(named: 'activeOnly'),
        scopeType: any(named: 'scopeType'),
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer((_) async => const []);
    when(
      () => repository.listArchivedRecords(
        recordType: any(named: 'recordType'),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) async => const ArchivedRecordsPage(items: []));
  });

  tearDown(Get.reset);

  Future<void> pumpView(
    WidgetTester tester, {
    required List<String> permissions,
  }) async {
    tokenStorage.claims = JwtClaims(
      sub: 'u1',
      tenantId: 't1',
      permissions: permissions,
      actorType: 'tenant_member',
      iat: 1,
      exp: 2,
    );
    session = SessionService(
      tokenStorage: tokenStorage,
      authRepository: _MockAuthRepository(),
      onboardingProgressStore: OnboardingProgressStore(),
    );
    Get.put(
      RetentionController(repository: repository, session: session),
    );
    await tester.pumpWidget(
      const GetMaterialApp(home: RetentionView()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('auditor sees read-only banner and no place-hold CTA', (
    tester,
  ) async {
    await pumpView(
      tester,
      permissions: const ['compliance.retention.read'],
    );

    expect(find.text('Retention & legal holds'), findsOneWidget);
    expect(find.byType(QualityReadOnlyBanner), findsOneWidget);
    expect(find.text('Place hold'), findsNothing);
    expect(find.textContaining('Pending legal review'), findsOneWidget);
  });

  testWidgets('manager sees place-hold CTA', (tester) async {
    await pumpView(
      tester,
      permissions: const [
        'compliance.retention.read',
        'compliance.retention.manage',
      ],
    );

    expect(find.byType(QualityReadOnlyBanner), findsNothing);
    expect(find.text('Place hold'), findsOneWidget);
  });
}
