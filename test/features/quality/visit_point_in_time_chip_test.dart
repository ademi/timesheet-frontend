import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rostiq/features/quality/data/models/eligibility_as_of_models.dart';
import 'package:rostiq/features/quality/widgets/visit_credential_validity_chip.dart';

void main() {
  testWidgets('shows valid chip when ok is true', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VisitCredentialValidityChip(
            validity: CredentialValidityOnDateOut(
              asOf: DateTime.parse('2026-10-22'),
              ok: true,
              requirementsChecked: 3,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('valid on shift date'), findsOneWidget);
    expect(find.textContaining('not valid'), findsNothing);
  });

  testWidgets('expands failing requirements when not ok', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VisitCredentialValidityChip(
            validity: CredentialValidityOnDateOut(
              asOf: DateTime.parse('2026-10-22'),
              ok: false,
              requirementsChecked: 2,
              failingRequirements: const [
                EligibilityRequirementAsOf(
                  category: 'police_check',
                  reason: 'expired',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('not valid on shift date'), findsOneWidget);
    await tester.tap(find.byType(ExpansionTile));
    await tester.pumpAndSettle();
    expect(find.textContaining('Police Check'), findsOneWidget);
    expect(find.textContaining('Expired'), findsOneWidget);
  });
}
