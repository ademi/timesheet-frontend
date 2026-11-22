import 'package:flutter_test/flutter_test.dart';
import 'package:rostiq/features/pricing/data/pricing_models.dart';

void main() {
  group('PricingSchema.stub', () {
    test('parses expected defaults', () {
      final schema = PricingSchema.stub;
      expect(schema.planId, 'rostiq_provider');
      expect(schema.currency, 'AUD');
      expect(schema.tax, 'ex_gst');
      expect(schema.gstRate, 0.1);
      expect(schema.trialDays, 30);
      expect(schema.rules.baseAud, 29);
      expect(schema.rules.includedWorkers, 5);
      expect(schema.rules.perHouseAud, 10);
      expect(schema.rules.workerBands, hasLength(2));
      expect(schema.rules.workerBands[0].from, 6);
      expect(schema.rules.workerBands[0].to, 50);
      expect(schema.rules.workerBands[0].perWorkerAud, 10);
      expect(schema.rules.workerBands[1].from, 51);
      expect(schema.rules.workerBands[1].to, isNull);
      expect(schema.rules.workerBands[1].perWorkerAud, 8);
      expect(schema.copy.planTitle, 'Provider');
      expect(schema.copy.billingRules, isNotEmpty);
      expect(schema.copy.notes, contains('30-day trial'));
    });

    test('estimate W=200 H=25 → 1929', () {
      expect(
        PricingSchema.stub.estimateMonthlyAud(workers: 200, houses: 25),
        1929,
      );
    });

    test('estimate base only when W≤5 and H=0', () {
      expect(
        PricingSchema.stub.estimateMonthlyAud(workers: 5, houses: 0),
        29,
      );
      expect(
        PricingSchema.stub.estimateMonthlyAud(workers: 0, houses: 0),
        29,
      );
    });

    test('estimate mid band W=10 H=2', () {
      // 29 + 10*5 + 10*2 = 99
      expect(
        PricingSchema.stub.estimateMonthlyAud(workers: 10, houses: 2),
        99,
      );
    });

    test('fromJson round-trip style payload', () {
      final schema = PricingSchema.fromJson({
        'plan_id': 'custom',
        'currency': 'AUD',
        'tax': 'ex_gst',
        'gst_rate': 0.1,
        'trial_days': 14,
        'rules': {
          'base_aud': 29,
          'included_workers': 5,
          'worker_bands': [
            {'from': 6, 'to': 50, 'per_worker_aud': 10},
            {'from': 51, 'to': null, 'per_worker_aud': 8},
          ],
          'per_house_aud': 10,
        },
        'copy': {
          'plan_title': 'Custom',
          'price_headline': 'From \$29',
          'billing_rules': ['rule a'],
          'volume_note': 'note',
          'notes': ['n1'],
        },
      });
      expect(schema.planId, 'custom');
      expect(schema.trialDays, 14);
      expect(schema.copy.planTitle, 'Custom');
      expect(schema.estimateMonthlyAud(workers: 200, houses: 25), 1929);
    });
  });
}
