import 'package:flutter_test/flutter_test.dart';
import 'package:rostiq/features/billing/data/models/claims_integrity_models.dart';

void main() {
  group('ClaimsIntegrityReportOut', () {
    test('parses summary flags and traces', () {
      final report = ClaimsIntegrityReportOut.fromJson({
        'as_of': '2026-12-05',
        'date_from': '2026-01-01',
        'date_to': '2026-03-31',
        'unclaimed_after_days': 7,
        'quantity_tolerance_hours': 0.05,
        'summary': {
          'exported_without_delivery': 1,
          'unclaimed_completed_visit': 2,
          'quantity_mismatch': 0,
          'traces': 1,
        },
        'flags': [
          {
            'code': 'unclaimed_completed_visit',
            'severity': 'medium',
            'visit_id': 'v1',
            'message': 'Completed visit has no claim export.',
          },
          {
            'code': 'exported_without_delivery',
            'severity': 'high',
            'visit_id': 'v2',
            'export_id': 'e1',
            'line_id': 'l1',
            'support_item_number': '01_011_0107_1_1',
            'message': 'Exported claim line missing delivery.',
          },
        ],
        'traces': [
          {
            'visit_id': 'v1',
            'shift_id': 's1',
            'client_id': 'c1',
            'contractor_id': 'w1',
            'time_entry': {
              'clock_in_at': '2026-01-10T10:00:00Z',
              'clock_out_at': '2026-01-10T12:00:00Z',
            },
            'invoice_lines': [],
          },
        ],
        'disclaimer':
            'Integrity flags highlight records commonly sampled during NDIS audits.',
      });

      expect(report.flagCount, 2);
      expect(report.summaryCount('unclaimed_completed_visit'), 2);
      expect(report.summaryCount('exported_without_delivery'), 1);
      expect(report.flags.first.code, 'unclaimed_completed_visit');
      expect(report.traces.first.shiftId, 's1');
      expect(report.disclaimer, contains('commonly sampled'));
    });
  });
}
