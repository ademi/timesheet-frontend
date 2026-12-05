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
import 'package:rostiq/features/quality/controllers/ndis_incidents_controller.dart';
import 'package:rostiq/features/quality/data/models/domain_audit_event_models.dart';
import 'package:rostiq/features/quality/data/models/ndis_incident_models.dart';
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

NdisIncidentOut _incident({
  required String id,
  String status = 'investigating',
  bool isReportable = true,
  List<NdisIncidentActionOut> actions = const [],
  String? commissionReference,
  DateTime? notifiedAt,
  String? rootCause,
}) {
  final now = DateTime.utc(2026, 12, 5, 10);
  return NdisIncidentOut(
    id: id,
    tenantId: 't1',
    title: 'Test incident',
    description: 'Something happened',
    category: 'serious_injury',
    priority: 'p1_24h',
    severity: 'high',
    isReportable: isReportable,
    sirsReportable: false,
    status: status,
    becameAwareAt: now,
    deadlineAt: now.add(const Duration(hours: 24)),
    commissionReference: commissionReference,
    notifiedAt: notifiedAt,
    rootCause: rootCause,
    createdAt: now,
    updatedAt: now,
    actions: actions,
  );
}

NdisIncidentActionOut _action({
  required String id,
  String status = 'open',
}) {
  final now = DateTime.utc(2026, 12, 5, 10);
  return NdisIncidentActionOut(
    id: id,
    incidentId: 'inc-1',
    tenantId: 't1',
    description: 'Follow up with family',
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockQualityRepository repository;
  late NdisIncidentsController controller;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp(
      'rostiq_ndis_incidents_',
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
      permissions: ['quality.incidents.read', 'quality.incidents.manage'],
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

    when(() => repository.listIncidents(
          status: any(named: 'status'),
          category: any(named: 'category'),
          isReportable: any(named: 'isReportable'),
          clientId: any(named: 'clientId'),
          contractorId: any(named: 'contractorId'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => const []);
    when(() => repository.getIncidentTrends(
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
        )).thenAnswer(
      (_) async => const NdisIncidentTrendsOut(
        byMonth: {},
        byCategory: {},
        bySeverity: {},
        bySite: {},
        total: 0,
      ),
    );
    when(() => repository.getConfig()).thenAnswer((_) async => const {});
    when(() => repository.listDomainEvents(
          entityType: any(named: 'entityType'),
          entityId: any(named: 'entityId'),
          actorUserId: any(named: 'actorUserId'),
          from: any(named: 'from'),
          to: any(named: 'to'),
          isBackfilled: any(named: 'isBackfilled'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer(
      (_) async => const DomainAuditEventPage(items: [], total: 0, limit: 50, offset: 0),
    );

    controller = NdisIncidentsController(
      repository: repository,
      session: session,
    );
  });

  tearDown(Get.reset);

  test('close gate disabled while CAP open', () {
    final open = _incident(
      id: 'inc-1',
      actions: [_action(id: 'a1', status: 'open')],
      commissionReference: 'COM-1',
      notifiedAt: DateTime.utc(2026, 12, 5),
      rootCause: 'Training gap',
    );
    controller.selected.value = open;
    expect(controller.canCloseSelected, isFalse);
    expect(controller.closeBlockers, isNotEmpty);
    expect(
      controller.closeBlockers.any((b) => b.contains('Corrective action')),
      isTrue,
    );
  });

  test('close gate disabled when reportable missing commission fields', () {
    controller.selected.value = _incident(
      id: 'inc-2',
      actions: [_action(id: 'a1', status: 'completed')],
    );
    expect(controller.canCloseSelected, isFalse);
    expect(
      controller.closeBlockers.any((b) => b.contains('Commission reference')),
      isTrue,
    );
  });

  test('close gate enabled when CAPs done and reportable fields set', () {
    controller.selected.value = _incident(
      id: 'inc-3',
      actions: [_action(id: 'a1', status: 'completed')],
      commissionReference: 'COM-99',
      notifiedAt: DateTime.utc(2026, 12, 5),
      rootCause: 'Process failure',
    );
    expect(controller.canCloseSelected, isTrue);
    expect(controller.closeBlockers, isEmpty);
  });

  test('closeSelected does not call API when blocked', () async {
    controller.selected.value = _incident(
      id: 'inc-4',
      actions: [_action(id: 'a1', status: 'open')],
    );
    final ok = await controller.closeSelected();
    expect(ok, isFalse);
    verifyNever(() => repository.closeIncident(any()));
  });

  test('closeSelected calls API when checklist clear', () async {
    final ready = _incident(
      id: 'inc-5',
      actions: [_action(id: 'a1', status: 'completed')],
      commissionReference: 'COM-5',
      notifiedAt: DateTime.utc(2026, 12, 5),
      rootCause: 'Root',
    );
    controller.selected.value = ready;
    when(() => repository.closeIncident('inc-5')).thenAnswer(
      (_) async => _incident(
        id: 'inc-5',
        status: 'closed',
        actions: [_action(id: 'a1', status: 'completed')],
        commissionReference: 'COM-5',
        notifiedAt: DateTime.utc(2026, 12, 5),
        rootCause: 'Root',
      ),
    );
    final ok = await controller.closeSelected();
    expect(ok, isTrue);
    verify(() => repository.closeIncident('inc-5')).called(1);
  });

  test('deadline urgency flags overdue and approaching', () {
    final overdue = DateTime.now().toUtc().subtract(const Duration(hours: 2));
    expect(deadlineUrgency(overdue), DeadlineChipUrgency.overdue);
    final approaching = DateTime.now().toUtc().add(const Duration(hours: 3));
    expect(deadlineUrgency(approaching), DeadlineChipUrgency.approaching);
  });
}
