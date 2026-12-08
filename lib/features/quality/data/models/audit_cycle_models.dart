// Audit cycles, participant opt-outs, CAPs and external auditor share links
// (`/v1/quality/audit-cycles`, `/v1/public/auditor-share`) — FE-5.1..FE-5.3.

import 'quality_json.dart';

/// `audit_type` values accepted by the API.
abstract final class AuditCycleType {
  AuditCycleType._();

  static const verification = 'verification';
  static const certification = 'certification';
  static const midterm = 'midterm';
  static const recertification = 'recertification';
  static const condition = 'condition';

  static const all = <String>[
    verification,
    certification,
    midterm,
    recertification,
    condition,
  ];

  static String label(String type) {
    switch (type) {
      case verification:
        return 'Verification';
      case certification:
        return 'Certification';
      case midterm:
        return 'Mid-term';
      case recertification:
        return 'Recertification';
      case condition:
        return 'Condition';
      default:
        return type;
    }
  }
}

/// CAP `finding_rating` values (`0_major` = Rating 0, `1_minor` = Rating 1).
abstract final class CapFindingRating {
  CapFindingRating._();

  static const major = '0_major';
  static const minor = '1_minor';

  static const all = <String>[major, minor];

  static String label(String rating) {
    switch (rating) {
      case major:
        return 'Rating 0 · Major';
      case minor:
        return 'Rating 1 · Minor';
      default:
        return rating;
    }
  }
}

/// CAP status values used by the UI (server is the source of truth).
abstract final class CapStatus {
  CapStatus._();

  static const open = 'open';
  static const inProgress = 'in_progress';
  static const closed = 'closed';

  static const all = <String>[open, inProgress, closed];

  static String label(String status) {
    switch (status) {
      case open:
        return 'Open';
      case inProgress:
        return 'In progress';
      case closed:
        return 'Closed';
      default:
        return status;
    }
  }
}

/// Participant notification methods.
abstract final class AuditNotifyMethod {
  AuditNotifyMethod._();

  static const email = 'email';
  static const phone = 'phone';
  static const inPerson = 'in_person';
  static const letter = 'letter';

  static const all = <String>[email, phone, inPerson, letter];

  static String label(String m) {
    switch (m) {
      case email:
        return 'Email';
      case phone:
        return 'Phone';
      case inPerson:
        return 'In person';
      case letter:
        return 'Letter';
      default:
        return m;
    }
  }
}

class AuditCycleOut {
  const AuditCycleOut({
    required this.id,
    required this.tenantId,
    required this.auditType,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.auditorOrg,
    this.scheduledStage1At,
    this.scheduledStage2At,
    this.samplePeriodFrom,
    this.samplePeriodTo,
    this.sampleSizeEstimate,
    this.notes,
    this.participantCount,
    this.optedOutCount,
    this.selectedCount,
    this.capCount,
  });

  final String id;
  final String tenantId;
  final String auditType;
  final String status;
  final String? auditorOrg;
  final DateTime? scheduledStage1At;
  final DateTime? scheduledStage2At;
  final DateTime? samplePeriodFrom;
  final DateTime? samplePeriodTo;
  final int? sampleSizeEstimate;
  final String? notes;
  final int? participantCount;
  final int? optedOutCount;
  final int? selectedCount;
  final int? capCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get typeLabel => AuditCycleType.label(auditType);

  bool get isClosed => status == 'closed' || status == 'completed';

  factory AuditCycleOut.fromJson(Map<String, dynamic> json) {
    final created = qjDateOr(json['created_at'], qjEpoch);
    return AuditCycleOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id']?.toString() ?? '',
      auditType: json['audit_type']?.toString() ?? AuditCycleType.verification,
      status: json['status']?.toString() ?? 'planned',
      auditorOrg: qjString(json['auditor_org']),
      scheduledStage1At: qjDate(json['scheduled_stage1_at']),
      scheduledStage2At: qjDate(json['scheduled_stage2_at']),
      samplePeriodFrom: qjDate(json['sample_period_from']),
      samplePeriodTo: qjDate(json['sample_period_to']),
      sampleSizeEstimate: qjInt(json['sample_size_estimate']),
      notes: qjString(json['notes']),
      participantCount: qjInt(json['participant_count']),
      optedOutCount: qjInt(json['opted_out_count']),
      selectedCount: qjInt(json['selected_count']),
      capCount: qjInt(json['cap_count']),
      createdAt: created,
      updatedAt: qjDateOr(json['updated_at'], created),
    );
  }
}

class AuditCycleParticipantOut {
  const AuditCycleParticipantOut({
    required this.id,
    required this.cycleId,
    required this.clientId,
    this.clientName,
    this.notifiedAt,
    this.method,
    this.optedOut = false,
    this.optedOutAt,
    this.selectedInSample = false,
    this.auditPackId,
  });

  final String id;
  final String cycleId;
  final String clientId;
  final String? clientName;
  final DateTime? notifiedAt;
  final String? method;
  final bool optedOut;
  final DateTime? optedOutAt;
  final bool selectedInSample;

  /// Latest evidence pack generated for this participant (when the API says).
  final String? auditPackId;

  bool get isNotified => notifiedAt != null;

  /// Eligible for evidence packs: sampled and not opted out.
  bool get canGeneratePack => selectedInSample && !optedOut;

  factory AuditCycleParticipantOut.fromJson(Map<String, dynamic> json) {
    final client = qjMap(json['client']);
    return AuditCycleParticipantOut(
      id:
          (json['id'] ?? json['participant_id'] ?? json['client_id'])
              .toString(),
      cycleId:
          json['cycle_id']?.toString() ??
          json['audit_cycle_id']?.toString() ??
          '',
      clientId: json['client_id']?.toString() ?? client['id']?.toString() ?? '',
      clientName:
          qjString(json['client_display_name']) ??
          qjString(json['client_name']) ??
          qjString(json['full_name']) ??
          qjString(client['full_name']) ??
          qjString(client['display_name']),
      notifiedAt: qjDate(json['notified_at']),
      method: qjString(json['method']),
      optedOut: qjBool(json['opted_out']) ?? false,
      optedOutAt: qjDate(json['opted_out_at']),
      selectedInSample: qjBool(json['selected_in_sample']) ?? false,
      auditPackId: qjString(json['audit_pack_id']),
    );
  }
}

class SampleSizeOut {
  const SampleSizeOut({
    required this.population,
    required this.recommendedSampleSize,
    required this.disclaimer,
    this.eligiblePopulation,
    this.optedOutCount,
    this.auditType,
    this.formula,
  });

  final int population;
  final int recommendedSampleSize;

  /// Always surface this whenever [recommendedSampleSize] is displayed.
  final String disclaimer;
  final int? eligiblePopulation;
  final int? optedOutCount;
  final String? auditType;
  final String? formula;

  factory SampleSizeOut.fromJson(Map<String, dynamic> json) {
    return SampleSizeOut(
      population: qjInt(json['population']) ?? 0,
      recommendedSampleSize:
          qjInt(json['recommended_sample_size'] ?? json['sample_size']) ?? 0,
      disclaimer: json['disclaimer']?.toString().trim() ?? '',
      eligiblePopulation: qjInt(json['eligible_population']),
      optedOutCount: qjInt(json['opted_out_count']),
      auditType: qjString(json['audit_type']),
      formula: qjString(json['formula']),
    );
  }
}

class CapOut {
  const CapOut({
    required this.id,
    required this.cycleId,
    required this.findingRating,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.standardCode,
    this.findingDescription,
    this.rootCause,
    this.actionPlan,
    this.ownerUserId,
    this.ownerName,
    this.dueDate,
    this.closedAt,
    this.evidenceDocumentId,
    this.ciActionId,
  });

  final String id;
  final String cycleId;
  final String findingRating;
  final String? standardCode;
  final String? findingDescription;
  final String? rootCause;
  final String? actionPlan;
  final String? ownerUserId;
  final String? ownerName;
  final DateTime? dueDate;
  final DateTime? closedAt;
  final String? evidenceDocumentId;
  final String? ciActionId;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isClosed => closedAt != null || status == CapStatus.closed;
  bool get isMajor => findingRating == CapFindingRating.major;

  bool isOverdue({DateTime? now}) {
    final due = dueDate;
    if (due == null || isClosed) return false;
    final n = (now ?? DateTime.now()).toLocal();
    final today = DateTime(n.year, n.month, n.day);
    final d = due.toLocal();
    return DateTime(d.year, d.month, d.day).isBefore(today);
  }

  factory CapOut.fromJson(Map<String, dynamic> json) {
    final created = qjDateOr(json['created_at'], qjEpoch);
    return CapOut(
      id: json['id'].toString(),
      cycleId:
          json['cycle_id']?.toString() ??
          json['audit_cycle_id']?.toString() ??
          '',
      findingRating:
          json['finding_rating']?.toString() ?? CapFindingRating.minor,
      standardCode: qjString(json['standard_code']),
      findingDescription: qjString(json['finding_description']),
      rootCause: qjString(json['root_cause']),
      actionPlan: qjString(json['action_plan']),
      ownerUserId: qjString(json['owner_user_id']),
      ownerName: qjString(json['owner_name']),
      dueDate: qjDate(json['due_date']),
      closedAt: qjDate(json['closed_at']),
      evidenceDocumentId: qjString(json['evidence_document_id']),
      ciActionId: qjString(json['ci_action_id']),
      status: json['status']?.toString() ?? CapStatus.open,
      createdAt: created,
      updatedAt: qjDateOr(json['updated_at'], created),
    );
  }
}

class AuditorShareLinkOut {
  const AuditorShareLinkOut({
    required this.id,
    required this.cycleId,
    required this.createdAt,
    this.label,
    this.expiresAt,
    this.maxUses,
    this.useCount,
    this.revokedAt,
    this.lastUsedAt,
  });

  final String id;
  final String cycleId;
  final String? label;
  final DateTime? expiresAt;
  final int? maxUses;
  final int? useCount;
  final DateTime? revokedAt;
  final DateTime? lastUsedAt;
  final DateTime createdAt;

  bool get isRevoked => revokedAt != null;

  bool isExpired({DateTime? now}) {
    final e = expiresAt;
    return e != null && e.isBefore(now ?? DateTime.now());
  }

  bool get isExhausted =>
      maxUses != null && useCount != null && useCount! >= maxUses!;

  bool isActive({DateTime? now}) =>
      !isRevoked && !isExpired(now: now) && !isExhausted;

  factory AuditorShareLinkOut.fromJson(Map<String, dynamic> json) {
    return AuditorShareLinkOut(
      id: (json['id'] ?? json['link_id']).toString(),
      cycleId:
          json['cycle_id']?.toString() ??
          json['audit_cycle_id']?.toString() ??
          '',
      label: qjString(json['label']),
      expiresAt: qjDate(json['expires_at']),
      maxUses: qjInt(json['max_uses']),
      useCount: qjInt(json['use_count'] ?? json['uses']),
      revokedAt: qjDate(json['revoked_at']),
      lastUsedAt: qjDate(json['last_used_at']),
      createdAt: qjDateOr(json['created_at'], qjEpoch),
    );
  }
}

/// `POST .../share-links` — [token] and [passcode] are returned **once**.
class AuditorShareCreateResult {
  const AuditorShareCreateResult({
    required this.link,
    required this.token,
    required this.passcode,
    this.url,
  });

  final AuditorShareLinkOut link;
  final String token;
  final String passcode;

  /// Server-provided absolute URL when present.
  final String? url;

  /// App-relative public path for the auditor viewer.
  String get publicPath => '/auditor/$token';

  factory AuditorShareCreateResult.fromJson(Map<String, dynamic> json) {
    final nested = json['link'] ?? json['share_link'];
    final linkJson = nested is Map ? Map<String, dynamic>.from(nested) : json;
    return AuditorShareCreateResult(
      link: AuditorShareLinkOut.fromJson(linkJson),
      token: json['token']?.toString() ?? '',
      passcode: json['passcode']?.toString() ?? '',
      url: qjString(json['url'] ?? json['share_url']),
    );
  }
}

/// Public read-only payload (`schema: rostiq.auditor_share.v1`).
class PublicAuditorShareOut {
  const PublicAuditorShareOut({
    required this.schema,
    required this.cycle,
    required this.participants,
    required this.caps,
    this.generatedAt,
    this.disclaimer,
    this.raw = const {},
  });

  final String schema;
  final Map<String, dynamic> cycle;
  final List<Map<String, dynamic>> participants;
  final List<Map<String, dynamic>> caps;
  final DateTime? generatedAt;
  final String? disclaimer;
  final Map<String, dynamic> raw;

  String? get cycleTitle {
    final type = qjString(cycle['audit_type']);
    if (type == null) return null;
    final org = qjString(cycle['auditor_org']);
    final base = '${AuditCycleType.label(type)} audit';
    return org == null ? base : '$base · $org';
  }

  factory PublicAuditorShareOut.fromJson(Map<String, dynamic> json) {
    final capsRaw =
        json['caps'] ?? json['cap_summary'] ?? json['corrective_actions'];
    return PublicAuditorShareOut(
      schema: json['schema']?.toString() ?? '',
      cycle: qjMap(json['cycle'] ?? json['audit_cycle']),
      participants: qjMapList(json['participants']),
      caps: capsRaw is Map ? qjMapList(capsRaw['items']) : qjMapList(capsRaw),
      generatedAt: qjDate(json['generated_at']),
      disclaimer: qjString(json['disclaimer']),
      raw: json,
    );
  }
}

/// Request body builders (pure — unit testable).
abstract final class AuditCycleRequests {
  AuditCycleRequests._();

  static Map<String, dynamic> create({
    required String auditType,
    String? auditorOrg,
    DateTime? scheduledStage1At,
    DateTime? scheduledStage2At,
    DateTime? samplePeriodFrom,
    DateTime? samplePeriodTo,
    String? notes,
  }) => {
    'audit_type': auditType,
    if (qjTrimmed(auditorOrg) != null) 'auditor_org': qjTrimmed(auditorOrg),
    if (scheduledStage1At != null)
      'scheduled_stage1_at': scheduledStage1At.toUtc().toIso8601String(),
    if (scheduledStage2At != null)
      'scheduled_stage2_at': scheduledStage2At.toUtc().toIso8601String(),
    if (samplePeriodFrom != null)
      'sample_period_from': qjIsoDate(samplePeriodFrom),
    if (samplePeriodTo != null) 'sample_period_to': qjIsoDate(samplePeriodTo),
    if (qjTrimmed(notes) != null) 'notes': qjTrimmed(notes),
  };

  /// Participant POST body (one client per request).
  static Map<String, dynamic> addParticipant(String clientId) => {
    'client_id': clientId,
  };

  /// PATCH body for a participant row.
  ///
  /// `opted_out` and `selected_in_sample` cannot both be true
  /// (`opted_out_cannot_be_sampled`); throws [ArgumentError] when asked to.
  ///
  /// Mark-notified uses API field `notified_at` (ISO timestamp), not a boolean.
  static Map<String, dynamic> participantPatch({
    bool? notified,
    DateTime? notifiedAt,
    bool? optedOut,
    bool? selectedInSample,
    String? method,
  }) {
    if (optedOut == true && selectedInSample == true) {
      throw ArgumentError(
        'A participant who has opted out cannot be selected in the sample',
      );
    }
    final when =
        notifiedAt ?? (notified == true ? DateTime.now().toUtc() : null);
    return {
      if (when != null) 'notified_at': when.toUtc().toIso8601String(),
      if (optedOut != null) 'opted_out': optedOut,
      if (selectedInSample != null) 'selected_in_sample': selectedInSample,
      if (qjTrimmed(method) != null) 'method': qjTrimmed(method),
    };
  }

  static Map<String, dynamic> patchStatus(String status) => {'status': status};
}

abstract final class CapRequests {
  CapRequests._();

  /// Default CAP due date from tenant config (`cap_default_due_days`).
  ///
  /// Returns `null` when the config value is unknown — callers then omit
  /// `due_date` and let the server apply its own default. Never falls back to
  /// a hard-coded number of days.
  static DateTime? defaultDueDate({int? defaultDays, DateTime? from}) {
    if (defaultDays == null || defaultDays < 0) return null;
    final base = (from ?? DateTime.now()).toLocal();
    return DateTime(base.year, base.month, base.day + defaultDays);
  }

  static Map<String, dynamic> create({
    required String findingRating,
    required String findingDescription,
    String? standardCode,
    String? rootCause,
    String? actionPlan,
    String? ownerUserId,
    DateTime? dueDate,
    bool createCiAction = false,
  }) => {
    'finding_rating': findingRating,
    'finding_description': findingDescription.trim(),
    if (qjTrimmed(standardCode) != null)
      'standard_code': qjTrimmed(standardCode),
    if (qjTrimmed(rootCause) != null) 'root_cause': qjTrimmed(rootCause),
    if (qjTrimmed(actionPlan) != null) 'action_plan': qjTrimmed(actionPlan),
    if (qjTrimmed(ownerUserId) != null) 'owner_user_id': qjTrimmed(ownerUserId),
    if (dueDate != null) 'due_date': qjIsoDate(dueDate),
    if (createCiAction) 'create_ci_action': true,
  };

  static Map<String, dynamic> closeWithEvidence({String? evidenceDocumentId}) =>
      {
        'status': CapStatus.closed,
        if (evidenceDocumentId != null && evidenceDocumentId.isNotEmpty)
          'evidence_document_id': evidenceDocumentId,
      };

  static Map<String, dynamic> evidence(String documentId) => {
    'evidence_document_id': documentId,
  };
}

abstract final class ShareLinkRequests {
  ShareLinkRequests._();

  static Map<String, dynamic> create({
    DateTime? expiresAt,
    int? maxUses,
    String? label,
  }) => {
    if (expiresAt != null) 'expires_at': expiresAt.toUtc().toIso8601String(),
    if (maxUses != null && maxUses > 0) 'max_uses': maxUses,
    if (qjTrimmed(label) != null) 'label': qjTrimmed(label),
  };
}
