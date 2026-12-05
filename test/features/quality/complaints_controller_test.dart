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
import 'package:rostiq/features/quality/controllers/complaints_controller.dart';
import 'package:rostiq/features/quality/data/models/complaint_models.dart';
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

ComplaintOut _complaint({
  String id = 'c1',
  bool isAnonymous = false,
  bool isThirdParty = false,
  String status = 'received',
}) {
  final now = DateTime.utc(2026, 12, 1);
  return ComplaintOut(
    id: id,
    tenantId: 't1',
    isAnonymous: isAnonymous,
    isThirdParty: isThirdParty,
    category: 'other',
    description: 'Late arrival',
    receivedAt: now,
    escalatedToCommission: false,
    status: status,
    createdAt: now,
    updatedAt: now,
    complainantName: isAnonymous ? null : 'Alex',
  );
}

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockQualityRepository repository;
  late ComplaintsController controller;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp(
      'rostiq_complaints_',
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
      permissions: [
        'quality.complaints.read',
        'quality.complaints.manage',
        'quality.risk.manage',
      ],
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
    when(() => repository.listComplaints(
          status: any(named: 'status'),
          clientId: any(named: 'clientId'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => [_complaint()]);

    controller = ComplaintsController(
      repository: repository,
      session: session,
    );
  });

  tearDown(Get.reset);

  test('loads complaints and allows manage', () async {
    expect(controller.canManage, isTrue);
    await controller.loadComplaints();
    expect(controller.complaints, hasLength(1));
    expect(controller.complaints.first.isAnonymous, isFalse);
  });

  test('createComplaint posts body and refreshes', () async {
    when(() => repository.createComplaint(any())).thenAnswer(
      (_) async => _complaint(id: 'c2', isAnonymous: true),
    );
    final created = await controller.createComplaint(
      description: 'Anonymous feedback',
      isAnonymous: true,
    );
    expect(created?.id, 'c2');
    verify(() => repository.createComplaint(any(
          that: isA<Map<String, dynamic>>().having(
            (m) => m['is_anonymous'],
            'is_anonymous',
            isTrue,
          ),
        ))).called(1);
  });

  test('auditor-style read-only hides manage', () {
    tokenStorage.claims = const JwtClaims(
      sub: 'u2',
      tenantId: 't1',
      permissions: ['quality.complaints.read'],
      actorType: 'tenant_member',
      iat: 1,
      exp: 2,
    );
    final readOnly = ComplaintsController(
      repository: repository,
      session: SessionService(
        tokenStorage: tokenStorage,
        authRepository: _MockAuthRepository(),
        onboardingProgressStore: OnboardingProgressStore(),
      ),
    );
    expect(readOnly.canManage, isFalse);
    expect(readOnly.isReadOnly, isTrue);
  });
}
