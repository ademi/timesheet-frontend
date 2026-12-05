// Claims integrity report (`GET /v1/billing/claims-integrity`).

class ClaimsIntegrityFlagOut {
  const ClaimsIntegrityFlagOut({
    required this.code,
    required this.severity,
    required this.message,
    this.visitId,
    this.exportId,
    this.lineId,
    this.supportItemNumber,
    this.extra = const {},
  });

  final String code;
  final String severity;
  final String message;
  final String? visitId;
  final String? exportId;
  final String? lineId;
  final String? supportItemNumber;
  final Map<String, dynamic> extra;

  factory ClaimsIntegrityFlagOut.fromJson(Map<String, dynamic> json) {
    return ClaimsIntegrityFlagOut(
      code: json['code']?.toString() ?? '',
      severity: json['severity']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      visitId: json['visit_id']?.toString(),
      exportId: json['export_id']?.toString(),
      lineId: json['line_id']?.toString(),
      supportItemNumber: json['support_item_number']?.toString(),
      extra: Map<String, dynamic>.from(json),
    );
  }
}

class ClaimsIntegrityTraceOut {
  const ClaimsIntegrityTraceOut({
    required this.visitId,
    this.shiftId,
    this.clientId,
    this.contractorId,
    this.raw = const {},
  });

  final String visitId;
  final String? shiftId;
  final String? clientId;
  final String? contractorId;
  final Map<String, dynamic> raw;

  factory ClaimsIntegrityTraceOut.fromJson(Map<String, dynamic> json) {
    return ClaimsIntegrityTraceOut(
      visitId: json['visit_id']?.toString() ?? '',
      shiftId: json['shift_id']?.toString(),
      clientId: json['client_id']?.toString(),
      contractorId: json['contractor_id']?.toString(),
      raw: Map<String, dynamic>.from(json),
    );
  }
}

class ClaimsIntegrityReportOut {
  const ClaimsIntegrityReportOut({
    required this.asOf,
    required this.dateFrom,
    required this.dateTo,
    required this.summary,
    required this.flags,
    required this.traces,
    required this.disclaimer,
    this.clientId,
    this.unclaimedAfterDays = 7,
    this.quantityToleranceHours = 0.05,
  });

  final DateTime asOf;
  final DateTime dateFrom;
  final DateTime dateTo;
  final String? clientId;
  final int unclaimedAfterDays;
  final double quantityToleranceHours;
  final Map<String, int> summary;
  final List<ClaimsIntegrityFlagOut> flags;
  final List<ClaimsIntegrityTraceOut> traces;
  final String disclaimer;

  int get flagCount => flags.length;

  int summaryCount(String key) => summary[key] ?? 0;

  factory ClaimsIntegrityReportOut.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(Object raw) => DateTime.parse(raw.toString());

    final summaryRaw = json['summary'];
    final summary = <String, int>{};
    if (summaryRaw is Map) {
      for (final e in summaryRaw.entries) {
        summary[e.key.toString()] = (e.value as num?)?.toInt() ?? 0;
      }
    }

    final flagsRaw = json['flags'];
    final flags = flagsRaw is List
        ? flagsRaw
            .whereType<Map>()
            .map(
              (e) => ClaimsIntegrityFlagOut.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList(growable: false)
        : const <ClaimsIntegrityFlagOut>[];

    final tracesRaw = json['traces'];
    final traces = tracesRaw is List
        ? tracesRaw
            .whereType<Map>()
            .map(
              (e) => ClaimsIntegrityTraceOut.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList(growable: false)
        : const <ClaimsIntegrityTraceOut>[];

    return ClaimsIntegrityReportOut(
      asOf: parseDate(json['as_of']),
      dateFrom: parseDate(json['date_from']),
      dateTo: parseDate(json['date_to']),
      clientId: json['client_id']?.toString(),
      unclaimedAfterDays: (json['unclaimed_after_days'] as num?)?.toInt() ?? 7,
      quantityToleranceHours:
          (json['quantity_tolerance_hours'] as num?)?.toDouble() ?? 0.05,
      summary: summary,
      flags: flags,
      traces: traces,
      disclaimer: json['disclaimer']?.toString() ??
          'Integrity flags highlight records commonly sampled during NDIS audits.',
    );
  }
}
