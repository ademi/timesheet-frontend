import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/core/constants/api_paths.dart';
import 'package:rostiq/features/clients/data/repositories/clients_repository.dart';
import 'package:rostiq/features/quality/data/models/audit_pack_models.dart';
import 'package:rostiq/features/sil/controllers/sil_houses_controller.dart';
import 'package:rostiq/features/sil/data/models/sil_models.dart';
import 'package:rostiq/features/sil/data/models/sil_module_5a_models.dart';
import 'package:rostiq/features/sil/data/repositories/sil_repository.dart';
import 'package:rostiq/features/sil/views/sil_module_5a_tab.dart';

class MockSilRepository extends Mock implements SilRepository {}

class MockClientsRepository extends Mock implements ClientsRepository {}

SilHouseDocumentOut _doc(String id, String category, {String? title}) =>
    SilHouseDocumentOut.fromJson({
      'id': id,
      'house_id': 'h1',
      'category': category,
      'title': title ?? category,
    });

void main() {
  group('ApiPaths', () {
    test('module 5A paths', () {
      expect(
        ApiPaths.silHouseModule5aDocuments('h1'),
        '/v1/sil/houses/h1/module-5a/documents',
      );
      expect(
        ApiPaths.silHouseModule5aDocument('h1', 'd1'),
        '/v1/sil/houses/h1/module-5a/documents/d1',
      );
      expect(
        ApiPaths.silHouseModule5aDecisions('h1'),
        '/v1/sil/houses/h1/module-5a/decisions',
      );
      expect(
        ApiPaths.silHouseModule5aEvidence('h1'),
        '/v1/sil/houses/h1/module-5a-evidence',
      );
    });
  });

  group('category separation', () {
    test('tenancy and SDA are housing; service is its own group', () {
      expect(SilDocCategory.tenancyAgreement.group, SilDocGroup.housingTenancy);
      expect(SilDocCategory.sdaAgreement.group, SilDocGroup.housingTenancy);
      expect(SilDocCategory.serviceAgreement.group, SilDocGroup.serviceSupport);
      expect(SilDocCategory.serviceAgreement.isTenancyOrSda, isFalse);
      expect(SilDocCategory.tenancyAgreement.isService, isFalse);
      for (final c in [
        SilDocCategory.safetyPlan,
        SilDocCategory.fireDrillLog,
        SilDocCategory.governanceMinutes,
        SilDocCategory.other,
      ]) {
        expect(c.group, SilDocGroup.safetyGovernance);
      }
    });

    test('api values round-trip all 7 categories', () {
      expect(SilDocCategory.values.map((c) => c.apiValue), [
        'tenancy_agreement',
        'sda_agreement',
        'service_agreement',
        'safety_plan',
        'fire_drill_log',
        'governance_minutes',
        'other',
      ]);
      for (final c in SilDocCategory.values) {
        expect(SilDocCategory.tryParse(c.apiValue), c);
      }
      expect(SilDocCategory.tryParse('bogus'), isNull);
      expect(SilDocCategory.parseOrOther('bogus'), SilDocCategory.other);
    });

    test('groupSilHouseDocuments never mixes tenancy with service', () {
      final groups = groupSilHouseDocuments([
        _doc('1', 'tenancy_agreement'),
        _doc('2', 'service_agreement'),
        _doc('3', 'sda_agreement'),
        _doc('4', 'safety_plan'),
        _doc('5', 'fire_drill_log'),
        _doc('6', 'weird_unknown'),
      ]);
      expect(groups.housingTenancy.map((d) => d.id), ['1', '3']);
      expect(groups.serviceSupport.map((d) => d.id), ['2']);
      expect(groups.safetyGovernance.map((d) => d.id), ['4', '5', '6']);
      expect(groups.total, 6);
      expect(groups.hasCrossGroupOverlap, isFalse);
    });

    test('picker order is housing → service → safety/governance', () {
      final order = silDocCategoriesForPicker();
      expect(order.first, SilDocCategory.tenancyAgreement);
      expect(order[2], SilDocCategory.serviceAgreement);
      expect(order.length, SilDocCategory.values.length);
    });
  });

  group('models', () {
    test('document json + request body', () {
      final d = SilHouseDocumentOut.fromJson({
        'id': 'd1',
        'house_id': 'h1',
        'category': 'service_agreement',
        'document_id': 'doc-9',
        'filename': 'sa.pdf',
      });
      expect(d.title, 'sa.pdf');
      expect(d.hasFile, isTrue);
      expect(d.category, SilDocCategory.serviceAgreement);

      final body =
          const SilHouseDocumentCreateRequest(
            category: SilDocCategory.tenancyAgreement,
            title: 'Lease',
            documentId: 'doc-1',
            notes: ' n ',
          ).toJson();
      expect(body, {
        'category': 'tenancy_agreement',
        'title': 'Lease',
        'document_id': 'doc-1',
        'notes': 'n',
      });
    });

    test('decision record json + request body', () {
      final r = SilDecisionRecordOut.fromJson({
        'id': 'r1',
        'house_id': 'h1',
        'client_id': 'c1',
        'decision_topic': 'Housemates',
        'participant_choice': 'Wants a quiet room',
        'supporters_involved': ['Mum', 'Advocate'],
        'recorded_at': '2026-12-01T00:00:00Z',
      });
      expect(r.supportersInvolved, 'Mum, Advocate');
      expect(r.recordedAt, isNotNull);

      final body =
          const SilDecisionRecordCreateRequest(
            clientId: 'c1',
            decisionTopic: 'Topic',
            participantChoice: 'Choice',
            supportersInvolved: 'Sister',
          ).toJson();
      expect(body, {
        'client_id': 'c1',
        'decision_topic': 'Topic',
        'participant_choice': 'Choice',
        'supporters_involved': 'Sister',
      });
    });
  });

  group('readiness parsing', () {
    test('checks list with overall ready', () {
      final e = SilModule5aEvidenceOut.fromJson({
        'house_id': 'h1',
        'ready': false,
        'checks': [
          {'code': 'tenancy_service_separation', 'passed': true},
          {'code': 'safety_plan', 'passed': false, 'detail': 'Missing'},
          {'code': 'members', 'ok': true},
          {'code': 'decision_records', 'status': 'pass'},
        ],
      });
      expect(e.ready, isFalse);
      expect(e.checks.length, 4);
      expect(e.failedChecks.map((c) => c.code), ['safety_plan']);
      expect(e.failedChecks.single.detail, 'Missing');
      expect(e.tenancyServiceSeparationCheck?.passed, isTrue);
      expect(
        e.checks.first.label,
        'Tenancy and service agreements kept separate',
      );
      expect(e.checks.last.passed, isTrue);
    });

    test('checks as map; ready derived when absent', () {
      final e = SilModule5aEvidenceOut.fromJson({
        'house_id': 'h1',
        'checks': {
          'tenancy_service_separation': true,
          'safety_plan': true,
          'members': {'ok': true},
          'decision_records': true,
        },
      });
      expect(e.checks.length, 4);
      expect(e.ready, isTrue);

      final notReady = SilModule5aEvidenceOut.fromJson({
        'checks': {'safety_plan': false},
      });
      expect(notReady.ready, isFalse);
    });

    test('empty / missing checks is not ready', () {
      final e = SilModule5aEvidenceOut.fromJson({'house_id': 'h1'});
      expect(e.ready, isFalse);
      expect(e.checks, isEmpty);
    });

    test('unknown codes are humanised', () {
      expect(silModule5aCheckLabel('fire_drill_logged'), 'Fire drill logged');
    });
  });

  group('SilModule5aTab', () {
    late MockSilRepository sil;
    late MockClientsRepository clients;

    setUp(() {
      Get.testMode = true;
      Get.reset();
      sil = MockSilRepository();
      clients = MockClientsRepository();
      when(() => clients.listClients()).thenAnswer((_) async => []);
    });

    tearDown(Get.reset);

    const house = SilHouseOut(id: 'h1', tenantId: 't1', name: 'Rose House');
    const bundle = SilHouseBundleOut(
      house: house,
      members: [
        SilHouseMemberOut(
          id: 'm1',
          houseId: 'h1',
          clientId: 'c1',
          clientName: 'Alex',
          occupancyStatus: 'present',
        ),
      ],
      rocBlocks: [],
      presentOccupancy: 1,
    );

    Future<SilHouseDetailController> pumpTab(WidgetTester tester) async {
      when(() => sil.getHouse('h1')).thenAnswer((_) async => bundle);
      when(() => sil.getOverlay('h1')).thenThrow(Exception('none'));
      when(() => sil.listCompatRules('h1')).thenAnswer((_) async => []);
      when(() => sil.listModule5aDocuments('h1')).thenAnswer(
        (_) async => [
          _doc('1', 'tenancy_agreement', title: 'Lease 2026'),
          _doc('2', 'service_agreement', title: 'Service agmt'),
          _doc('3', 'safety_plan', title: 'Fire safety plan'),
        ],
      );
      when(() => sil.listModule5aDecisions('h1')).thenAnswer(
        (_) async => [
          SilDecisionRecordOut.fromJson({
            'id': 'r1',
            'house_id': 'h1',
            'client_id': 'c1',
            'decision_topic': 'Choice of housemate',
            'participant_choice': 'Prefers quiet',
          }),
        ],
      );
      when(() => sil.getModule5aEvidence('h1')).thenAnswer(
        (_) async => SilModule5aEvidenceOut.fromJson({
          'house_id': 'h1',
          'ready': false,
          'checks': [
            {'code': 'tenancy_service_separation', 'passed': true},
            {'code': 'safety_plan', 'passed': false},
          ],
        }),
      );
      final controller = SilHouseDetailController(
        sil,
        houseId: 'h1',
        clientsRepository: clients,
      );
      Get.put<SilHouseDetailController>(controller);
      await controller.refresh();
      await controller.loadModule5a();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SilModule5aTab(controller: controller)),
        ),
      );
      await tester.pump();
      return controller;
    }

    testWidgets('renders groups, readiness chips and decision log', (
      tester,
    ) async {
      final controller = await pumpTab(tester);

      expect(
        find.byKey(const Key('sil_5a_group_housingTenancy')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('sil_5a_group_serviceSupport')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('sil_5a_group_safetyGovernance')),
        findsOneWidget,
      );

      // Tenancy lives only in the housing block, service only in service.
      expect(
        find.descendant(
          of: find.byKey(const Key('sil_5a_group_housingTenancy')),
          matching: find.text('Lease 2026'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('sil_5a_group_serviceSupport')),
          matching: find.text('Service agmt'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('sil_5a_group_housingTenancy')),
          matching: find.text('Service agmt'),
        ),
        findsNothing,
      );

      expect(find.text('Module 5A evidence not ready'), findsOneWidget);
      expect(
        find.byKey(const Key('sil_5a_check_tenancy_service_separation')),
        findsOneWidget,
      );
      expect(find.text('Choice of housemate'), findsOneWidget);
      expect(
        controller.decisionResidentName(controller.module5aDecisions[0]),
        'Alex',
      );
      expect(find.text('Export House Evidence Pack'), findsOneWidget);
    });

    test('export preselects sil_house scope for evidence packs', () async {
      when(() => sil.getHouse('h1')).thenAnswer((_) async => bundle);
      when(() => sil.getOverlay('h1')).thenThrow(Exception('none'));
      when(() => sil.listCompatRules('h1')).thenAnswer((_) async => []);
      final controller = SilHouseDetailController(
        sil,
        houseId: 'h1',
        clientsRepository: clients,
      );
      await controller.refresh();
      final pre = controller.evidencePackPreselect();
      expect(pre.scopeType, AuditPackScopeType.silHouse);
      expect(pre.scopeType.apiValue, 'sil_house');
      expect(pre.scopeId, 'h1');
      expect(pre.label, 'Rose House');
    });
  });
}
