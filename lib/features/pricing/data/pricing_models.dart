/// Public SaaS pricing schema (`GET /v1/public/pricing`).
class PricingSchema {
  const PricingSchema({
    required this.planId,
    required this.currency,
    required this.tax,
    required this.gstRate,
    required this.trialDays,
    required this.rules,
    required this.copy,
  });

  final String planId;
  final String currency; // AUD
  final String tax; // ex_gst
  final double gstRate;
  final int trialDays;
  final PricingRules rules;
  final PricingCopy copy;

  factory PricingSchema.fromJson(Map<String, dynamic> json) {
    return PricingSchema(
      planId: json['plan_id'] as String? ?? 'rostiq_provider',
      currency: json['currency'] as String? ?? 'AUD',
      tax: json['tax'] as String? ?? 'ex_gst',
      gstRate: (json['gst_rate'] as num?)?.toDouble() ?? 0.1,
      trialDays: json['trial_days'] as int? ?? 30,
      rules: PricingRules.fromJson(_asStringKeyedMap(json['rules'])),
      copy: PricingCopy.fromJson(_asStringKeyedMap(json['copy'])),
    );
  }

  static Map<String, dynamic> _asStringKeyedMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const {};
  }

  /// Local stub until BE ships `GET /v1/public/pricing`.
  static final stub = PricingSchema.fromJson(
    Map<String, dynamic>.from(const {
      'plan_id': 'rostiq_provider',
      'currency': 'AUD',
      'tax': 'ex_gst',
      'gst_rate': 0.1,
      'trial_days': 30,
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
        'plan_title': 'Provider',
        'price_headline': 'From \$29 / month ex GST',
        'billing_rules': [
          'First 5 active support workers → \$29 flat',
          'Workers 6–50 → \$10 each',
          'Workers 51+ → \$8 each',
          'Each SIL/SDA house → \$10',
        ],
        'volume_note':
            'Larger teams pay less per worker: \$10 for workers 6–50, then '
            '\$8 from 51 onward. House fees stay at \$10.',
        'notes': [
          'Office logins free',
          'AUD ex GST',
          'No setup, lock-in, or exit fees',
          '30-day trial',
        ],
      },
    }),
  );

  /// Estimate monthly AUD ex GST from [rules] (local preview only).
  int estimateMonthlyAud({required int workers, required int houses}) {
    return rules.estimateMonthlyAud(workers: workers, houses: houses);
  }
}

class PricingRules {
  const PricingRules({
    required this.baseAud,
    required this.includedWorkers,
    required this.workerBands,
    required this.perHouseAud,
  });

  final int baseAud;
  final int includedWorkers;
  final List<WorkerBand> workerBands;
  final int perHouseAud;

  factory PricingRules.fromJson(Map<String, dynamic> json) {
    final rawBands = json['worker_bands'];
    final bands = <WorkerBand>[];
    if (rawBands is List) {
      for (final item in rawBands) {
        if (item is Map<String, dynamic>) {
          bands.add(WorkerBand.fromJson(item));
        } else if (item is Map) {
          bands.add(
            WorkerBand.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return PricingRules(
      baseAud: json['base_aud'] as int? ?? 29,
      includedWorkers: json['included_workers'] as int? ?? 5,
      workerBands: bands,
      perHouseAud: json['per_house_aud'] as int? ?? 10,
    );
  }

  /// Equivalent to
  /// `base + 10 * min(45, max(0, W - 5)) + 8 * max(0, W - 50) + 10 * H`
  /// for the default bands (sanity: W=200, H=25 → 1929).
  int estimateMonthlyAud({required int workers, required int houses}) {
    final w = workers < 0 ? 0 : workers;
    final h = houses < 0 ? 0 : houses;
    var total = baseAud + perHouseAud * h;
    for (final band in workerBands) {
      total += band.chargeableWorkers(w) * band.perWorkerAud;
    }
    return total;
  }
}

class WorkerBand {
  const WorkerBand({
    required this.from,
    required this.to,
    required this.perWorkerAud,
  });

  final int from;
  final int? to;
  final int perWorkerAud;

  factory WorkerBand.fromJson(Map<String, dynamic> json) {
    return WorkerBand(
      from: json['from'] as int? ?? 1,
      to: json['to'] as int?,
      perWorkerAud: json['per_worker_aud'] as int? ?? 0,
    );
  }

  /// How many of [workers] fall in this inclusive band.
  int chargeableWorkers(int workers) {
    if (workers < from) return 0;
    final upper = to == null ? workers : (workers < to! ? workers : to!);
    final count = upper - from + 1;
    return count < 0 ? 0 : count;
  }
}

class PricingCopy {
  const PricingCopy({
    required this.planTitle,
    required this.priceHeadline,
    required this.billingRules,
    required this.volumeNote,
    required this.notes,
  });

  final String planTitle;
  final String priceHeadline;
  final List<String> billingRules;
  final String volumeNote;
  final List<String> notes;

  factory PricingCopy.fromJson(Map<String, dynamic> json) {
    return PricingCopy(
      planTitle: json['plan_title'] as String? ?? 'Provider',
      priceHeadline:
          json['price_headline'] as String? ?? 'From \$29 / month ex GST',
      billingRules: _stringList(json['billing_rules']),
      volumeNote: json['volume_note'] as String? ?? '',
      notes: _stringList(json['notes']),
    );
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item != null) item.toString(),
    ];
  }
}
