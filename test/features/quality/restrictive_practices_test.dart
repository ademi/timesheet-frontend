import 'dart:io';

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
import 'package:rostiq/features/quality/controllers/ndis_incidents_controller.dart';
import 'package:rostiq/features/quality/controllers/restrictive_practices_controller.dart';
import 'package:rostiq/features/quality/data/models/ndis_incident_models.dart';
import 'package:rostiq/features/quality/data/models/quality_config_models.dart';
import 'package:rostiq/features/quality/data/models/restrictive_practice_models.dart';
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

QualityConfigOut _config({required bool module2a}) => QualityConfigOut(
  tenantId: 't1',
  effective: QualityConfigEffective(module2aEnabled: module2a),
);

Map<String, dynamic> _practiceJson({
  String id = 'rp-1',
  String from = '2026-01-01',
  String? to = '2026-06-30',
}) => {
  'id': id,
  'tenant_id': 't1',
  'client_id': 'c1',
  'client_name': 'Jane Citizen',
  'practice_type': 'physical',
  'state_authorisation_ref': 'VIC-123',
  'authorised_from': from,
  'authorised_to': to,
  'practitioner_name': 'Dr Smith',
  'practitioner_ndis_id': 'N-1',
  'bsp_document_id': 'doc-1',
  'status': 'active',
  'created_at': '2026-01-01T00:00:00Z',
  'updated_at': '2026-01-01T00:00:00Z',
};

Map<String, dynamic> _useJson({
  String id = 'use-1',
  bool wasAuthorised = false,
  String? linkedIncidentId,
}) => {
  'id': id,
  'practice_id': 'rp-1',
  'client_id': 'c1',
  'visit_id': 'v1',
  'used_at': '2026-12-05T10:00:00Z',
  'duration_minutes': 15,
  'was_authorised': wasAuthorised,
  'circumstances': 'Client at risk of harm',
  'deescalation_tried': 'Verbal prompts',
  'linked_incident_id': linkedIncidentId,
};

void main() {
  late _FakeTokenStorage tokenStorage;
  late SessionService session;
  late _MockQualityRepository repository;
  late Directory storageDirectory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storageDirectory = await Directory.systemTemp.createTemp(
      'rostiq_restrictive_practices_',
    );
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getApplicationDocumentsDirectory' ||
              call.method == 'getTemporaryDirectory' ||
              call.method == 'getDownloadsDirectory') {
            return storageDirectory.path;
          }
          return null;
        });
    // Native share sheet used by the io download helper.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/share'),
          (MethodCall call) async => null,
        );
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
    tokenStorage.claims = JwtClaims(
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

  RestrictivePracticesController buildController() =>
      RestrictivePracticesController(repository: repository, session: session);

  setUp(() {
    Get.reset();
    Get.testMode = true;
    NdisIncidentsController.pendingCreateIncident = null;
    tokenStorage = _FakeTokenStorage();
    session = buildSession(const [
      'quality.rp.read',
      'quality.rp.manage',
      'quality.incidents.manage',
    ]);
    repository = _MockQualityRepository();

    when(
      () => repository.getQualityConfig(),
    ).thenAnswer((_) async => _config(module2a: true));
    when(
      () => repository.listRestrictivePractices(
        clientId: any(named: 'clientId'),
        status: any(named: 'status'),
        practiceType: any(named: 'practiceType'),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer(
      (_) async => [RestrictivePracticeOut.fromJson(_practiceJson())],
    );
    when(
      () => repository.listRestrictivePracticeUses(
        any(),
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) async => const []);
  });

  tearDown(() {
    NdisIncidentsController.pendingCreateIncident = null;
    Get.reset();
  });

  group('models', () {
    test('practice parses JSON and exposes type + auth window', () {
      final p = RestrictivePracticeOut.fromJson(_practiceJson());
      expect(p.typeEnum, RestrictivePracticeType.physical);
      expect(p.typeLabel, 'Physical restraint');
      expect(p.stateAuthorisationRef, 'VIC-123');
      expect(p.bspDocumentId, 'doc-1');
      expect(p.practitionerName, 'Dr Smith');
      expect(p.authorisedFrom, DateTime(2026, 1, 1));
      expect(p.isAuthorisedAt(DateTime(2026, 3, 1)), isTrue);
      expect(p.isAuthorisedAt(DateTime(2026, 6, 30, 23, 59)), isTrue);
      expect(p.isAuthorisedAt(DateTime(2026, 7, 1)), isFalse);
      expect(p.isAuthorisedAt(DateTime(2025, 12, 31)), isFalse);
    });

    test('open-ended authorisation never expires', () {
      final p = RestrictivePracticeOut.fromJson(_practiceJson(to: null));
      expect(p.isExpired, isFalse);
      expect(p.isAuthorisedAt(DateTime(2040, 1, 1)), isTrue);
    });

    test('practice type round-trips all five api values', () {
      for (final v in const [
        'chemical',
        'mechanical',
        'physical',
        'environmental',
        'seclusion',
      ]) {
        expect(RestrictivePracticeType.tryParse(v)?.apiValue, v);
      }
      expect(RestrictivePracticeType.tryParse('other'), isNull);
    });

    test('create body omits blanks and formats dates', () {
      final body = RestrictivePracticeOut.toRequestBody(
        clientId: 'c1',
        practiceType: 'seclusion',
        stateAuthorisationRef: '  ',
        authorisedFrom: DateTime(2026, 2, 3),
        authorisedTo: DateTime(2026, 8, 9),
        practitionerName: ' Dr Who ',
      );
      expect(body['client_id'], 'c1');
      expect(body['practice_type'], 'seclusion');
      expect(body['authorised_from'], '2026-02-03');
      expect(body['authorised_to'], '2026-08-09');
      expect(body['practitioner_name'], 'Dr Who');
      expect(body.containsKey('state_authorisation_ref'), isFalse);
      expect(body.containsKey('bsp_document_id'), isFalse);
    });

    test('use parses JSON; unauthorised without incident needs prompt', () {
      final u = RestrictivePracticeUseOut.fromJson(_useJson());
      expect(u.wasAuthorised, isFalse);
      expect(u.durationMinutes, 15);
      expect(u.needsReportableIncident, isTrue);
    });

    test('authorised or already-linked use does not need incident prompt', () {
      expect(
        RestrictivePracticeUseOut.fromJson(
          _useJson(wasAuthorised: true),
        ).needsReportableIncident,
        isFalse,
      );
      expect(
        RestrictivePracticeUseOut.fromJson(
          _useJson(linkedIncidentId: 'inc-1'),
        ).needsReportableIncident,
        isFalse,
      );
    });

    test('use body omits was_authorised when null (API derives it)', () {
      final body = RestrictivePracticeUseOut.toRequestBody(
        usedAt: DateTime.utc(2026, 12, 5, 10),
        durationMinutes: 10,
      );
      expect(body['used_at'], '2026-12-05T10:00:00.000Z');
      expect(body['duration_minutes'], 10);
      expect(body.containsKey('was_authorised'), isFalse);
      final explicit = RestrictivePracticeUseOut.toRequestBody(
        usedAt: DateTime.utc(2026, 12, 5, 10),
        wasAuthorised: false,
      );
      expect(explicit['was_authorised'], false);
    });

    test('report month formats as YYYY-MM', () {
      expect(restrictivePracticeReportMonth(DateTime(2026, 3, 14)), '2026-03');
      expect(restrictivePracticeReportMonth(DateTime(2026, 12, 1)), '2026-12');
    });

    test('unauthorised incident prefill uses unauthorised_rp category', () {
      final practice = RestrictivePracticeOut.fromJson(_practiceJson());
      final use = RestrictivePracticeUseOut.fromJson(_useJson());
      final prefill = buildUnauthorisedRpIncidentPrefill(
        practice: practice,
        use: use,
      );
      expect(prefill.category, 'unauthorised_rp');
      expect(
        NdisIncidentCategory.tryParse(prefill.category),
        NdisIncidentCategory.unauthorisedRp,
      );
      expect(prefill.participantIds, ['c1']);
      expect(prefill.visitId, 'v1');
      expect(prefill.sourceUseId, 'use-1');
      expect(prefill.occurredAt, use.usedAt);
      expect(prefill.description, contains('Jane Citizen'));
      expect(prefill.description, contains('Verbal prompts'));
    });
  });

  group('module 2A gate', () {
    test('enabled config loads the register', () async {
      final c = buildController();
      await c.bootstrap();
      expect(c.module2aEnabled.value, isTrue);
      expect(c.practices, hasLength(1));
      verify(
        () => repository.listRestrictivePractices(
          clientId: null,
          status: null,
          practiceType: null,
          limit: 200,
          offset: 0,
        ),
      ).called(1);
    });

    test('disabled config skips the list call', () async {
      when(
        () => repository.getQualityConfig(),
      ).thenAnswer((_) async => _config(module2a: false));
      final c = buildController();
      await c.bootstrap();
      expect(c.module2aEnabled.value, isFalse);
      expect(c.isModuleDisabled, isTrue);
      verifyNever(
        () => repository.listRestrictivePractices(
          clientId: any(named: 'clientId'),
          status: any(named: 'status'),
          practiceType: any(named: 'practiceType'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        ),
      );
    });

    test('403 module_2a_disabled flips the gate and clears the list', () async {
      when(
        () => repository.getQualityConfig(),
      ).thenThrow(const AppFailure(
        code: 'unknown',
        message: 'config unreadable',
        presentation: AppFailurePresentation.toast,
      ));
      when(
        () => repository.listRestrictivePractices(
          clientId: any(named: 'clientId'),
          status: any(named: 'status'),
          practiceType: any(named: 'practiceType'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        ),
      ).thenThrow(const AppFailure(
        code: 'module_2a_disabled',
        message: 'Restrictive practices (Module 2A) is not enabled',
        presentation: AppFailurePresentation.inline,
        statusCode: 403,
      ));
      final c = buildController();
      await c.loadModuleFlag();
      expect(c.module2aEnabled.value, isNull);
      await c.loadPractices();
      expect(c.module2aEnabled.value, isFalse);
      expect(c.errorMessage.value, isNull);
      expect(c.practices, isEmpty);
    });

    test('config permission drives the audit-config link', () {
      expect(buildController().canManageConfig, isFalse);
      session = buildSession(const ['quality.rp.read', 'tenants.manage']);
      final c = buildController();
      expect(c.canManageConfig, isTrue);
      expect(c.canManage, isFalse);
      expect(c.isReadOnly, isTrue);
    });

    test('client filter is passed to the list call', () async {
      final c = buildController();
      await c.bootstrap();
      c.setClientFilter('c1');
      await Future<void>.delayed(Duration.zero);
      verify(
        () => repository.listRestrictivePractices(
          clientId: 'c1',
          status: null,
          practiceType: null,
          limit: 200,
          offset: 0,
        ),
      ).called(1);
    });

    test('AppFailure maps module_2a_disabled code', () {
      // The normalised code is used verbatim when the API sends it.
      const failure = AppFailure(
        code: 'module_2a_disabled',
        message: 'x',
        presentation: AppFailurePresentation.inline,
      );
      expect(failure.code, 'module_2a_disabled');
    });
  });

  group('usage log + create incident prompt', () {
    test('logUse posts body with explicit was_authorised=false', () async {
      final c = buildController();
      await c.bootstrap();
      await c.openPractice('rp-1');
      when(
        () => repository.createRestrictivePracticeUse('rp-1', any()),
      ).thenAnswer(
        (_) async => RestrictivePracticeUseOut.fromJson(_useJson()),
      );

      final created = await c.logUse(
        usedAt: DateTime.utc(2026, 12, 5, 10),
        durationMinutes: 15,
        wasAuthorised: false,
        circumstances: 'Client at risk of harm',
      );

      expect(created, isNotNull);
      final body =
          verify(
                () => repository.createRestrictivePracticeUse(
                  'rp-1',
                  captureAny(),
                ),
              ).captured.single
              as Map<String, dynamic>;
      expect(body['was_authorised'], false);
      expect(body['duration_minutes'], 15);
      expect(body['client_id'], 'c1');
      expect(body['circumstances'], 'Client at risk of harm');
    });

    test('unauthorised use prompts incident when user can manage incidents', () {
      final c = buildController();
      final unauthorised = RestrictivePracticeUseOut.fromJson(_useJson());
      final authorised = RestrictivePracticeUseOut.fromJson(
        _useJson(wasAuthorised: true),
      );
      expect(c.shouldPromptIncident(unauthorised), isTrue);
      expect(c.shouldPromptIncident(authorised), isFalse);
    });

    test('no incident prompt without quality.incidents.manage', () {
      session = buildSession(const ['quality.rp.read', 'quality.rp.manage']);
      final c = buildController();
      expect(
        c.shouldPromptIncident(RestrictivePracticeUseOut.fromJson(_useJson())),
        isFalse,
      );
    });

    test('openCreateIncident stores unauthorised_rp prefill deep link', () async {
      final c = buildController();
      await c.bootstrap();
      await c.openPractice('rp-1');
      final use = RestrictivePracticeUseOut.fromJson(_useJson());

      final prefill = c.openCreateIncident(use, navigate: false);

      expect(prefill, isNotNull);
      final pending = NdisIncidentsController.pendingCreateIncident;
      expect(pending, same(prefill));
      expect(pending!.category, 'unauthorised_rp');
      expect(pending.participantIds, ['c1']);
    });

    test('NdisIncidentsController consumes pending prefill once', () {
      NdisIncidentsController.pendingCreateIncident = NdisIncidentPrefill(
        category: 'unauthorised_rp',
        title: 'Unauthorised restrictive practice: Physical restraint',
        description: 'desc',
        participantIds: const ['c1'],
      );
      final incidentsRepo = _MockQualityRepository();
      when(
        () => incidentsRepo.listIncidents(
          status: any(named: 'status'),
          category: any(named: 'category'),
          isReportable: any(named: 'isReportable'),
          clientId: any(named: 'clientId'),
          contractorId: any(named: 'contractorId'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        ),
      ).thenAnswer((_) async => const []);
      when(
        () => incidentsRepo.getIncidentTrends(
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
        ),
      ).thenAnswer(
        (_) async => const NdisIncidentTrendsOut(
          byMonth: {},
          byCategory: {},
          bySeverity: {},
          bySite: {},
          total: 0,
        ),
      );
      when(() => incidentsRepo.getConfig()).thenAnswer((_) async => const {});

      final incidents = NdisIncidentsController(
        repository: incidentsRepo,
        session: session,
      );
      incidents.onInit();

      expect(incidents.pendingPrefill.value?.category, 'unauthorised_rp');
      expect(NdisIncidentsController.pendingCreateIncident, isNull);
      incidents.clearPendingPrefill();
      expect(incidents.pendingPrefill.value, isNull);
    });
  });

  group('monthly report', () {
    test('downloadMonthlyReport calls repository with month + csv', () async {
      final c = buildController();
      c.setReportMonth(DateTime(2026, 11, 20));
      expect(c.reportMonthParam, '2026-11');
      when(
        () => repository.downloadRestrictivePracticesMonthlyReport(
          month: any(named: 'month'),
          format: any(named: 'format'),
        ),
      ).thenAnswer((_) async => Uint8List.fromList([1, 2, 3]));

      await c.downloadMonthlyReport('csv');

      verify(
        () => repository.downloadRestrictivePracticesMonthlyReport(
          month: '2026-11',
          format: 'csv',
        ),
      ).called(1);
      expect(c.isDownloading.value, isFalse);
    });

    test('pdf format is forwarded; unknown formats fall back to csv', () async {
      final c = buildController();
      c.setReportMonth(DateTime(2026, 12, 1));
      when(
        () => repository.downloadRestrictivePracticesMonthlyReport(
          month: any(named: 'month'),
          format: any(named: 'format'),
        ),
      ).thenAnswer((_) async => Uint8List.fromList([1]));

      await c.downloadMonthlyReport('pdf');
      await c.downloadMonthlyReport('xlsx');

      verify(
        () => repository.downloadRestrictivePracticesMonthlyReport(
          month: '2026-12',
          format: 'pdf',
        ),
      ).called(1);
      verify(
        () => repository.downloadRestrictivePracticesMonthlyReport(
          month: '2026-12',
          format: 'csv',
        ),
      ).called(1);
    });

    test('failed download resets busy flag', () async {
      final c = buildController();
      when(
        () => repository.downloadRestrictivePracticesMonthlyReport(
          month: any(named: 'month'),
          format: any(named: 'format'),
        ),
      ).thenThrow(const AppFailure(
        code: 'module_2a_disabled',
        message: 'off',
        presentation: AppFailurePresentation.inline,
        statusCode: 403,
      ));
      final ok = await c.downloadMonthlyReport('csv');
      expect(ok, isFalse);
      expect(c.isDownloading.value, isFalse);
      expect(c.module2aEnabled.value, isFalse);
    });
  });
}
