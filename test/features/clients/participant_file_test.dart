import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/core/constants/api_paths.dart';
import 'package:rostiq/core/services/session_service.dart';
import 'package:rostiq/features/clients/controllers/clients_controller.dart';
import 'package:rostiq/features/clients/controllers/participant_file_controller.dart';
import 'package:rostiq/features/clients/data/models/participant_file_models.dart';
import 'package:rostiq/features/clients/data/repositories/clients_repository.dart';
import 'package:rostiq/features/clients/widgets/client_detail_risk_assessments_section.dart';
import 'package:rostiq/features/clients/widgets/client_detail_service_agreements_section.dart';
import 'package:rostiq/features/clients/widgets/participant_file_widgets.dart';

class _MockClientsRepository extends Mock implements ClientsRepository {}

class _MockSessionService extends Mock implements SessionService {}

Map<String, dynamic> _saJson({
  String id = 'sa-1',
  int version = 1,
  String status = 'active',
  String? reviewDue,
  String? deliveredAt,
}) => {
  'id': id,
  'client_id': 'c1',
  'version_number': version,
  'status': status,
  'start_date': '2026-01-01',
  'end_date': '2026-12-31',
  'review_due_date': reviewDue,
  'signed_at': '2026-01-02T00:00:00Z',
  'signature_method': 'wet_ink',
  'signed_by_name': 'Pat Participant',
  'signed_by_relationship': 'self',
  'delivered_to_participant_at': deliveredAt,
  'delivery_method': deliveredAt == null ? null : 'email',
  'document_id': 'doc-1',
  'supersedes_agreement_id': null,
};

String _isoDay(int offsetDays) {
  final d = DateTime.now().add(Duration(days: offsetDays));
  return formatApiDate(d);
}

void main() {
  late _MockClientsRepository repo;
  late _MockSessionService session;

  setUpAll(() {
    registerFallbackValue(const ServiceAgreementCreateRequest());
    registerFallbackValue(const ServiceAgreementPatchRequest());
    registerFallbackValue(
      const RiskAssessmentCreateRequest(overallRiskLevel: 'low'),
    );
    registerFallbackValue(const RiskAssessmentPatchRequest());
  });

  setUp(() {
    Get.testMode = true;
    repo = _MockClientsRepository();
    session = _MockSessionService();
    when(() => session.hasPermission(any())).thenReturn(true);
  });

  tearDown(Get.reset);

  group('api paths', () {
    test('participant file endpoints', () {
      expect(
        ApiPaths.clientServiceAgreements('c1'),
        endsWith('/clients/c1/service-agreements'),
      );
      expect(
        ApiPaths.clientServiceAgreement('c1', 'x'),
        endsWith('/clients/c1/service-agreements/x'),
      );
      expect(
        ApiPaths.clientRiskAssessments('c1'),
        endsWith('/clients/c1/risk-assessments'),
      );
      expect(
        ApiPaths.clientRiskAssessment('c1', 'x'),
        endsWith('/clients/c1/risk-assessments/x'),
      );
      expect(
        ApiPaths.clientDocumentExpiryDigest,
        endsWith('/clients/document-expiry-digest'),
      );
    });
  });

  group('models', () {
    test('ServiceAgreementOut.fromJson', () {
      final sa = ServiceAgreementOut.fromJson(
        _saJson(version: 3, reviewDue: '2026-06-30', deliveredAt: '2026-01-05'),
      );
      expect(sa.versionNumber, 3);
      expect(sa.isActive, isTrue);
      expect(sa.startDate, DateTime(2026, 1, 1));
      expect(sa.signatureMethod, 'wet_ink');
      expect(sa.signedByName, 'Pat Participant');
      expect(sa.isSigned, isTrue);
      expect(sa.isDelivered, isTrue);
      expect(sa.deliveryMethod, 'email');
      expect(sa.documentId, 'doc-1');
      expect(sa.supersedesAgreementId, isNull);
    });

    test('ServiceAgreementCreateRequest.toJson sends activate + dates only',
        () {
      final json =
          ServiceAgreementCreateRequest(
            startDate: DateTime(2026, 2, 3),
            signedAt: DateTime(2026, 2, 4),
            signatureMethod: 'electronic',
            supersedesAgreementId: 'old',
            activate: true,
          ).toJson();
      expect(json['start_date'], '2026-02-03');
      expect(json['signed_at'], '2026-02-04');
      expect(json['signature_method'], 'electronic');
      expect(json['supersedes_agreement_id'], 'old');
      expect(json['activate'], isTrue);
      expect(json.containsKey('end_date'), isFalse);
    });

    test('RiskAssessmentOut parses list hazards', () {
      final r = RiskAssessmentOut.fromJson({
        'id': 'r1',
        'client_id': 'c1',
        'version': 2,
        'status': 'active',
        'overall_risk_level': 'high',
        'assessed_by': 'Nurse A',
        'assessed_at': '2026-03-01',
        'review_due_date': '2027-03-01',
        'hazard_items': [
          {'hazard': 'Falls', 'risk_level': 'high', 'controls': 'Grab rails'},
          'Wandering',
        ],
      });
      expect(r.version, 2);
      expect(r.overallRiskLevel, 'high');
      expect(r.hazardItems.length, 2);
      expect(r.hazardItems.first.hazard, 'Falls');
      expect(r.hazardItems.first.riskLevel, 'high');
      expect(r.hazardItems.first.controls, 'Grab rails');
      expect(r.hazardItems.last.hazard, 'Wandering');
    });

    test('RiskAssessmentOut parses map hazards and round-trips', () {
      final r = RiskAssessmentOut.fromJson({
        'id': 'r1',
        'client_id': 'c1',
        'version': 1,
        'status': 'draft',
        'overall_risk_level': 'low',
        'hazard_items': {
          'Manual handling': {'risk_level': 'medium', 'owner': 'OT'},
          'Pets': 'Dog in home',
        },
      });
      expect(r.hazardItems.length, 2);
      final mh = r.hazardItems.first;
      expect(mh.hazard, 'Manual handling');
      expect(mh.riskLevel, 'medium');
      expect(mh.extra['owner'], 'OT');
      expect(mh.toJson()['owner'], 'OT');
      expect(r.hazardItems.last.controls, 'Dog in home');
    });

    test('DocumentExpiryDigestItem.fromJson + envelope + summary', () {
      final items = parseDocumentExpiryDigest({
        'items': [
          {
            'kind': 'service_agreement_review',
            'client_id': 'c1',
            'client_name': 'Pat',
            'due_date': _isoDay(-4),
          },
          {
            'kind': 'legal_acceptance_expiry',
            'client_id': 'c2',
            'client_full_name': 'Sam',
            'expires_at': _isoDay(10),
            'days_remaining': 10,
            'label': 'Privacy consent',
          },
        ],
      });
      expect(items.length, 2);
      expect(items.first.isServiceAgreement, isTrue);
      expect(items.first.isOverdue, isTrue);
      expect(items.first.summary, contains('overdue by 4 days'));
      expect(items.last.isLegalExpiry, isTrue);
      expect(items.last.clientName, 'Sam');
      expect(items.last.summary, 'Privacy consent due in 10 days');
      expect(parseDocumentExpiryDigest([
        {'kind': 'risk_assessment_review', 'client_id': 'c3'},
      ]).single.isRiskAssessment, isTrue);
    });

    test('reviewDueState buckets', () {
      final now = DateTime(2026, 5, 10);
      expect(reviewDueState(null, now: now), ReviewDueState.none);
      expect(
        reviewDueState(DateTime(2026, 5, 9), now: now),
        ReviewDueState.overdue,
      );
      expect(
        reviewDueState(DateTime(2026, 5, 25), now: now),
        ReviewDueState.dueSoon,
      );
      expect(
        reviewDueState(DateTime(2026, 9, 1), now: now),
        ReviewDueState.ok,
      );
    });
  });

  group('ParticipantFileController', () {
    ParticipantFileController build({VoidCallback? onChanged}) =>
        ParticipantFileController(
          repository: repo,
          session: session,
          clientId: 'c1',
          onChanged: onChanged,
        );

    test('loadAll fetches agreements and risks', () async {
      final sa = ServiceAgreementOut.fromJson(_saJson());
      final risk = RiskAssessmentOut.fromJson({
        'id': 'r1',
        'client_id': 'c1',
        'version': 1,
        'status': 'active',
        'overall_risk_level': 'low',
      });
      when(() => repo.listServiceAgreements('c1'))
          .thenAnswer((_) async => [sa]);
      when(() => repo.listRiskAssessments('c1'))
          .thenAnswer((_) async => [risk]);
      final c = build();

      await c.loadAll();

      expect(c.agreements.single.id, 'sa-1');
      expect(c.activeAgreement?.id, 'sa-1');
      expect(c.riskAssessments.single.id, 'r1');
      expect(c.activeRisk?.id, 'r1');
    });

    test('createAgreement with activate posts then reloads', () async {
      var changed = 0;
      final created = ServiceAgreementOut.fromJson(_saJson(id: 'sa-2', version: 2));
      when(() => repo.createServiceAgreement('c1', any()))
          .thenAnswer((_) async => created);
      when(() => repo.listServiceAgreements('c1')).thenAnswer(
        (_) async => [
          created,
          ServiceAgreementOut.fromJson(
            _saJson(status: 'superseded'),
          ),
        ],
      );
      final c = build(onChanged: () => changed++);

      final out = await c.createAgreement(
        const ServiceAgreementCreateRequest(
          supersedesAgreementId: 'sa-1',
          activate: true,
        ),
      );

      expect(out?.id, 'sa-2');
      final sent =
          verify(() => repo.createServiceAgreement('c1', captureAny()))
                  .captured
                  .single
              as ServiceAgreementCreateRequest;
      expect(sent.activate, isTrue);
      expect(sent.supersedesAgreementId, 'sa-1');
      expect(c.agreements.length, 2);
      expect(c.agreements.where((a) => a.isSuperseded).length, 1);
      expect(changed, 1);
      expect(c.isSaving.value, isFalse);
    });

    test('createRisk requires a valid overall rating', () async {
      final c = build();
      final out = await c.createRisk(
        const RiskAssessmentCreateRequest(overallRiskLevel: 'nope'),
      );
      expect(out, isNull);
      expect(c.errorMessage.value, isNotNull);
      verifyNever(() => repo.createRiskAssessment(any(), any()));
    });

    test('createRisk activate posts then reloads', () async {
      final created = RiskAssessmentOut.fromJson({
        'id': 'r2',
        'client_id': 'c1',
        'version': 2,
        'status': 'active',
        'overall_risk_level': 'high',
      });
      when(() => repo.createRiskAssessment('c1', any()))
          .thenAnswer((_) async => created);
      when(() => repo.listRiskAssessments('c1'))
          .thenAnswer((_) async => [created]);
      final c = build();

      final out = await c.createRisk(
        const RiskAssessmentCreateRequest(
          overallRiskLevel: 'high',
          hazardItems: [HazardItem(hazard: 'Falls', riskLevel: 'high')],
          activate: true,
        ),
      );

      expect(out?.id, 'r2');
      expect(c.activeRisk?.overallRiskLevel, 'high');
    });

    test('read-only users cannot create or activate', () async {
      when(() => session.hasPermission(any())).thenReturn(false);
      when(() => session.hasPermission('clients.read')).thenReturn(true);
      final c = build();
      expect(c.canRead, isTrue);
      expect(c.canManage, isFalse);

      final out = await c.createAgreement(const ServiceAgreementCreateRequest());
      expect(out, isNull);
      expect(await c.activateRisk(
        RiskAssessmentOut.fromJson({
          'id': 'r1',
          'client_id': 'c1',
          'status': 'draft',
          'overall_risk_level': 'low',
        }),
      ), isFalse);
      verifyNever(() => repo.createServiceAgreement(any(), any()));
      verifyNever(() => repo.patchRiskAssessment(any(), any(), any()));
    });

    test('activateAgreement sends status active', () async {
      final draft = ServiceAgreementOut.fromJson(_saJson(status: 'draft'));
      when(() => repo.patchServiceAgreement('c1', 'sa-1', any()))
          .thenAnswer((_) async => draft);
      when(() => repo.listServiceAgreements('c1'))
          .thenAnswer((_) async => [draft]);
      final c = build();

      expect(await c.activateAgreement(draft), isTrue);
      final sent =
          verify(() => repo.patchServiceAgreement('c1', 'sa-1', captureAny()))
                  .captured
                  .single
              as ServiceAgreementPatchRequest;
      expect(sent.toJson(), {'status': 'active'});
    });
  });

  group('ClientsController digest', () {
    test('tab constants append at the end', () {
      expect(ClientsController.tabAgreements, 6);
      expect(ClientsController.tabRiskAssessments, 7);
    });
  });

  group('widgets', () {
    Widget host(Widget child) => GetMaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

    testWidgets('agreements list shows version, review chip, delivery proof', (
      tester,
    ) async {
      when(() => repo.listServiceAgreements('c1')).thenAnswer(
        (_) async => [
          ServiceAgreementOut.fromJson(
            _saJson(
              id: 'sa-2',
              version: 2,
              status: 'active',
              reviewDue: _isoDay(-3),
            ),
          ),
          ServiceAgreementOut.fromJson(
            _saJson(
              id: 'sa-1',
              version: 1,
              status: 'superseded',
              reviewDue: _isoDay(-300),
              deliveredAt: '2026-01-05',
            ),
          ),
        ],
      );
      when(() => repo.listRiskAssessments('c1')).thenAnswer((_) async => []);
      final c = Get.put(
        ParticipantFileController(
          repository: repo,
          session: session,
          clientId: 'c1',
        ),
      );
      await c.loadAll();

      await tester.pumpWidget(
        host(ClientDetailServiceAgreementsSection(controller: c)),
      );

      expect(find.text('Version 2'), findsOneWidget);
      expect(find.text('Version 1'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Superseded'), findsOneWidget);
      // Only the active row gets a (overdue) review chip.
      expect(find.byKey(const ValueKey('review-due-chip')), findsOneWidget);
      expect(find.textContaining('Review overdue'), findsOneWidget);
      expect(
        find.text('No proof the participant received a copy.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('agreement-new')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('agreement-supersede-sa-2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('agreement-supersede-sa-1')),
        findsNothing,
      );
    });

    testWidgets('read-only auditor sees no write actions', (tester) async {
      when(() => session.hasPermission(any())).thenReturn(false);
      when(() => session.hasPermission('clients.read')).thenReturn(true);
      when(() => repo.listServiceAgreements('c1')).thenAnswer(
        (_) async => [ServiceAgreementOut.fromJson(_saJson())],
      );
      when(() => repo.listRiskAssessments('c1')).thenAnswer((_) async => []);
      final c = Get.put(
        ParticipantFileController(
          repository: repo,
          session: session,
          clientId: 'c1',
        ),
      );
      await c.loadAll();

      await tester.pumpWidget(
        host(ClientDetailServiceAgreementsSection(controller: c)),
      );
      expect(find.text('Version 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('agreement-new')), findsNothing);

      await tester.pumpWidget(
        host(ClientDetailRiskAssessmentsSection(controller: c)),
      );
      expect(find.byKey(const ValueKey('risk-new')), findsNothing);
    });

    testWidgets('risk section alerts on overdue review and lists hazards', (
      tester,
    ) async {
      when(() => repo.listServiceAgreements('c1')).thenAnswer((_) async => []);
      when(() => repo.listRiskAssessments('c1')).thenAnswer(
        (_) async => [
          RiskAssessmentOut.fromJson({
            'id': 'r1',
            'client_id': 'c1',
            'version': 1,
            'status': 'active',
            'overall_risk_level': 'critical',
            'review_due_date': _isoDay(-10),
            'hazard_items': [
              {'hazard': 'Falls', 'risk_level': 'high', 'controls': 'Rails'},
            ],
          }),
        ],
      );
      final c = Get.put(
        ParticipantFileController(
          repository: repo,
          session: session,
          clientId: 'c1',
        ),
      );
      await c.loadAll();

      await tester.pumpWidget(
        host(ClientDetailRiskAssessmentsSection(controller: c)),
      );

      expect(find.byKey(const ValueKey('risk-alert-overdue')), findsOneWidget);
      expect(find.text('Overall: Critical'), findsOneWidget);
      expect(find.text('Falls'), findsOneWidget);
      expect(find.text('Controls: Rails'), findsOneWidget);
    });

    testWidgets('DocumentExpiryBanner lists items and reports taps', (
      tester,
    ) async {
      final items = [
        DocumentExpiryDigestItem.fromJson({
          'kind': 'service_agreement_review',
          'client_id': 'c1',
          'due_date': _isoDay(-2),
        }),
        DocumentExpiryDigestItem.fromJson({
          'kind': 'legal_acceptance_expiry',
          'client_id': 'c1',
          'due_date': _isoDay(20),
          'label': 'Privacy consent',
        }),
      ];
      DocumentExpiryDigestItem? tapped;
      await tester.pumpWidget(
        host(DocumentExpiryBanner(items: items, onTapItem: (i) => tapped = i)),
      );

      expect(find.text('File documents need attention'), findsOneWidget);
      expect(
        find.text('Service agreement review overdue by 2 days'),
        findsOneWidget,
      );
      await tester.tap(find.text('Privacy consent due in 20 days'));
      expect(tapped?.isLegalExpiry, isTrue);
    });
  });
}
