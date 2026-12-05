import 'dart:io';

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
import 'package:rostiq/features/quality/controllers/risk_ci_controller.dart';
import 'package:rostiq/features/quality/data/models/risk_ci_models.dart';
import 'package:rostiq/features/quality/data/repositories/quality_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockQualityRepository extends Mock implements QualityRepository {}

class _FakeTokenStorage extends Fake implements TokenStorage {
  JwtClaims? claims;

  @override
  JwtClaims? get jwtClaims => claims;

  @override
  String? get accessToken => claims == null ? null : 'token';
}

OrgRiskOut _risk({int likelihood = 3, int consequence = 4}) {
  final now = DateTime.utc(2026, 12, 1);
  return OrgRiskOut(
    id: 'r1',
    tenantId: 't1',
    category: 'operational',
    title: 'Staffing risk',
    description: 'Shortage',
    likelihood: likelihood,
    consequence: consequence,
    riskRating: likelihood * consequence,
    status: 'open',
    reviewDueDate: DateTime.utc(2026, 11, 1),
    createdAt: now,
    updatedAt: now,
  );
}

CiActionOut _ci({String sourceType = 'manual', String? sourceId}) {
  final now = DateTime.utc(2026, 12, 1);
  return CiActionOut(
    id: 'ci1',
    tenantId: 't1',
    sourceType: sourceType,
    sourceId: sourceId,
    title: 'Improve handover',
    description: 'Update SOP',
    status: 'open',
    dueDate: DateTime.utc(2026, 11, 15),
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockQualityRepository repository;
  late RiskCiController controller;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp('rostiq_risk_ci_');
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
    RiskCiController.pendingCreateCi = null;
    tokenStorage = _FakeTokenStorage();
    tokenStorage.claims = const JwtClaims(
      sub: 'u1',
      tenantId: 't1',
      permissions: ['quality.risk.read', 'quality.risk.manage'],
      actorType: 'tenant_member',
      iat: 1,
      exp: 2,
    );
    session = SessionService(
      tokenStorage: tokenStorage,
      authRepository: _MockAuthRepository(),
      onboardingProgressStore: OnboardingProgressStore(),
    );
    repository = _MockQualityRepository();
    when(() => repository.listRisks(
          overdueReview: any(named: 'overdueReview'),
          status: any(named: 'status'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => [_risk()]);
    when(() => repository.listCiActions(
          overdue: any(named: 'overdue'),
          sourceType: any(named: 'sourceType'),
          status: any(named: 'status'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => [_ci()]);
    when(() => repository.listInternalAudits(
          status: any(named: 'status'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => const []);

    controller = RiskCiController(
      repository: repository,
      session: session,
    );
  });

  tearDown(() {
    RiskCiController.pendingCreateCi = null;
    Get.reset();
  });

  test('loads risks and marks overdue review', () async {
    await controller.loadRisks();
    expect(controller.risks, hasLength(1));
    expect(controller.risks.first.isReviewOverdue, isTrue);
    expect(controller.risks.first.matrixLabel, '3×4 → 12');
  });

  test('consumes pending create CI from incident/complaint deep-link', () {
    RiskCiController.pendingCreateCi = {
      'source_type': 'complaint',
      'source_id': 'c99',
      'title': 'CI from complaint',
      'description': 'Follow up',
    };
    final c = RiskCiController(repository: repository, session: session);
    c.onInit();
    expect(c.tabIndex.value, 1);
    expect(c.pendingCiSourceType.value, 'complaint');
    expect(c.pendingCiSourceId.value, 'c99');
    expect(RiskCiController.pendingCreateCi, isNull);
  });

  test('createCiAction posts linked source and clears pending', () async {
    controller.pendingCiSourceType.value = 'ndis_incident';
    controller.pendingCiSourceId.value = 'inc-1';
    when(() => repository.createCiAction(any())).thenAnswer(
      (_) async => _ci(sourceType: 'ndis_incident', sourceId: 'inc-1'),
    );
    final created = await controller.createCiAction(
      title: 'From incident',
      sourceType: 'ndis_incident',
      sourceId: 'inc-1',
    );
    expect(created?.sourceType, 'ndis_incident');
    expect(controller.pendingCiSourceType.value, isNull);
    verify(() => repository.createCiAction(any(
          that: isA<Map<String, dynamic>>()
              .having((m) => m['source_type'], 'source_type', 'ndis_incident')
              .having((m) => m['source_id'], 'source_id', 'inc-1'),
        ))).called(1);
  });

  test('ci overdue helper', () {
    expect(_ci().isOverdue, isTrue);
  });
}
