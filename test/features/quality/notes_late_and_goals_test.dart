import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rostiq/features/visits/data/models/visit_models.dart';
import 'package:rostiq/features/visits/widgets/linked_goals_picker.dart';
import 'package:rostiq/features/visits/widgets/visit_progress_note_card.dart';

VisitFormSubmissionOut _sub(Map<String, dynamic> extra) =>
    VisitFormSubmissionOut.fromJson({
      'id': 's1',
      'form_template_id': 'tpl-1',
      ...extra,
    });

Widget _host(Widget child) =>
    MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  group('VisitFormSubmissionOut JSON', () {
    test('parses linked_goal_ids', () {
      final s = _sub({
        'linked_goal_ids': ['g1', 'g2', ''],
        'author_name': 'Sam Worker',
        'author_role': 'support_worker',
        'is_late_entry': true,
        'late_entry_minutes': 45,
      });
      expect(s.linkedGoalIds, ['g1', 'g2']);
      expect(s.authorName, 'Sam Worker');
      expect(s.authorRole, 'support_worker');
      expect(s.isLateEntry, isTrue);
      expect(s.lateEntryMinutes, 45);
    });

    test('defaults linked goals to empty', () {
      expect(_sub({}).linkedGoalIds, isEmpty);
    });
  });

  group('VisitFormSubmitRequest', () {
    test('sends linked_goal_ids only when non-empty', () {
      const empty = VisitFormSubmitRequest(
        formTemplateId: 't',
        payloadJson: {'a': 1},
      );
      expect(empty.toJson().containsKey('linked_goal_ids'), isFalse);

      const withGoals = VisitFormSubmitRequest(
        formTemplateId: 't',
        payloadJson: {'a': 1},
        linkedGoalIds: ['g1'],
      );
      expect(withGoals.toJson()['linked_goal_ids'], ['g1']);
    });
  });

  group('VisitProgressNoteCard', () {
    testWidgets('shows Late entry pill, author name + role, linked goals',
        (tester) async {
      await tester.pumpWidget(
        _host(
          VisitProgressNoteCard(
            submission: _sub({
              'author_name': 'Sam Worker',
              'author_role': 'support_worker',
              'is_late_entry': true,
              'linked_goal_ids': ['g1', 'g2'],
            }),
            onHistory: () {},
          ),
        ),
      );

      expect(find.byKey(const Key('note-late-entry-pill')), findsOneWidget);
      expect(find.text('Late entry'), findsOneWidget);
      expect(find.text('Author: Sam Worker'), findsOneWidget);
      expect(find.byKey(const Key('note-author-role')), findsOneWidget);
      expect(find.text('Support Worker'), findsOneWidget);
      expect(find.textContaining('2 linked goals'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
    });

    testWidgets('hides Late entry pill when not late', (tester) async {
      await tester.pumpWidget(
        _host(
          VisitProgressNoteCard(
            submission: _sub({
              'author_name': 'Sam Worker',
              'author_role': 'admin',
            }),
            onHistory: () {},
          ),
        ),
      );
      expect(find.byKey(const Key('note-late-entry-pill')), findsNothing);
      expect(find.byKey(const Key('note-linked-goals')), findsNothing);
    });
  });

  group('LinkedGoalsPicker', () {
    testWidgets('renders nothing without options', (tester) async {
      await tester.pumpWidget(
        _host(
          LinkedGoalsPicker(
            options: const [],
            selectedIds: const [],
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.byKey(const Key('linked-goals-picker')), findsNothing);
    });

    testWidgets('multi-select toggles ids', (tester) async {
      var selected = <String>[];
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _host(
            LinkedGoalsPicker(
              options: const [
                LinkedGoalOption(id: 'g1', label: 'Cook meals'),
                LinkedGoalOption(id: 'g2', label: 'Use transport'),
              ],
              selectedIds: selected,
              onChanged: (ids) => setState(() => selected = ids),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('linked-goal-chip-g1')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('linked-goal-chip-g2')));
      await tester.pump();
      expect(selected, ['g1', 'g2']);

      await tester.tap(find.byKey(const Key('linked-goal-chip-g1')));
      await tester.pump();
      expect(selected, ['g2']);
    });

    test('goalOptionsFromMaps skips goals without ids', () {
      final opts = goalOptionsFromMaps([
        {'id': 'g1', 'ndis_goal': 'Cook'},
        {'ndis_goal': 'No id'},
      ]);
      expect(opts.map((o) => o.id), ['g1']);
    });
  });
}
