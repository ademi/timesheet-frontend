import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/app/data/repositories/auth_repository.dart';
import 'package:rostiq/core/auth/jwt_claims.dart';
import 'package:rostiq/core/errors/app_failure.dart';
import 'package:rostiq/core/services/session_service.dart';
import 'package:rostiq/core/services/token_storage.dart';
import 'package:rostiq/features/contractor_onboarding/data/onboarding_progress_store.dart';
import 'package:rostiq/features/quality/controllers/emergency_plans_controller.dart';
import 'package:rostiq/features/quality/controllers/worker_emergency_ack_controller.dart';
import 'package:rostiq/features/quality/data/datasources/quality_remote_datasource.dart';
import 'package:rostiq/features/quality/data/models/emergency_plan_models.dart';
import 'package:rostiq/features/quality/data/repositories/quality_repository.dart';
import 'package:rostiq/features/quality/widgets/worker_emergency_plan_banner.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockQualityRepository extends Mock implements QualityRepository {}

class _MockQualityRemote extends Mock implements QualityRemoteDataSource {}

class _FakeTokenStorage extends Fake implements TokenStorage {
  JwtClaims? claims;

  @override
  JwtClaims? get jwtClaims => claims;

  @override
  String? get accessToken => claims == null ? null : 'token';
}

Map<String, dynamic> _planJson({
  String id = 'p1',
  String scope = 'org',
  String? scopeId,
  String? documentId,
  String? reviewDue,
  Map<String, dynamic> extra = const {},
}) => {
  'id': id,
  'tenant_id': 't1',
  'title': 'Bushfire plan',
  'scope': scope,
  'scope_id': scopeId,
  'document_id': documentId,
  'review_due_date': reviewDue,
  'last_tested_on': '2026-06-01',
  'status': 'active',
  'created_at': '2026-01-01T00:00:00Z',
  'updated_at': '2026-01-02T00:00:00Z',
  ...extra,
};

EmergencyPlanOut _plan({
  String id = 'p1',
  String scope = 'org',
  String? scopeId,
  bool? pendingAck,
}) => EmergencyPlanOut.fromJson(
  _planJson(
    id: id,
    scope: scope,
    scopeId: scopeId,
    extra: {if (pendingAck != null) 'pending_ack': pendingAck},
  ),
);

EmergencyPlanAckOut _ack({
  String planId = 'p1',
  String type = 'worker',
  String subjectId = 'w1',
}) => EmergencyPlanAckOut.fromJson({
  'id': 'a-$subjectId',
  'plan_id': planId,
  'subject_type': type,
  'subject_id': subjectId,
  'method': 'in_app',
  'acknowledged_at': '2026-07-01T00:00:00Z',
});

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockQualityRepository repository;
  late Directory storageDirectory;

  JwtClaims staffClaims(List<String> perms) => JwtClaims(
    sub: 'u1',
    tenantId: 't1',
    permissions: perms,
    actorType: 'tenant_member',
    iat: 1,
    exp: 2,
  );

  SessionService sessionFor(JwtClaims claims) {
    final storage = _FakeTokenStorage()..claims = claims;
    return SessionService(
      tokenStorage: storage,
      authRepository: _MockAuthRepository(),
      onboardingProgressStore: OnboardingProgressStore(),
    );
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp('rostiq_ep_');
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
    tokenStorage =
        _FakeTokenStorage()
          ..claims = staffClaims([
            'quality.policies.read',
            'quality.policies.manage',
          ]);
    session = SessionService(
      tokenStorage: tokenStorage,
      authRepository: _MockAuthRepository(),
      onboardingProgressStore: OnboardingProgressStore(),
    );
    repository = _MockQualityRepository();
    when(
      () => repository.listEmergencyPlans(
        scope: any(named: 'scope'),
        scopeId: any(named: 'scopeId'),
        status: any(named: 'status'),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) async => [_plan()]);
  });

  tearDown(Get.reset);

  group('models', () {
    test('plan fromJson parses scope, dates and document', () {
      final p = EmergencyPlanOut.fromJson(
        _planJson(
          scope: 'sil_house',
          scopeId: 'h1',
          documentId: 'd1',
          reviewDue: '2027-01-15',
        ),
      );
      expect(p.scope, 'sil_house');
      expect(p.scopeId, 'h1');
      expect(p.documentId, 'd1');
      expect(p.reviewDueDate, DateTime(2027, 1, 15));
      expect(p.lastTestedOn, DateTime(2026, 6, 1));
      expect(p.scopeDisplay, 'SIL house');
      expect(p.pendingAck, isNull);
    });

    test('pending ack hints are read defensively', () {
      expect(
        EmergencyPlanOut.fromJson(
          _planJson(extra: {'pending_ack': true}),
        ).pendingAck,
        isTrue,
      );
      expect(
        EmergencyPlanOut.fromJson(
          _planJson(extra: {'acknowledged_by_me': true}),
        ).pendingAck,
        isFalse,
      );
      expect(
        EmergencyPlanOut.fromJson(
          _planJson(extra: {'acknowledged_by_me': false}),
        ).pendingAck,
        isTrue,
      );
    });

    test('review state is derived from review_due_date', () {
      final now = DateTime(2026, 12, 5);
      EmergencyPlanReviewState stateFor(String? due) =>
          EmergencyPlanOut.fromJson(
            _planJson(reviewDue: due),
          ).reviewState(now: now);
      expect(stateFor(null), EmergencyPlanReviewState.notSet);
      expect(stateFor('2026-12-01'), EmergencyPlanReviewState.overdue);
      expect(stateFor('2026-12-20'), EmergencyPlanReviewState.dueSoon);
      expect(stateFor('2027-06-01'), EmergencyPlanReviewState.ok);
    });

    test('ack fromJson', () {
      final a = _ack(type: 'participant', subjectId: 'c1');
      expect(a.subjectType, 'participant');
      expect(a.isWorker, isFalse);
      expect(a.method, 'in_app');
      expect(a.acknowledgedAt.toUtc(), DateTime.utc(2026, 7, 1));
    });

    test('request bodies', () {
      expect(
        EmergencyPlanRequests.create(
          title: ' Flood ',
          scope: 'site',
          scopeId: 's1',
          reviewDueDate: DateTime(2027, 3, 4),
        ),
        {
          'title': 'Flood',
          'scope': 'site',
          'scope_id': 's1',
          'review_due_date': '2027-03-04',
        },
      );
      // scope_id is never sent for org plans.
      expect(
        EmergencyPlanRequests.create(
          title: 'Org',
          scope: 'org',
          scopeId: 'ignored',
        ).containsKey('scope_id'),
        isFalse,
      );
      expect(
        EmergencyPlanRequests.ack(subjectType: 'participant', subjectId: 'c1'),
        {'subject_type': 'participant', 'subject_id': 'c1', 'method': 'in_app'},
      );
      expect(EmergencyPlanRequests.workerAck(), {'method': 'in_app'});
    });
  });

  group('scope validation', () {
    test('org must not carry a scope id', () {
      expect(EmergencyPlanScope.validate('org', null), isNull);
      expect(EmergencyPlanScope.validate('org', ''), isNull);
      expect(EmergencyPlanScope.validate('org', 'x'), isNotNull);
    });

    test('site and sil_house require scope id', () {
      expect(EmergencyPlanScope.validate('site', null), isNotNull);
      expect(EmergencyPlanScope.validate('sil_house', '  '), isNotNull);
      expect(EmergencyPlanScope.validate('site', 's1'), isNull);
      expect(EmergencyPlanScope.validate('sil_house', 'h1'), isNull);
    });

    test('unknown scope is rejected', () {
      expect(EmergencyPlanScope.validate('region', null), isNotNull);
    });

    test('createPlan blocks invalid scope without calling the API', () async {
      final c = EmergencyPlansController(
        repository: repository,
        session: session,
      );
      final created = await c.createPlan(title: 'Plan', scope: 'site');
      expect(created, isNull);
      verifyNever(() => repository.createEmergencyPlan(any()));
    });

    test('createPlan blocks empty title', () async {
      final c = EmergencyPlansController(
        repository: repository,
        session: session,
      );
      expect(await c.createPlan(title: '  ', scope: 'org'), isNull);
      verifyNever(() => repository.createEmergencyPlan(any()));
    });
  });

  group('staff controller', () {
    test('permissions: manage vs read-only', () {
      final c = EmergencyPlansController(
        repository: repository,
        session: session,
      );
      expect(c.canManage, isTrue);
      expect(c.isReadOnly, isFalse);

      final ro = EmergencyPlansController(
        repository: repository,
        session: sessionFor(staffClaims(['quality.policies.read'])),
      );
      expect(ro.canManage, isFalse);
      expect(ro.isReadOnly, isTrue);
    });

    test('read-only cannot create or ack', () async {
      final ro = EmergencyPlansController(
        repository: repository,
        session: sessionFor(staffClaims(['quality.policies.read'])),
      );
      expect(await ro.createPlan(title: 'x', scope: 'org'), isNull);
      verifyNever(() => repository.createEmergencyPlan(any()));
    });

    test('loads plans with scope filter', () async {
      final c = EmergencyPlansController(
        repository: repository,
        session: session,
      );
      await c.loadPlans();
      expect(c.plans, hasLength(1));
      c.scopeFilter.value = 'org';
      await c.loadPlans();
      verify(
        () => repository.listEmergencyPlans(
          scope: 'org',
          scopeId: any(named: 'scopeId'),
          status: any(named: 'status'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        ),
      ).called(1);
    });

    test('createPlan posts body and refreshes', () async {
      when(() => repository.createEmergencyPlan(any())).thenAnswer(
        (_) async => _plan(id: 'p2', scope: 'sil_house', scopeId: 'h1'),
      );
      final c = EmergencyPlansController(
        repository: repository,
        session: session,
      );
      final created = await c.createPlan(
        title: 'House fire',
        scope: 'sil_house',
        scopeId: 'h1',
        reviewDueDate: DateTime(2027, 1, 1),
      );
      expect(created?.id, 'p2');
      final captured =
          verify(
                () => repository.createEmergencyPlan(captureAny()),
              ).captured.single
              as Map<String, dynamic>;
      expect(captured['scope'], 'sil_house');
      expect(captured['scope_id'], 'h1');
      expect(captured['review_due_date'], '2027-01-01');
    });

    test('ack flow: record worker ack then reload', () async {
      var acks = <EmergencyPlanAckOut>[];
      when(
        () => repository.getEmergencyPlan('p1'),
      ).thenAnswer((_) async => _plan());
      when(
        () => repository.listEmergencyPlanAcks('p1'),
      ).thenAnswer((_) async => acks);
      when(() => repository.createEmergencyPlanAck('p1', any())).thenAnswer((
        _,
      ) async {
        acks = [_ack(subjectId: 'w1')];
        return acks.first;
      });

      final c = EmergencyPlansController(
        repository: repository,
        session: session,
      );
      c.workers.assignAll(const [
        EmergencyPlanOption(id: 'w1', name: 'Wendy'),
        EmergencyPlanOption(id: 'w2', name: 'Will'),
      ]);
      await c.openPlan('p1');
      expect(c.acks, isEmpty);
      expect(c.workersMissingAck, hasLength(2));

      final out = await c.recordAck(subjectType: 'worker', subjectId: 'w1');
      expect(out?.subjectId, 'w1');
      verify(
        () => repository.createEmergencyPlanAck('p1', {
          'subject_type': 'worker',
          'subject_id': 'w1',
          'method': 'in_app',
        }),
      ).called(1);
      expect(c.acks, hasLength(1));
      expect(c.ackCountFor('worker'), 1);
      expect(c.workersMissingAck.map((w) => w.id), ['w2']);
    });

    test('recordAck rejects blank subject', () async {
      when(
        () => repository.getEmergencyPlan('p1'),
      ).thenAnswer((_) async => _plan());
      when(
        () => repository.listEmergencyPlanAcks('p1'),
      ).thenAnswer((_) async => []);
      final c = EmergencyPlansController(
        repository: repository,
        session: session,
      );
      await c.openPlan('p1');
      expect(
        await c.recordAck(subjectType: 'participant', subjectId: ' '),
        isNull,
      );
      verifyNever(() => repository.createEmergencyPlanAck(any(), any()));
    });
  });

  group('repository pending plans for worker', () {
    late _MockQualityRemote remote;
    late QualityRepository repo;

    setUp(() {
      remote = _MockQualityRemote();
      repo = QualityRepository(remote: remote);
    });

    test('trusts server pending_ack hint', () async {
      when(
        () => remote.listEmergencyPlans(limit: any(named: 'limit')),
      ).thenAnswer(
        (_) async => [
          _plan(id: 'a', pendingAck: true),
          _plan(id: 'b', pendingAck: false),
        ],
      );
      final pending = await repo.listPendingEmergencyPlansForWorker('w1');
      expect(pending.map((p) => p.id), ['a']);
      verifyNever(() => remote.listEmergencyPlanAcks(any()));
    });

    test('falls back to ack list for current contractor', () async {
      when(
        () => remote.listEmergencyPlans(limit: any(named: 'limit')),
      ).thenAnswer((_) async => [_plan(id: 'a'), _plan(id: 'b')]);
      when(
        () => remote.listEmergencyPlanAcks('a'),
      ).thenAnswer((_) async => [_ack(planId: 'a', subjectId: 'w1')]);
      when(() => remote.listEmergencyPlanAcks('b')).thenAnswer(
        (_) async => [
          _ack(planId: 'b', subjectId: 'w9'),
          _ack(planId: 'b', type: 'participant', subjectId: 'w1'),
        ],
      );
      final pending = await repo.listPendingEmergencyPlansForWorker('w1');
      expect(pending.map((p) => p.id), ['b']);
    });

    test('list failure or ack failure yields no nag', () async {
      when(
        () => remote.listEmergencyPlans(limit: any(named: 'limit')),
      ).thenThrow(
        const AppFailure(
          code: 'forbidden',
          message: 'no',
          presentation: AppFailurePresentation.toast,
        ),
      );
      expect(await repo.listPendingEmergencyPlansForWorker('w1'), isEmpty);

      when(
        () => remote.listEmergencyPlans(limit: any(named: 'limit')),
      ).thenAnswer((_) async => [_plan(id: 'a')]);
      when(() => remote.listEmergencyPlanAcks('a')).thenThrow(
        const AppFailure(
          code: 'forbidden',
          message: 'no',
          presentation: AppFailurePresentation.toast,
        ),
      );
      expect(await repo.listPendingEmergencyPlansForWorker('w1'), isEmpty);
    });
  });

  group('worker ack controller + banner', () {
    SessionService workerSession() {
      final s = sessionFor(
        const JwtClaims(
          sub: 'u9',
          tenantId: 't1',
          permissions: [],
          actorType: 'contractor',
          iat: 1,
          exp: 2,
          contractorId: 'w1',
        ),
      );
      s.contractorId.value = 'w1';
      return s;
    }

    test('loads pending plans and removes one after ack', () async {
      when(
        () => repository.listPendingEmergencyPlansForWorker('w1'),
      ).thenAnswer((_) async => [_plan(id: 'a'), _plan(id: 'b')]);
      when(
        () => repository.createContractorEmergencyPlanAck('a', any()),
      ).thenAnswer((_) async => _ack(planId: 'a'));

      final c = WorkerEmergencyAckController(
        repository: repository,
        session: workerSession(),
      );
      await c.load();
      expect(c.pending, hasLength(2));
      expect(c.showBanner, isTrue);

      expect(await c.acknowledge('a'), isTrue);
      verify(
        () => repository.createContractorEmergencyPlanAck('a', {
          'method': 'in_app',
        }),
      ).called(1);
      expect(c.pending.map((p) => p.id), ['b']);

      c.dismiss();
      expect(c.showBanner, isFalse);
    });

    test('failed ack keeps plan pending', () async {
      when(
        () => repository.listPendingEmergencyPlansForWorker('w1'),
      ).thenAnswer((_) async => [_plan(id: 'a')]);
      when(
        () => repository.createContractorEmergencyPlanAck('a', any()),
      ).thenThrow(
        const AppFailure(
          code: 'server',
          message: 'boom',
          presentation: AppFailurePresentation.toast,
        ),
      );
      final c = WorkerEmergencyAckController(
        repository: repository,
        session: workerSession(),
      );
      await c.load();
      expect(await c.acknowledge('a'), isFalse);
      expect(c.pending, hasLength(1));
    });

    test('staff session never shows banner', () async {
      final c = WorkerEmergencyAckController(
        repository: repository,
        session: session,
      );
      await c.load();
      expect(c.pending, isEmpty);
      expect(c.showBanner, isFalse);
      verifyNever(() => repository.listPendingEmergencyPlansForWorker(any()));
    });

    testWidgets('banner → sheet → acknowledge', (tester) async {
      when(
        () => repository.listPendingEmergencyPlansForWorker('w1'),
      ).thenAnswer((_) async => [_plan(id: 'a')]);
      when(
        () => repository.createContractorEmergencyPlanAck('a', any()),
      ).thenAnswer((_) async => _ack(planId: 'a'));

      final c = Get.put(
        WorkerEmergencyAckController(
          repository: repository,
          session: workerSession(),
        ),
      );
      await tester.runAsync(c.load);

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: WorkerEmergencyPlanBanner())),
      );
      expect(
        find.text('1 emergency plan needs your acknowledgement'),
        findsOne,
      );

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Bushfire plan'), findsOneWidget);

      await tester.tap(find.text('Acknowledge'));
      await tester.pumpAndSettle();
      verify(
        () => repository.createContractorEmergencyPlanAck('a', any()),
      ).called(1);
      expect(
        find.text('All caught up — nothing to acknowledge.'),
        findsOneWidget,
      );
    });

    testWidgets('banner is hidden when controller is not registered', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: WorkerEmergencyPlanBanner())),
      );
      expect(find.byType(MaterialBanner), findsNothing);
    });
  });
}
