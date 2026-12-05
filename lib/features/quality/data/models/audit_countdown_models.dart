// Tenant NDIS audit countdown (`GET /v1/tenants/current/audit-countdown`).

class AuditCountdownMilestoneOut {
  const AuditCountdownMilestoneOut({
    required this.key,
    required this.label,
    required this.dueDate,
    required this.daysRemaining,
    required this.window,
  });

  final String key;
  final String label;
  final DateTime dueDate;
  final int daysRemaining;

  /// upcoming | due | overdue | past
  final String window;

  factory AuditCountdownMilestoneOut.fromJson(Map<String, dynamic> json) {
    return AuditCountdownMilestoneOut(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      dueDate: DateTime.parse(json['due_date'].toString()),
      daysRemaining: (json['days_remaining'] as num?)?.toInt() ?? 0,
      window: json['window']?.toString() ?? '',
    );
  }
}

class AuditCountdownOut {
  const AuditCountdownOut({
    required this.asOf,
    this.ndisAuditType,
    this.registrationStartDate,
    this.registrationExpiryDate,
    this.midtermAuditDueDate,
    this.midtermAuditDueDateIsDefault = false,
    this.recertificationDueDate,
    this.month12PrepDate,
    this.daysToMidterm,
    this.daysToRecertification,
    this.milestones = const [],
    this.disclaimer =
        'Countdown dates are provider-recorded planning aids commonly sampled '
            'during NDIS audits; confirm current Commission requirements independently.',
  });

  final DateTime asOf;
  final String? ndisAuditType;
  final DateTime? registrationStartDate;
  final DateTime? registrationExpiryDate;
  final DateTime? midtermAuditDueDate;
  final bool midtermAuditDueDateIsDefault;
  final DateTime? recertificationDueDate;
  final DateTime? month12PrepDate;
  final int? daysToMidterm;
  final int? daysToRecertification;
  final List<AuditCountdownMilestoneOut> milestones;
  final String disclaimer;

  /// Soonest actionable milestone still upcoming/due/overdue (not past).
  AuditCountdownMilestoneOut? get primaryMilestone {
    final actionable = milestones
        .where((m) => m.window != 'past')
        .toList(growable: false);
    if (actionable.isEmpty) return null;
    actionable.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
    return actionable.first;
  }

  /// Show banner when month-12 prep / mid-term / recert is within ~1 year,
  /// or already overdue.
  bool get shouldShowBanner {
    final m = primaryMilestone;
    if (m == null) return false;
    if (m.window == 'overdue' || m.window == 'due') return true;
    return m.daysRemaining <= 365;
  }

  int get urgencyDays {
    final m = primaryMilestone;
    if (m == null) return 999;
    return m.daysRemaining;
  }

  factory AuditCountdownOut.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(Object? raw) {
      if (raw == null) return null;
      return DateTime.tryParse(raw.toString());
    }

    final rawMilestones = json['milestones'];
    final milestones =
        rawMilestones is List
            ? rawMilestones
                .whereType<Map>()
                .map(
                  (e) => AuditCountdownMilestoneOut.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList(growable: false)
            : const <AuditCountdownMilestoneOut>[];

    return AuditCountdownOut(
      asOf: DateTime.parse(json['as_of'].toString()),
      ndisAuditType: json['ndis_audit_type']?.toString(),
      registrationStartDate: parseDate(json['registration_start_date']),
      registrationExpiryDate: parseDate(json['registration_expiry_date']),
      midtermAuditDueDate: parseDate(json['midterm_audit_due_date']),
      midtermAuditDueDateIsDefault:
          json['midterm_audit_due_date_is_default'] == true,
      recertificationDueDate: parseDate(json['recertification_due_date']),
      month12PrepDate: parseDate(json['month_12_prep_date']),
      daysToMidterm: (json['days_to_midterm'] as num?)?.toInt(),
      daysToRecertification: (json['days_to_recertification'] as num?)?.toInt(),
      milestones: milestones,
      disclaimer:
          json['disclaimer']?.toString() ??
          'Countdown dates are provider-recorded planning aids commonly sampled '
              'during NDIS audits; confirm current Commission requirements independently.',
    );
  }
}
