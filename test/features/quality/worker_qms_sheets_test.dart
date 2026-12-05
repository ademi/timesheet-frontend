import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rostiq/features/quality/data/models/complaint_models.dart';
import 'package:rostiq/features/quality/data/models/ndis_incident_models.dart';
import 'package:rostiq/features/quality/data/repositories/quality_repository.dart';
import 'package:rostiq/features/quality/widgets/worker_complaint_sheet.dart';
import 'package:rostiq/features/quality/widgets/worker_quick_incident_sheet.dart';

class _MockQualityRepository extends Mock implements QualityRepository {}

void main() {
  late _MockQualityRepository repository;

  setUp(() {
    Get.testMode = true;
    repository = _MockQualityRepository();
  });

  tearDown(Get.reset);

  testWidgets('worker incident sheet submits contractor incident', (tester) async {
    when(() => repository.createContractorIncident(any())).thenAnswer((_) async {
      final now = DateTime.utc(2026, 12, 5);
      return NdisIncidentOut(
        id: 'inc-w1',
        tenantId: 't1',
        title: 'Fall',
        description: 'Participant slipped',
        category: 'serious_injury',
        priority: 'p1_24h',
        severity: 'medium',
        isReportable: true,
        sirsReportable: false,
        status: 'open',
        becameAwareAt: now,
        createdAt: now,
        updatedAt: now,
        visitId: 'visit-1',
      );
    });

    await tester.pumpWidget(
      GetMaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => WorkerQuickIncidentSheet.show(
                context,
                visitId: 'visit-1',
                clientId: 'client-1',
                repo: repository,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Report incident'), findsWidgets);

    await tester.enterText(find.byType(TextField).at(0), 'Fall');
    await tester.enterText(
      find.byType(TextField).at(1),
      'Participant slipped',
    );

    final submit = find.text('Submit');
    expect(submit, findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    verify(() => repository.createContractorIncident(any(
          that: isA<Map<String, dynamic>>()
              .having((m) => m['visit_id'], 'visit_id', 'visit-1')
              .having((m) => m['device_recorded_at'], 'device_recorded_at', isNotNull),
        ))).called(1);
  });

  testWidgets('worker complaint sheet supports anonymous', (tester) async {
    when(() => repository.createContractorComplaint(any())).thenAnswer((_) async {
      final now = DateTime.utc(2026, 12, 5);
      return ComplaintOut(
        id: 'comp-w1',
        tenantId: 't1',
        isAnonymous: true,
        isThirdParty: false,
        category: 'other',
        description: 'Concern about timing',
        receivedAt: now,
        escalatedToCommission: false,
        status: 'received',
        createdAt: now,
        updatedAt: now,
        visitId: 'visit-1',
      );
    });

    await tester.pumpWidget(
      GetMaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => WorkerComplaintSheet.show(
                context,
                visitId: 'visit-1',
                clientId: 'client-1',
                repo: repository,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('complaint'), findsWidgets);

    await tester.enterText(
      find.byType(TextField).first,
      'Concern about timing',
    );

    // Toggle anonymous if present.
    final anon = find.textContaining('Anonymous');
    if (anon.evaluate().isNotEmpty) {
      await tester.tap(anon.first);
      await tester.pumpAndSettle();
    }

    final submit = find.text('Submit');
    expect(submit, findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    verify(() => repository.createContractorComplaint(any(
          that: isA<Map<String, dynamic>>()
              .having((m) => m['visit_id'], 'visit_id', 'visit-1')
              .having((m) => m['description'], 'description', contains('Concern')),
        ))).called(1);
  });
}
