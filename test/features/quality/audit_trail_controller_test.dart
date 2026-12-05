import 'dart:io';
import 'dart:typed_data';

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
import 'package:rostiq/features/quality/controllers/audit_trail_controller.dart';
import 'package:rostiq/features/quality/data/models/domain_audit_event_models.dart';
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

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockQualityRepository repository;
  late AuditTrailController controller;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp(
      'rostiq_audit_trail_',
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
    tokenStorage.claims = const JwtClaims(
      sub: 'u1',
      tenantId: 't1',
      permissions: ['audit.domain.view'],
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
    when(
      () => repository.listDomainEvents(
        entityType: any(named: 'entityType'),
        entityId: any(named: 'entityId'),
        actorUserId: any(named: 'actorUserId'),
        from: any(named: 'from'),
        to: any(named: 'to'),
        isBackfilled: any(named: 'isBackfilled'),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer(
      (_) async => DomainAuditEventPage(
        items: [
          DomainAuditEventOut(
            id: 'e1',
            entityType: 'form_submission',
            entityId: 'fs1',
            action: 'form_submission_updated',
            createdAt: DateTime.parse('2026-12-03T06:40:12Z'),
            isBackfilled: true,
            payload: const {
              'old': {'notes': 'a'},
              'new': {'notes': 'b'},
            },
          ),
        ],
        total: 1,
        limit: 50,
        offset: 0,
      ),
    );
    controller = AuditTrailController(
      repository: repository,
      session: session,
    );
  });

  tearDown(Get.reset);

  test('load populates events and respects backfilled filter', () async {
    await controller.load();
    expect(controller.events, hasLength(1));
    expect(controller.events.first.isBackfilled, isTrue);
    expect(controller.canView, isTrue);

    controller.setBackfilledOnly(true);
    await Future<void>.delayed(Duration.zero);
    verify(
      () => repository.listDomainEvents(
        entityType: any(named: 'entityType'),
        entityId: any(named: 'entityId'),
        actorUserId: any(named: 'actorUserId'),
        from: any(named: 'from'),
        to: any(named: 'to'),
        isBackfilled: true,
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).called(greaterThanOrEqualTo(1));
  });

  test('exportCsv asks repository for bytes', () async {
    when(
      () => repository.exportDomainEventsCsv(
        entityType: any(named: 'entityType'),
        entityId: any(named: 'entityId'),
        actorUserId: any(named: 'actorUserId'),
        from: any(named: 'from'),
        to: any(named: 'to'),
        isBackfilled: any(named: 'isBackfilled'),
      ),
    ).thenAnswer((_) async => Uint8List.fromList('a,b\n'.codeUnits));

    // Download helper may fail in unit tests; still assert the API call.
    await controller.exportCsv();
    verify(
      () => repository.exportDomainEventsCsv(
        entityType: any(named: 'entityType'),
        entityId: any(named: 'entityId'),
        actorUserId: any(named: 'actorUserId'),
        from: any(named: 'from'),
        to: any(named: 'to'),
        isBackfilled: any(named: 'isBackfilled'),
      ),
    ).called(1);
  });
}
