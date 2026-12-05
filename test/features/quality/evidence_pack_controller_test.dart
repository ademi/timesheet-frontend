import 'dart:io';
import 'dart:typed_data';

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
import 'package:rostiq/features/clients/data/models/client_models.dart';
import 'package:rostiq/features/clients/data/repositories/clients_repository.dart';
import 'package:rostiq/features/contractor_onboarding/data/onboarding_progress_store.dart';
import 'package:rostiq/features/engagements/data/repositories/engagements_repository.dart';
import 'package:rostiq/features/quality/controllers/evidence_pack_controller.dart';
import 'package:rostiq/features/quality/data/models/audit_pack_models.dart';
import 'package:rostiq/features/quality/data/repositories/quality_repository.dart';
import 'package:rostiq/features/sil/data/repositories/sil_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockQualityRepository extends Mock implements QualityRepository {}

class _MockClientsRepository extends Mock implements ClientsRepository {}

class _MockEngagementsRepository extends Mock
    implements EngagementsRepository {}

class _MockSilRepository extends Mock implements SilRepository {}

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
  late _MockClientsRepository clientsRepository;
  late _MockEngagementsRepository engagementsRepository;
  late _MockSilRepository silRepository;
  late EvidencePackController controller;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp(
      'rostiq_evidence_pack_',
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
      permissions: ['quality.audit_packs.export', 'audit.domain.view'],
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
    clientsRepository = _MockClientsRepository();
    engagementsRepository = _MockEngagementsRepository();
    silRepository = _MockSilRepository();

    when(() => repository.listAuditPacks(
          scopeType: any(named: 'scopeType'),
          scopeId: any(named: 'scopeId'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => const []);
    when(() => clientsRepository.listClients(
          includeArchived: any(named: 'includeArchived'),
        )).thenAnswer((_) async => const <ClientOut>[]);
    when(() => engagementsRepository.listTenantEngagements())
        .thenAnswer((_) async => const []);
    when(() => silRepository.listHouses()).thenAnswer((_) async => const []);

    controller = EvidencePackController(
      repository: repository,
      session: session,
      clientsRepository: clientsRepository,
      engagementsRepository: engagementsRepository,
      silRepository: silRepository,
    );
  });

  tearDown(Get.reset);

  test('loads empty history and allows export', () async {
    expect(controller.canExport, isTrue);
    await controller.loadHistory();
    expect(controller.packs, isEmpty);
    verify(() => repository.listAuditPacks(
          scopeType: any(named: 'scopeType'),
          scopeId: any(named: 'scopeId'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).called(1);
  });

  test('generate creates pack then downloads when ready', () async {
    controller.selectScope(id: 'client-1', label: 'Alex Participant');
    controller.dateRange.value = DateTimeRange(
      start: DateTime(2026, 1, 1),
      end: DateTime(2026, 3, 31),
    );

    final pack = AuditPackOut(
      id: 'pack-1',
      tenantId: 't1',
      scopeType: 'participant',
      scopeId: 'client-1',
      dateFrom: DateTime(2026, 1, 1),
      dateTo: DateTime(2026, 3, 31),
      status: 'ready',
      createdAt: DateTime.parse('2026-12-05T10:00:00Z'),
      sha256Checksum: 'abc123',
    );

    when(
      () => repository.createAuditPack(
        scopeType: any(named: 'scopeType'),
        scopeId: any(named: 'scopeId'),
        dateFrom: any(named: 'dateFrom'),
        dateTo: any(named: 'dateTo'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => pack);
    when(() => repository.listAuditPacks(
          scopeType: any(named: 'scopeType'),
          scopeId: any(named: 'scopeId'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => [pack]);
    when(() => repository.downloadAuditPack('pack-1'))
        .thenAnswer((_) async => Uint8List.fromList([1, 2, 3, 4]));

    await controller.generate();

    verify(
      () => repository.createAuditPack(
        scopeType: 'participant',
        scopeId: 'client-1',
        dateFrom: any(named: 'dateFrom'),
        dateTo: any(named: 'dateTo'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).called(1);
    verify(() => repository.downloadAuditPack('pack-1')).called(1);
    expect(controller.packs.length, 1);
    expect(controller.packs.first.sha256Checksum, 'abc123');
  });
}
