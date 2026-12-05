import 'package:flutter_test/flutter_test.dart';
import 'package:rostiq/features/quality/data/models/audit_countdown_models.dart';

void main() {
  group('AuditCountdownOut', () {
    test('shouldShowBanner when milestone within year', () {
      final out = AuditCountdownOut(
        asOf: DateTime(2026, 12, 5),
        milestones: [
          AuditCountdownMilestoneOut(
            key: 'midterm_90d',
            label: 'Mid-term (90 days)',
            dueDate: DateTime(2027, 3, 5),
            daysRemaining: 90,
            window: 'upcoming',
          ),
        ],
      );
      expect(out.shouldShowBanner, isTrue);
      expect(out.primaryMilestone?.key, 'midterm_90d');
      expect(out.urgencyDays, 90);
    });

    test('escalates overdue milestone as primary', () {
      final out = AuditCountdownOut(
        asOf: DateTime(2026, 12, 5),
        milestones: [
          AuditCountdownMilestoneOut(
            key: 'month_12_prep',
            label: 'Month-12 prep',
            dueDate: DateTime(2026, 6, 1),
            daysRemaining: -187,
            window: 'past',
          ),
          AuditCountdownMilestoneOut(
            key: 'midterm_overdue',
            label: 'Mid-term',
            dueDate: DateTime(2026, 11, 1),
            daysRemaining: -34,
            window: 'overdue',
          ),
        ],
      );
      expect(out.shouldShowBanner, isTrue);
      expect(out.primaryMilestone?.window, 'overdue');
    });

    test('parses API JSON shape', () {
      final out = AuditCountdownOut.fromJson({
        'as_of': '2026-12-05',
        'ndis_audit_type': 'certification',
        'days_to_midterm': 45,
        'days_to_recertification': 400,
        'disclaimer': 'Planning aid.',
        'milestones': [
          {
            'key': 'midterm_60d',
            'label': 'Mid-term (60 days)',
            'due_date': '2027-01-19',
            'days_remaining': 45,
            'window': 'upcoming',
          },
        ],
      });
      expect(out.ndisAuditType, 'certification');
      expect(out.daysToMidterm, 45);
      expect(out.milestones, hasLength(1));
      expect(out.disclaimer, 'Planning aid.');
    });
  });
}
