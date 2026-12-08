import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/app/constants/app_permissions.dart';
import 'package:rostiq/app/data/repositories/auth_repository.dart';
import 'package:rostiq/core/auth/jwt_claims.dart';
import 'package:rostiq/core/errors/app_failure.dart';
import 'package:rostiq/core/services/session_service.dart';
import 'package:rostiq/core/services/token_storage.dart';
import 'package:rostiq/features/contractor_onboarding/data/onboarding_progress_store.dart';
import 'package:rostiq/features/quality/controllers/audit_cycles_controller.dart';
import 'package:rostiq/features/quality/controllers/auditor_share_controller.dart';
import 'package:rostiq/features/quality/controllers/commission_notifications_controller.dart';
import 'package:rostiq/features/quality/controllers/key_personnel_controller.dart';
import 'package:rostiq/features/quality/data/datasources/quality_remote_datasource.dart';
import 'package:rostiq/features/quality/data/models/audit_cycle_models.dart';
import 'package:rostiq/features/quality/data/models/commission_notification_models.dart';
import 'package:rostiq/features/quality/data/models/key_personnel_models.dart';
import 'package:rostiq/features/quality/data/models/policy_models.dart';
import 'package:rostiq/features/quality/data/models/quality_config_models.dart';
import 'package:rostiq/features/quality/data/repositories/quality_repository.dart';
import 'package:rostiq/features/quality/views/auditor_share_view.dart';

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

QualityConfigOut _config({int? capDays = 14, Object? share}) =>
    QualityConfigOut(
      tenantId: 't1',
      effective: QualityConfigEffective(
        capDefaultDueDays: capDays,
        auditExternalShare: share,
      ),
    );

Map<String, dynamic> _cycleJson({String id = 'c1'}) => {
  'id': id,
  'tenant_id': 't1',
  'audit_type': 'certification',
  'status': 'planned',
  'auditor_org': 'QA Pty Ltd',
  'scheduled_stage1_at': '2027-02-01T00:00:00Z',
  'sample_period_from': '2026-07-01',
  'sample_period_to': '2026-12-31',
  'created_at': '2026-12-01T00:00:00Z',
  'updated_at': '2026-12-02T00:00:00Z',
};

AuditCycleOut _cycle({String id = 'c1'}) =>
    AuditCycleOut.fromJson(_cycleJson(id: id));

PolicyOut _policy({
  String id = 'p1',
  bool requiresAck = true,
  String status = 'active',
  String? version = '2',
  Map<String, dynamic> extra = const {},
}) => PolicyOut.fromJson({
  'id': id,
  'tenant_id': 't1',
  'title': 'Restrictive practices',
  'version': version,
  'requires_worker_ack': requiresAck,
  'status': status,
  'created_at': '2026-01-01T00:00:00Z',
  ...extra,
});

PolicyAckOut _policyAck({String contractorId = 'w1', String? version = '2'}) =>
    PolicyAckOut.fromJson({
      'id': 'a-$contractorId',
      'policy_id': 'p1',
      'contractor_id': contractorId,
      'policy_version': version,
      'method': 'in_app',
      'acknowledged_at': '2026-07-01T00:00:00Z',
    });

void main() {
  late Directory storageDirectory;
  late _MockQualityRepository repository;

  JwtClaims claimsFor(List<String> perms) => JwtClaims(
    sub: 'u1',
    tenantId: 't1',
    permissions: perms,
    actorType: 'tenant_member',
    iat: 1,
    exp: 2,
  );

  SessionService sessionFor(List<String> perms) => SessionService(
    tokenStorage: _FakeTokenStorage()..claims = claimsFor(perms),
    authRepository: _MockAuthRepository(),
    onboardingProgressStore: OnboardingProgressStore(),
  );

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp('rostiq_fe5_');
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
    repository = _MockQualityRepository();
  });

  tearDown(Get.reset);

  group('models', () {
    test('audit cycle fromJson', () {
      final c = _cycle();
      expect(c.auditType, AuditCycleType.certification);
      expect(c.auditorOrg, 'QA Pty Ltd');
      expect(c.samplePeriodFrom, isNotNull);
      expect(c.status, 'planned');
    });

    test('participant: opted-out cannot generate a pack', () {
      final selected = AuditCycleParticipantOut.fromJson({
        'id': 'pp1',
        'cycle_id': 'c1',
        'client_id': 'cl1',
        'client_name': 'Alex',
        'selected_in_sample': true,
        'opted_out': false,
      });
      final optedOut = AuditCycleParticipantOut.fromJson({
        'id': 'pp2',
        'cycle_id': 'c1',
        'client_id': 'cl2',
        'opted_out': true,
        'selected_in_sample': true,
      });
      expect(selected.canGeneratePack, isTrue);
      expect(optedOut.canGeneratePack, isFalse);
    });

    test('participant reads BE client_display_name', () {
      final p = AuditCycleParticipantOut.fromJson({
        'id': 'pp1',
        'cycle_id': 'c1',
        'client_id': 'c2000001-0002-4002-8002-000000000001',
        'client_display_name': 'Amelia Torres',
      });
      expect(p.clientName, 'Amelia Torres');
    });

    test('participant PATCH never sets opted_out and selected together', () {
      expect(
        () => AuditCycleRequests.participantPatch(
          optedOut: true,
          selectedInSample: true,
        ),
        throwsArgumentError,
      );
      expect(AuditCycleRequests.participantPatch(optedOut: true), {
        'opted_out': true,
      });
      final notify = AuditCycleRequests.participantPatch(
        notified: true,
        method: 'email',
      );
      expect(notify.containsKey('notified_at'), isTrue);
      expect(notify.containsKey('notified'), isFalse);
      expect(notify['method'], 'email');
    });

    test('sample size keeps the API disclaimer', () {
      final s = SampleSizeOut.fromJson({
        'population': 40,
        'recommended_sample_size': 8,
        'disclaimer': 'Indicative only.',
      });
      expect(s.population, 40);
      expect(s.recommendedSampleSize, 8);
      expect(s.disclaimer, 'Indicative only.');
    });

    test('CAP fromJson + overdue/closed helpers', () {
      final cap = CapOut.fromJson({
        'id': 'cap1',
        'cycle_id': 'c1',
        'finding_rating': '0_major',
        'finding_description': 'Missing training records',
        'due_date': '2026-01-01',
        'status': 'open',
        'created_at': '2026-01-01T00:00:00Z',
      });
      expect(cap.isMajor, isTrue);
      expect(cap.isClosed, isFalse);
      expect(cap.isOverdue(now: DateTime(2026, 12, 5)), isTrue);
    });

    test('share create result reads token + passcode (flat or nested)', () {
      final flat = AuditorShareCreateResult.fromJson({
        'id': 'l1',
        'cycle_id': 'c1',
        'token': 'tok',
        'passcode': 'pass',
        'created_at': '2026-12-01T00:00:00Z',
      });
      expect(flat.token, 'tok');
      expect(flat.passcode, 'pass');
      expect(flat.publicPath, '/auditor/tok');

      final nested = AuditorShareCreateResult.fromJson({
        'token': 'tok2',
        'passcode': 'p2',
        'link': {
          'id': 'l2',
          'cycle_id': 'c1',
          'created_at': '2026-12-01T00:00:00Z',
        },
      });
      expect(nested.link.id, 'l2');
      expect(nested.token, 'tok2');
    });

    test('policy fromJson + review state', () {
      final p = _policy(extra: {'review_due_date': '2020-01-01'});
      expect(p.requiresWorkerAck, isTrue);
      expect(p.isActive, isTrue);
      expect(p.version, '2');
    });

    test('commission notification fromJson + request', () {
      final n = CommissionNotificationOut.fromJson({
        'id': 'n1',
        'notification_type': 'reportable_incident',
        'event_date': '2026-11-30',
        'created_at': '2026-12-01T00:00:00Z',
      });
      expect(n.isPendingLodgement, isTrue);
      expect(n.notificationType, CommissionNotificationType.reportableIncident);
    });

    test('key personnel fromJson', () {
      final k = KeyPersonnelOut.fromJson({
        'id': 'k1',
        'full_name': 'Jo Director',
        'role_title': 'Director',
        'start_date': '2025-01-01',
        'created_at': '2026-01-01T00:00:00Z',
      });
      expect(k.fullName, 'Jo Director');
      expect(k.suitabilityCheckedAt, isNull);
    });
  });

  group('AuditCyclesController RBAC', () {
    test('read-only auditor cannot create a cycle', () async {
      final c = AuditCyclesController(
        repository: repository,
        session: sessionFor(const [AppPermissions.qualityRiskRead]),
      );
      expect(c.canRead, isTrue);
      expect(c.canManage, isFalse);
      expect(c.isReadOnly, isTrue);

      final created = await c.createCycle(
        auditType: AuditCycleType.verification,
      );
      expect(created, isNull);
      verifyNever(() => repository.createAuditCycle(any()));
    });

    test('manager can create a cycle', () async {
      when(
        () => repository.createAuditCycle(any()),
      ).thenAnswer((_) async => _cycle());
      when(
        () => repository.listAuditCycles(),
      ).thenAnswer((_) async => [_cycle()]);
      final c = AuditCyclesController(
        repository: repository,
        session: sessionFor(const [AppPermissions.qualityRiskManage]),
      );
      final created = await c.createCycle(
        auditType: AuditCycleType.certification,
        auditorOrg: 'QA Pty Ltd',
      );
      expect(created?.id, 'c1');
      expect(c.isReadOnly, isFalse);
    });

    test(
      'read-only auditor cannot mint share links even when flag is on',
      () async {
        final c = AuditCyclesController(
          repository: repository,
          session: sessionFor(const [AppPermissions.qualityRiskRead]),
        );
        c.config.value = _config(share: true);
        c.selected.value = _cycle();
        expect(c.canViewShareLinks, isTrue);
        expect(c.canMintShare, isFalse);
        expect(await c.mintShareLink(), isNull);
        verifyNever(() => repository.createShareLink(any(), any()));
      },
    );
  });

  group('CAP default due date', () {
    test('comes from config cap_default_due_days (not a hard-coded 7)', () {
      final c = AuditCyclesController(
        repository: repository,
        session: sessionFor(const [AppPermissions.qualityRiskManage]),
      );
      c.config.value = _config(capDays: 14);
      final now = DateTime(2026, 12, 5);
      expect(c.capDefaultDueDays, 14);
      expect(c.defaultCapDueDate(now: now), DateTime(2026, 12, 19));
      expect(c.defaultCapDueDate(now: now), isNot(DateTime(2026, 12, 12)));

      c.config.value = _config(capDays: 30);
      expect(c.defaultCapDueDate(now: now), DateTime(2027, 1, 4));
    });

    test('unknown config yields no default (server decides)', () {
      final c = AuditCyclesController(
        repository: repository,
        session: sessionFor(const [AppPermissions.qualityRiskManage]),
      );
      expect(c.defaultCapDueDate(now: DateTime(2026, 12, 5)), isNull);
      c.config.value = _config(capDays: null);
      expect(c.defaultCapDueDate(now: DateTime(2026, 12, 5)), isNull);
    });
  });

  group('external share flag gating', () {
    AuditCyclesController build() => AuditCyclesController(
      repository: repository,
      session: sessionFor(const [AppPermissions.qualityRiskManage]),
    );

    test('hidden when audit_external_share is false / missing', () {
      final c = build();
      expect(c.shareEnabled, isFalse);
      expect(c.canMintShare, isFalse);
      expect(c.canViewShareLinks, isFalse);

      c.config.value = _config(share: false);
      expect(c.canMintShare, isFalse);
    });

    test('shown when flag is true (bool or {enabled: true})', () {
      final c = build();
      c.config.value = _config(share: true);
      expect(c.canMintShare, isTrue);
      c.config.value = _config(share: {'enabled': true});
      expect(c.canMintShare, isTrue);
      c.config.value = _config(share: {'enabled': false});
      expect(c.canMintShare, isFalse);
    });

    test(
      'mint posts to the repository and returns the one-time secrets',
      () async {
        when(() => repository.createShareLink(any(), any())).thenAnswer(
          (_) async => AuditorShareCreateResult.fromJson({
            'id': 'l1',
            'cycle_id': 'c1',
            'token': 'tok',
            'passcode': 'pass',
            'created_at': '2026-12-01T00:00:00Z',
          }),
        );
        when(
          () => repository.listShareLinks(any()),
        ).thenAnswer((_) async => []);
        final c = build();
        c.config.value = _config(share: true);
        c.selected.value = _cycle();
        final r = await c.mintShareLink(maxUses: 3, label: 'Stage 1');
        expect(r?.token, 'tok');
        expect(r?.passcode, 'pass');
      },
    );
  });

  group('policies: worker pending helper', () {
    test('pure helper', () {
      final p = _policy();
      expect(PolicyPending.isPendingFor(p, const [], 'w1'), isTrue);
      expect(PolicyPending.isPendingFor(p, [_policyAck()], 'w1'), isFalse);
      // Ack of an older version still needs re-acknowledging.
      expect(
        PolicyPending.isPendingFor(p, [_policyAck(version: '1')], 'w1'),
        isTrue,
      );
      // Another worker's ack does not count.
      expect(
        PolicyPending.isPendingFor(p, [_policyAck(contractorId: 'w2')], 'w1'),
        isTrue,
      );
      expect(
        PolicyPending.isPendingFor(_policy(requiresAck: false), const [], 'w1'),
        isFalse,
      );
      expect(
        PolicyPending.isPendingFor(_policy(status: 'archived'), const [], 'w1'),
        isFalse,
      );
      expect(
        PolicyPending.isPendingFor(
          _policy(extra: {'pending_ack': false}),
          const [],
          'w1',
        ),
        isFalse,
      );
    });

    test('repository uses contractor pending endpoint', () async {
      final remote = _MockQualityRemote();
      final repo = QualityRepository(remote: remote);
      when(() => remote.listPendingPoliciesForWorker()).thenAnswer(
        (_) async => [_policy(id: 'b')],
      );

      final pending = await repo.listPendingPoliciesForWorker('w1');
      expect(pending.map((p) => p.id), ['b']);
      verify(() => remote.listPendingPoliciesForWorker()).called(1);
      verifyNever(() => remote.listPolicies(limit: any(named: 'limit')));
    });

    test(
      'permission errors yield an empty list (banner stays hidden)',
      () async {
        final remote = _MockQualityRemote();
        final repo = QualityRepository(remote: remote);
        when(() => remote.listPendingPoliciesForWorker()).thenThrow(
          const AppFailure(
            code: 'forbidden',
            message: 'no',
            presentation: AppFailurePresentation.toast,
            statusCode: 403,
          ),
        );
        expect(await repo.listPendingPoliciesForWorker('w1'), isEmpty);
      },
    );
  });

  group('commission notifications export', () {
    test('csv and pdf go through the repository', () async {
      when(
        () => repository.exportCommissionNotifications(
          format: any(named: 'format'),
        ),
      ).thenAnswer((_) async => Uint8List.fromList('a,b\n'.codeUnits));
      final c = CommissionNotificationsController(
        repository: repository,
        session: sessionFor(const [AppPermissions.qualityPoliciesRead]),
      );
      expect(c.canManage, isFalse);

      // The file-save step may fail in unit tests; the API call is what counts.
      try {
        await c.exportRegister();
      } catch (_) {}
      try {
        await c.exportRegister(format: 'pdf');
      } catch (_) {}
      verify(
        () => repository.exportCommissionNotifications(format: 'csv'),
      ).called(1);
      verify(
        () => repository.exportCommissionNotifications(format: 'pdf'),
      ).called(1);
    });
  });

  group('key personnel permissions', () {
    test('read gate accepts tenants or policies permissions', () {
      for (final perm in const [
        AppPermissions.tenantsRead,
        AppPermissions.tenantsManage,
        AppPermissions.qualityPoliciesRead,
        AppPermissions.qualityPoliciesManage,
      ]) {
        expect(
          sessionFor([perm]).hasAny(KeyPersonnelController.readAnyOf),
          isTrue,
          reason: perm,
        );
      }
      expect(
        sessionFor(const [
          AppPermissions.qualityRiskRead,
        ]).hasAny(KeyPersonnelController.readAnyOf),
        isFalse,
      );
    });
  });

  group('AuditorShareView passcode gate', () {
    Future<void> pump(WidgetTester tester) async {
      Get.put(AuditorShareController(repository: repository, token: 'tok'));
      await tester.pumpWidget(const MaterialApp(home: AuditorShareView()));
      await tester.pump();
    }

    testWidgets('shows the gate first and keeps content locked', (
      tester,
    ) async {
      await pump(tester);
      expect(find.byKey(const Key('auditor-passcode-field')), findsOneWidget);
      expect(find.byKey(const Key('auditor-download-zip')), findsNothing);
      verifyNever(
        () => repository.getPublicAuditorShare(
          any(),
          passcode: any(named: 'passcode'),
        ),
      );
    });

    testWidgets('wrong passcode shows an error and stays locked', (
      tester,
    ) async {
      when(
        () => repository.getPublicAuditorShare(
          any(),
          passcode: any(named: 'passcode'),
        ),
      ).thenThrow(
        const AppFailure(
          code: 'unauthorized',
          message: 'Invalid passcode',
          presentation: AppFailurePresentation.inline,
          statusCode: 401,
        ),
      );
      await pump(tester);
      await tester.enterText(
        find.byKey(const Key('auditor-passcode-field')),
        'wrong',
      );
      await tester.tap(find.byKey(const Key('auditor-passcode-submit')));
      await tester.pump();
      await tester.pump();
      expect(find.text('Invalid passcode'), findsWidgets);
      expect(find.byKey(const Key('auditor-download-zip')), findsNothing);
    });

    testWidgets('correct passcode reveals the read-only content', (
      tester,
    ) async {
      when(
        () => repository.getPublicAuditorShare('tok', passcode: 'good'),
      ).thenAnswer(
        (_) async => PublicAuditorShareOut.fromJson({
          'schema': 'auditor_share.v1',
          'cycle': _cycleJson(),
          'participants': <Map<String, dynamic>>[],
          'caps': <Map<String, dynamic>>[],
          'disclaimer': 'Read-only extract.',
        }),
      );
      await pump(tester);
      await tester.enterText(
        find.byKey(const Key('auditor-passcode-field')),
        'good',
      );
      await tester.tap(find.byKey(const Key('auditor-passcode-submit')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('auditor-passcode-field')), findsNothing);
      expect(find.byKey(const Key('auditor-download-zip')), findsOneWidget);
    });
  });
}
