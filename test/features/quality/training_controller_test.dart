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
import 'package:rostiq/features/credentials/data/repositories/credentials_repository.dart';
import 'package:rostiq/features/engagements/data/repositories/engagements_repository.dart';
import 'package:rostiq/features/quality/controllers/training_controller.dart';
import 'package:rostiq/features/quality/data/models/training_models.dart';
import 'package:rostiq/features/quality/data/repositories/quality_repository.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockQualityRepository extends Mock implements QualityRepository {}

class _MockCredentialsRepository extends Mock
    implements CredentialsRepository {}

class _MockEngagementsRepository extends Mock
    implements EngagementsRepository {}

class _FakeTokenStorage extends Fake implements TokenStorage {
  JwtClaims? claims;

  @override
  JwtClaims? get jwtClaims => claims;

  @override
  String? get accessToken => claims == null ? null : 'token';
}

TrainingRecordOut _record({
  String id = 'tr1',
  String topic = 'CPR',
  DateTime? completedOn,
  DateTime? expiresOn,
  int? refresherMonths,
}) => TrainingRecordOut(
  id: id,
  contractorId: 'w1',
  topic: topic,
  status: 'completed',
  completedOn: completedOn,
  expiresOn: expiresOn,
  refresherMonths: refresherMonths,
);

TrainingMatrixRowOut _matrixRow() => const TrainingMatrixRowOut(
  id: 'm1',
  roleId: 'role1',
  topic: 'CPR',
  isMandatory: true,
  refresherMonths: 12,
  enforceRosterGate: true,
);

TrainingGapOut _gap(String reason) => TrainingGapOut(
  contractorId: 'w1',
  topic: 'CPR',
  gapReason: reason,
  isMandatory: true,
  enforceRosterGate: false,
);

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockQualityRepository repository;
  late _MockCredentialsRepository credentials;
  late _MockEngagementsRepository engagements;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp('rostiq_training_');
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

  SessionService buildSession(List<String> permissions) {
    tokenStorage = _FakeTokenStorage()
      ..claims = JwtClaims(
        sub: 'u1',
        tenantId: 't1',
        permissions: permissions,
        actorType: 'tenant_member',
        iat: 1,
        exp: 2,
      );
    return SessionService(
      tokenStorage: tokenStorage,
      authRepository: _MockAuthRepository(),
      onboardingProgressStore: OnboardingProgressStore(),
    );
  }

  TrainingController buildController() => TrainingController(
    repository: repository,
    credentialsRepository: credentials,
    engagementsRepository: engagements,
    session: session,
  );

  setUp(() {
    Get.reset();
    Get.testMode = true;
    session = buildSession([
      'workforce.training.read',
      'workforce.training.manage',
    ]);
    repository = _MockQualityRepository();
    credentials = _MockCredentialsRepository();
    engagements = _MockEngagementsRepository();

    when(() => repository.listTrainingMatrix(
          roleId: any(named: 'roleId'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => [_matrixRow()]);
    when(() => repository.listTrainingRecords(
          contractorId: any(named: 'contractorId'),
          topic: any(named: 'topic'),
          status: any(named: 'status'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => const []);
    when(() => repository.listTrainingGaps(
          contractorId: any(named: 'contractorId'),
          roleId: any(named: 'roleId'),
          topic: any(named: 'topic'),
        )).thenAnswer((_) async => [_gap('missing'), _gap('expired')]);
    when(() => repository.listSupervisionSessions(
          contractorId: any(named: 'contractorId'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        )).thenAnswer((_) async => const []);
    when(() => credentials.listRiskAssessedRoles(
          includeEnded: any(named: 'includeEnded'),
        )).thenAnswer((_) async => const []);
    when(() => engagements.listTenantEngagements())
        .thenAnswer((_) async => const []);
  });

  tearDown(Get.reset);

  group('permissions', () {
    test('manage allows edits; read-only does not', () async {
      expect(buildController().canManage, isTrue);

      session = buildSession(['workforce.training.read']);
      final readOnly = buildController();
      expect(readOnly.canRead, isTrue);
      expect(readOnly.isReadOnly, isTrue);
      expect(
        await readOnly.saveMatrixItem(topic: 'CPR'),
        isFalse,
      );
      verifyNever(() => repository.createTrainingMatrixItem(any()));
      expect(
        await readOnly.createSession(
          contractorId: 'w1',
          sessionDate: DateTime(2026, 12, 1),
        ),
        isNull,
      );
      verifyNever(() => repository.createSupervisionSession(any()));
    });
  });

  group('matrix', () {
    test('loads matrix and resolves cells by role + topic', () async {
      final c = buildController();
      await c.loadMatrix();
      expect(c.matrix, hasLength(1));
      expect(c.matrixTopics, ['CPR']);
      expect(c.matrixRoleIds, ['role1']);
      expect(c.matrixCell('role1', 'cpr')?.id, 'm1');
      expect(c.matrixCell(null, 'CPR'), isNull);
    });

    test('create posts role + gate fields', () async {
      when(() => repository.createTrainingMatrixItem(any()))
          .thenAnswer((_) async => _matrixRow());
      final c = buildController();
      final ok = await c.saveMatrixItem(
        roleId: 'role1',
        topic: ' CPR ',
        refresherMonths: 12,
        enforceRosterGate: true,
      );
      expect(ok, isTrue);
      verify(() => repository.createTrainingMatrixItem(any(
            that: isA<Map<String, dynamic>>()
                .having((m) => m['risk_assessed_role_id'], 'role', 'role1')
                .having((m) => m['topic'], 'topic', 'CPR')
                .having((m) => m['refresher_months'], 'months', 12)
                .having((m) => m['enforce_roster_gate'], 'gate', true),
          ))).called(1);
    });
  });

  group('records + refresher alerts', () {
    test('flags expired and soon-due records, ignores superseded ones', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      when(() => repository.listTrainingRecords(
            contractorId: any(named: 'contractorId'),
            topic: any(named: 'topic'),
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            offset: any(named: 'offset'),
          )).thenAnswer(
        (_) async => [
          // Old expired CPR superseded by a fresh one -> no alert.
          _record(
            id: 'old',
            completedOn: today.subtract(const Duration(days: 800)),
            expiresOn: today.subtract(const Duration(days: 400)),
          ),
          _record(
            id: 'new',
            completedOn: today.subtract(const Duration(days: 30)),
            expiresOn: today.add(const Duration(days: 335)),
          ),
          _record(
            id: 'expired',
            topic: 'First Aid',
            completedOn: today.subtract(const Duration(days: 500)),
            expiresOn: today.subtract(const Duration(days: 5)),
          ),
          _record(
            id: 'soon',
            topic: 'Manual Handling',
            completedOn: today.subtract(const Duration(days: 340)),
            expiresOn: today.add(const Duration(days: 20)),
          ),
        ],
      );
      final c = buildController();
      await c.loadRecords();
      expect(c.refresherAlerts.map((r) => r.id), ['expired', 'soon']);

      c.setRefresherAlertsOnly(true);
      expect(c.visibleRecords.map((r) => r.id), ['expired', 'soon']);
    });

    test('derives expiry from refresher months when expires_on missing', () {
      final r = _record(
        completedOn: DateTime(2026, 1, 31),
        refresherMonths: 1,
      );
      expect(r.effectiveExpiry, DateTime(2026, 2, 28));
      expect(
        r.isExpired(now: DateTime(2026, 3, 1)),
        isTrue,
      );
    });

    test('createRecord posts ISO dates and reloads', () async {
      when(() => repository.createTrainingRecord(any()))
          .thenAnswer((_) async => _record());
      final c = buildController();
      final created = await c.createRecord(
        contractorId: 'w1',
        topic: 'CPR',
        trainingProvider: 'Red Cross',
        completedOn: DateTime(2026, 12, 1),
        refresherMonths: 12,
      );
      expect(created?.id, 'tr1');
      verify(() => repository.createTrainingRecord(any(
            that: isA<Map<String, dynamic>>()
                .having((m) => m['contractor_id'], 'worker', 'w1')
                .having((m) => m['completed_on'], 'completed', '2026-12-01')
                .having((m) => m['training_provider'], 'provider', 'Red Cross'),
          ))).called(1);
      verify(() => repository.listTrainingRecords(
            contractorId: any(named: 'contractorId'),
            topic: any(named: 'topic'),
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            offset: any(named: 'offset'),
          )).called(1);
    });

    test('uploadCertificate is a no-op without a document pipeline', () async {
      final c = buildController();
      final id = await c.uploadCertificate(
        recordId: 'tr1',
        filename: 'cert.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      );
      expect(id, isNull);
      verifyNever(() => repository.patchTrainingRecord(any(), any()));
    });
  });

  group('gap report', () {
    test('filters by reason client-side and passes server filters', () async {
      final c = buildController();
      await c.loadGaps();
      expect(c.gaps, hasLength(2));
      expect(c.gapReasons, ['expired', 'missing']);

      c.setGapReason('expired');
      expect(c.visibleGaps.single.gapReason, 'expired');

      c.gapWorkerFilter.value = 'w1';
      c.gapTopicFilter.value = 'CPR';
      await c.loadGaps();
      verify(() => repository.listTrainingGaps(
            contractorId: 'w1',
            roleId: null,
            topic: 'CPR',
          )).called(1);
    });
  });

  group('supervision', () {
    test('createSession sends supervisor, signoff and dates', () async {
      when(() => repository.createSupervisionSession(any())).thenAnswer(
        (_) async => const SupervisionSessionOut(
          id: 's1',
          contractorId: 'w1',
          competencySignoff: true,
        ),
      );
      final c = buildController();
      final created = await c.createSession(
        contractorId: 'w1',
        sessionDate: DateTime(2026, 12, 5),
        sessionType: 'observation',
        notes: ' Went well ',
        competencySignoff: true,
        nextDueDate: DateTime(2027, 3, 5),
      );
      expect(created?.id, 's1');
      verify(() => repository.createSupervisionSession(any(
            that: isA<Map<String, dynamic>>()
                .having((m) => m['supervisor_user_id'], 'supervisor', 'u1')
                .having((m) => m['session_date'], 'date', '2026-12-05')
                .having((m) => m['next_due_date'], 'next', '2027-03-05')
                .having((m) => m['competency_signoff'], 'signoff', true)
                .having((m) => m['notes'], 'notes', 'Went well'),
          ))).called(1);
    });
  });

  group('models', () {
    test('defensive fromJson accepts alternate keys and missing fields', () {
      final row = TrainingMatrixRowOut.fromJson({
        'id': 'm9',
        'role_id': 'r9',
        'topic': 'Medication',
      });
      expect(row.roleId, 'r9');
      expect(row.isMandatory, isTrue);
      expect(row.enforceRosterGate, isFalse);

      final gap = TrainingGapOut.fromJson({
        'contractor_id': 'w2',
        'worker_name': 'Sam',
        'topic': 'CPR',
        'reason': 'expired',
      });
      expect(gap.contractorName, 'Sam');
      expect(gap.gapReason, 'expired');

      final s = SupervisionSessionOut.fromJson({
        'id': 's2',
        'contractor_id': 'w2',
        'session_date': '2026-12-01',
        'next_due_date': '2020-01-01',
      });
      expect(s.competencySignoff, isFalse);
      expect(s.isNextDueOverdue(), isTrue);
    });
  });
}
