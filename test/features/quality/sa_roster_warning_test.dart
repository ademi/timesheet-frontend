import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rostiq/core/errors/app_failure.dart';
import 'package:rostiq/features/quality/utils/sa_roster_warning.dart';
import 'package:rostiq/features/shifts/data/models/shift_models.dart';

DioException _dio409(Map<String, dynamic> data) {
  final req = RequestOptions(path: '/shifts/1/publish');
  return DioException(
    requestOptions: req,
    response: Response(requestOptions: req, statusCode: 409, data: data),
    type: DioExceptionType.badResponse,
  );
}

ShiftOut _shift({List<String> warnings = const []}) {
  final now = DateTime.utc(2026, 8, 14, 9);
  return ShiftOut(
    id: 'shift-1',
    tenantId: 'tenant-1',
    jobId: 'job-1',
    jobTitle: 'Morning support',
    scheduledStart: now,
    scheduledEnd: now.add(const Duration(hours: 3)),
    requiredSlots: 1,
    openSlots: 1,
    status: 'published',
    assignments: const [],
    warnings: warnings,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('AppFailure service_agreement_missing', () {
    test('recognizes nested detail.code', () {
      final f = AppFailure.fromDio(
        _dio409({
          'detail': {
            'code': 'service_agreement_missing',
            'message': 'No active signed Service Agreement',
          },
        }),
      );
      expect(f.code, 'service_agreement_missing');
      expect(f.isServiceAgreementMissing, isTrue);
      expect(f.presentation, AppFailurePresentation.inline);
      expect(f.message, contains('Service Agreement'));
      expect(f.message.toLowerCase(), isNot(contains('audit-proof')));
      expect(f.message.toLowerCase(), isNot(contains('ndis compliant')));
    });

    test('parses client ids from detail into eligibilityReasons', () {
      final f = AppFailure.fromDio(
        _dio409({
          'detail': {
            'code': 'service_agreement_missing',
            'client_ids': ['c-1', 'c-2'],
          },
        }),
      );
      expect(f.eligibilityReasons, ['sa_missing:c-1', 'sa_missing:c-2']);
    });

    test('other codes are not service_agreement_missing', () {
      final f = AppFailure.fromDio(
        _dio409({
          'detail': {'code': 'credential_gate_blocked'},
        }),
      );
      expect(f.isServiceAgreementMissing, isFalse);
    });
  });

  group('sa_missing warnings', () {
    test('filters sa_missing from ShiftOut.warnings', () {
      final shift = _shift(
        warnings: const [
          'worker_count_slots_mismatch',
          'sa_missing:client-1',
          'sa_missing:client-2',
          'sa_missing:client-1',
        ],
      );
      expect(filterSaMissingWarnings(shift.warnings), [
        'sa_missing:client-1',
        'sa_missing:client-2',
      ]);
      expect(saMissingClientIds(shift.warnings), ['client-1', 'client-2']);
    });

    test('empty when no sa_missing codes (mode off / no warnings)', () {
      expect(filterSaMissingWarnings(_shift().warnings), isEmpty);
      expect(filterSaMissingWarnings(const ['other']), isEmpty);
    });

    test('banner copy avoids certifying language', () {
      final text = '$saMissingBannerTitle $saMissingBannerBody'.toLowerCase();
      expect(text, contains('audits'));
      expect(text, isNot(contains('audit-proof')));
      expect(text, isNot(contains('ndis compliant')));
    });
  });
}
