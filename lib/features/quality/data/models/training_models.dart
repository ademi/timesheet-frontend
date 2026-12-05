// Workforce training matrix, records, gap report and supervision sessions
// (`/v1/workforce/training-*`, `/v1/workforce/supervision-sessions`).
//
// All parsers are defensive: unknown/missing fields degrade to null/defaults
// rather than throwing, as the backend payloads are still evolving.

String? _str(Object? v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.tryParse(v.toString());

int? _int(Object? v) {
  if (v is num) return v.toInt();
  if (v == null) return null;
  return int.tryParse(v.toString());
}

bool _bool(Object? v, {bool fallback = false}) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final l = v.toLowerCase();
    if (l == 'true' || l == '1' || l == 'yes') return true;
    if (l == 'false' || l == '0' || l == 'no') return false;
  }
  return fallback;
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Adds [months] calendar months (clamping the day to the target month).
DateTime addMonths(DateTime d, int months) {
  final total = d.month - 1 + months;
  final year = d.year + total ~/ 12;
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, d.day > lastDay ? lastDay : d.day);
}

// ---------------------------------------------------------------------------
// Matrix
// ---------------------------------------------------------------------------

class TrainingMatrixRowOut {
  const TrainingMatrixRowOut({
    required this.id,
    required this.topic,
    required this.isMandatory,
    required this.enforceRosterGate,
    this.roleId,
    this.roleName,
    this.refresherMonths,
    this.notes,
  });

  final String id;

  /// `risk_assessed_role_id` (or `role_id`); null = applies to all roles.
  final String? roleId;
  final String? roleName;
  final String topic;
  final bool isMandatory;
  final int? refresherMonths;
  final bool enforceRosterGate;
  final String? notes;

  factory TrainingMatrixRowOut.fromJson(Map<String, dynamic> json) {
    return TrainingMatrixRowOut(
      id: json['id'].toString(),
      roleId: _str(json['risk_assessed_role_id'] ?? json['role_id']),
      roleName: _str(json['role_name'] ?? json['risk_assessed_role_name']),
      topic: json['topic']?.toString() ?? '',
      isMandatory: _bool(json['is_mandatory'], fallback: true),
      refresherMonths: _int(json['refresher_months']),
      enforceRosterGate: _bool(json['enforce_roster_gate']),
      notes: _str(json['notes']),
    );
  }
}

// ---------------------------------------------------------------------------
// Records
// ---------------------------------------------------------------------------

class TrainingRecordOut {
  const TrainingRecordOut({
    required this.id,
    required this.contractorId,
    required this.topic,
    required this.status,
    this.contractorName,
    this.trainingProvider,
    this.completedOn,
    this.expiresOn,
    this.refresherMonths,
    this.certificateDocumentId,
    this.notes,
  });

  final String id;
  final String contractorId;
  final String? contractorName;
  final String topic;
  final String? trainingProvider;
  final DateTime? completedOn;
  final DateTime? expiresOn;
  final int? refresherMonths;
  final String? certificateDocumentId;
  final String status;
  final String? notes;

  /// Server expiry, else derived from completion + refresher months.
  DateTime? get effectiveExpiry {
    if (expiresOn != null) return _dateOnly(expiresOn!);
    if (completedOn != null &&
        refresherMonths != null &&
        refresherMonths! > 0) {
      return addMonths(_dateOnly(completedOn!), refresherMonths!);
    }
    return null;
  }

  /// Days until expiry (negative when expired); null if no expiry applies.
  int? daysUntilExpiry({DateTime? now}) {
    final exp = effectiveExpiry;
    if (exp == null) return null;
    final today = _dateOnly(now ?? DateTime.now());
    return exp.difference(today).inDays;
  }

  bool isExpired({DateTime? now}) {
    final d = daysUntilExpiry(now: now);
    return d != null && d < 0;
  }

  /// Within [withinDays] of expiry but not yet expired.
  bool isRefresherDue({int withinDays = 60, DateTime? now}) {
    final d = daysUntilExpiry(now: now);
    return d != null && d >= 0 && d <= withinDays;
  }

  bool get hasCertificate => certificateDocumentId != null;

  factory TrainingRecordOut.fromJson(Map<String, dynamic> json) {
    return TrainingRecordOut(
      id: json['id'].toString(),
      contractorId: json['contractor_id']?.toString() ?? '',
      contractorName: _str(json['contractor_name'] ?? json['worker_name']),
      topic: json['topic']?.toString() ?? '',
      trainingProvider: _str(json['training_provider']),
      completedOn: _date(json['completed_on']),
      expiresOn: _date(json['expires_on']),
      refresherMonths: _int(json['refresher_months']),
      certificateDocumentId: _str(json['certificate_document_id']),
      status: json['status']?.toString() ?? 'completed',
      notes: _str(json['notes']),
    );
  }
}

// ---------------------------------------------------------------------------
// Gap report
// ---------------------------------------------------------------------------

class TrainingGapOut {
  const TrainingGapOut({
    required this.contractorId,
    required this.topic,
    required this.gapReason,
    required this.isMandatory,
    required this.enforceRosterGate,
    this.contractorName,
    this.roleId,
    this.roleName,
    this.expiresOn,
    this.lastCompletedOn,
  });

  final String contractorId;
  final String? contractorName;
  final String? roleId;
  final String? roleName;
  final String topic;

  /// e.g. `missing`, `expired`, `refresher_due`.
  final String gapReason;
  final bool isMandatory;
  final bool enforceRosterGate;
  final DateTime? expiresOn;
  final DateTime? lastCompletedOn;

  factory TrainingGapOut.fromJson(Map<String, dynamic> json) {
    return TrainingGapOut(
      contractorId: json['contractor_id']?.toString() ?? '',
      contractorName: _str(json['contractor_name'] ?? json['worker_name']),
      roleId: _str(json['risk_assessed_role_id'] ?? json['role_id']),
      roleName: _str(json['role_name'] ?? json['risk_assessed_role_name']),
      topic: json['topic']?.toString() ?? '',
      gapReason:
          (json['gap_reason'] ?? json['reason'] ?? json['status'] ?? 'missing')
              .toString(),
      isMandatory: _bool(json['is_mandatory'], fallback: true),
      enforceRosterGate: _bool(json['enforce_roster_gate']),
      expiresOn: _date(json['expires_on']),
      lastCompletedOn: _date(json['last_completed_on'] ?? json['completed_on']),
    );
  }
}

// ---------------------------------------------------------------------------
// Supervision
// ---------------------------------------------------------------------------

class SupervisionSessionOut {
  const SupervisionSessionOut({
    required this.id,
    required this.contractorId,
    required this.competencySignoff,
    this.contractorName,
    this.supervisorUserId,
    this.supervisorName,
    this.sessionDate,
    this.sessionType,
    this.notes,
    this.nextDueDate,
    this.documentId,
  });

  final String id;
  final String contractorId;
  final String? contractorName;
  final String? supervisorUserId;
  final String? supervisorName;
  final DateTime? sessionDate;
  final String? sessionType;
  final String? notes;
  final bool competencySignoff;
  final DateTime? nextDueDate;
  final String? documentId;

  bool isNextDueOverdue({DateTime? now}) {
    if (nextDueDate == null) return false;
    return _dateOnly(nextDueDate!).isBefore(_dateOnly(now ?? DateTime.now()));
  }

  factory SupervisionSessionOut.fromJson(Map<String, dynamic> json) {
    return SupervisionSessionOut(
      id: json['id'].toString(),
      contractorId: json['contractor_id']?.toString() ?? '',
      contractorName: _str(json['contractor_name'] ?? json['worker_name']),
      supervisorUserId: _str(json['supervisor_user_id']),
      supervisorName: _str(json['supervisor_name'] ?? json['supervisor_email']),
      sessionDate: _date(json['session_date']),
      sessionType: _str(json['session_type']),
      notes: _str(json['notes']),
      competencySignoff: _bool(json['competency_signoff']),
      nextDueDate: _date(json['next_due_date']),
      documentId: _str(json['document_id']),
    );
  }
}
