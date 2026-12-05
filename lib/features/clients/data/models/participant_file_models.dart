// FE-4.4 participant file hardening (G13): service agreements, risk
// assessments and the document-expiry digest.

const serviceAgreementStatuses = <String>[
  'draft',
  'active',
  'superseded',
  'expired',
];

const riskLevels = <String>['low', 'medium', 'high', 'critical'];

const digestKindServiceAgreementReview = 'service_agreement_review';
const digestKindRiskAssessmentReview = 'risk_assessment_review';
const digestKindLegalAcceptanceExpiry = 'legal_acceptance_expiry';

DateTime? _parseDate(Object? raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

String? _str(Object? raw) {
  if (raw == null) return null;
  final s = raw.toString();
  return s.trim().isEmpty ? null : s;
}

/// `yyyy-MM-dd` for API date fields (also accepted for datetime fields).
String formatApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole days from [now] (date-only) until [due]; negative when overdue.
int daysUntil(DateTime due, {DateTime? now}) {
  final a = _dateOnly((now ?? DateTime.now()));
  final b = _dateOnly(due.isUtc ? due.toLocal() : due);
  return b.difference(a).inDays;
}

/// Review / expiry urgency bucket used by chips and banners.
enum ReviewDueState { none, ok, dueSoon, overdue }

ReviewDueState reviewDueState(
  DateTime? due, {
  DateTime? now,
  int soonDays = 30,
}) {
  if (due == null) return ReviewDueState.none;
  final d = daysUntil(due, now: now);
  if (d < 0) return ReviewDueState.overdue;
  if (d <= soonDays) return ReviewDueState.dueSoon;
  return ReviewDueState.ok;
}

class ServiceAgreementOut {
  const ServiceAgreementOut({
    required this.id,
    required this.clientId,
    required this.versionNumber,
    required this.status,
    this.startDate,
    this.endDate,
    this.reviewDueDate,
    this.signedAt,
    this.signatureMethod,
    this.signedByName,
    this.signedByRelationship,
    this.deliveredToParticipantAt,
    this.deliveryMethod,
    this.documentId,
    this.supersedesAgreementId,
    this.createdAt,
  });

  final String id;
  final String clientId;
  final int versionNumber;

  /// draft | active | superseded | expired
  final String status;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? reviewDueDate;
  final DateTime? signedAt;
  final String? signatureMethod;
  final String? signedByName;
  final String? signedByRelationship;
  final DateTime? deliveredToParticipantAt;
  final String? deliveryMethod;
  final String? documentId;
  final String? supersedesAgreementId;
  final DateTime? createdAt;

  bool get isActive => status == 'active';
  bool get isDraft => status == 'draft';
  bool get isSuperseded => status == 'superseded';
  bool get isExpired => status == 'expired';
  bool get isSigned => signedAt != null;
  bool get isDelivered => deliveredToParticipantAt != null;

  /// Review chip only matters for live agreements.
  ReviewDueState get reviewState =>
      (isActive || isDraft) ? reviewDueState(reviewDueDate) : ReviewDueState.none;

  factory ServiceAgreementOut.fromJson(Map<String, dynamic> json) {
    return ServiceAgreementOut(
      id: json['id']?.toString() ?? '',
      clientId: json['client_id']?.toString() ?? '',
      versionNumber: (json['version_number'] as num?)?.toInt() ?? 1,
      status: json['status']?.toString() ?? 'draft',
      startDate: _parseDate(json['start_date']),
      endDate: _parseDate(json['end_date']),
      reviewDueDate: _parseDate(json['review_due_date']),
      signedAt: _parseDate(json['signed_at']),
      signatureMethod: _str(json['signature_method']),
      signedByName: _str(json['signed_by_name']),
      signedByRelationship: _str(json['signed_by_relationship']),
      deliveredToParticipantAt: _parseDate(json['delivered_to_participant_at']),
      deliveryMethod: _str(json['delivery_method']),
      documentId: _str(json['document_id']),
      supersedesAgreementId: _str(json['supersedes_agreement_id']),
      createdAt: _parseDate(json['created_at']),
    );
  }
}

/// `POST .../service-agreements` body. [activate] supersedes the prior active.
class ServiceAgreementCreateRequest {
  const ServiceAgreementCreateRequest({
    this.startDate,
    this.endDate,
    this.reviewDueDate,
    this.signedAt,
    this.signatureMethod,
    this.signedByName,
    this.signedByRelationship,
    this.deliveredToParticipantAt,
    this.deliveryMethod,
    this.documentId,
    this.supersedesAgreementId,
    this.activate = false,
  });

  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? reviewDueDate;
  final DateTime? signedAt;
  final String? signatureMethod;
  final String? signedByName;
  final String? signedByRelationship;
  final DateTime? deliveredToParticipantAt;
  final String? deliveryMethod;
  final String? documentId;
  final String? supersedesAgreementId;
  final bool activate;

  Map<String, dynamic> toJson() => {
    if (startDate != null) 'start_date': formatApiDate(startDate!),
    if (endDate != null) 'end_date': formatApiDate(endDate!),
    if (reviewDueDate != null) 'review_due_date': formatApiDate(reviewDueDate!),
    if (signedAt != null) 'signed_at': formatApiDate(signedAt!),
    if (signatureMethod != null) 'signature_method': signatureMethod,
    if (signedByName != null) 'signed_by_name': signedByName,
    if (signedByRelationship != null)
      'signed_by_relationship': signedByRelationship,
    if (deliveredToParticipantAt != null)
      'delivered_to_participant_at': formatApiDate(deliveredToParticipantAt!),
    if (deliveryMethod != null) 'delivery_method': deliveryMethod,
    if (documentId != null) 'document_id': documentId,
    if (supersedesAgreementId != null)
      'supersedes_agreement_id': supersedesAgreementId,
    'activate': activate,
  };
}

/// `PATCH .../service-agreements/{id}` — only set fields are sent.
class ServiceAgreementPatchRequest {
  const ServiceAgreementPatchRequest({
    this.status,
    this.endDate,
    this.reviewDueDate,
    this.signedAt,
    this.signatureMethod,
    this.signedByName,
    this.signedByRelationship,
    this.deliveredToParticipantAt,
    this.deliveryMethod,
    this.documentId,
  });

  final String? status;
  final DateTime? endDate;
  final DateTime? reviewDueDate;
  final DateTime? signedAt;
  final String? signatureMethod;
  final String? signedByName;
  final String? signedByRelationship;
  final DateTime? deliveredToParticipantAt;
  final String? deliveryMethod;
  final String? documentId;

  Map<String, dynamic> toJson() => {
    if (status != null) 'status': status,
    if (endDate != null) 'end_date': formatApiDate(endDate!),
    if (reviewDueDate != null) 'review_due_date': formatApiDate(reviewDueDate!),
    if (signedAt != null) 'signed_at': formatApiDate(signedAt!),
    if (signatureMethod != null) 'signature_method': signatureMethod,
    if (signedByName != null) 'signed_by_name': signedByName,
    if (signedByRelationship != null)
      'signed_by_relationship': signedByRelationship,
    if (deliveredToParticipantAt != null)
      'delivered_to_participant_at': formatApiDate(deliveredToParticipantAt!),
    if (deliveryMethod != null) 'delivery_method': deliveryMethod,
    if (documentId != null) 'document_id': documentId,
  };
}

/// One structured hazard row. Server stores `hazard_items` free-form, so
/// unknown keys survive in [extra].
class HazardItem {
  const HazardItem({
    required this.hazard,
    this.riskLevel,
    this.controls,
    this.extra = const {},
  });

  final String hazard;
  final String? riskLevel;
  final String? controls;
  final Map<String, dynamic> extra;

  factory HazardItem.fromJson(Map<String, dynamic> json) {
    const known = {
      'hazard',
      'name',
      'title',
      'risk_level',
      'rating',
      'controls',
      'control_measures',
      'mitigation',
    };
    return HazardItem(
      hazard:
          _str(json['hazard']) ??
          _str(json['name']) ??
          _str(json['title']) ??
          '',
      riskLevel: _str(json['risk_level']) ?? _str(json['rating']),
      controls:
          _str(json['controls']) ??
          _str(json['control_measures']) ??
          _str(json['mitigation']),
      extra: {
        for (final e in json.entries)
          if (!known.contains(e.key)) e.key: e.value,
      },
    );
  }

  Map<String, dynamic> toJson() => {
    ...extra,
    'hazard': hazard,
    if (riskLevel != null) 'risk_level': riskLevel,
    if (controls != null) 'controls': controls,
  };

  /// Accepts a list (of maps / strings) or a map (`hazard -> detail`).
  static List<HazardItem> parseAll(Object? raw) {
    final out = <HazardItem>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          out.add(HazardItem.fromJson(Map<String, dynamic>.from(e)));
        } else if (e != null && e.toString().trim().isNotEmpty) {
          out.add(HazardItem(hazard: e.toString()));
        }
      }
    } else if (raw is Map) {
      for (final e in raw.entries) {
        final v = e.value;
        if (v is Map) {
          final item = HazardItem.fromJson(Map<String, dynamic>.from(v));
          out.add(
            item.hazard.isEmpty
                ? HazardItem(
                  hazard: e.key.toString(),
                  riskLevel: item.riskLevel,
                  controls: item.controls,
                  extra: item.extra,
                )
                : item,
          );
        } else {
          out.add(
            HazardItem(
              hazard: e.key.toString(),
              controls: v == null ? null : _str(v),
            ),
          );
        }
      }
    }
    return out;
  }
}

class RiskAssessmentOut {
  const RiskAssessmentOut({
    required this.id,
    required this.clientId,
    required this.version,
    required this.status,
    required this.overallRiskLevel,
    this.hazardItems = const [],
    this.assessedBy,
    this.assessedAt,
    this.reviewDueDate,
    this.documentId,
    this.createdAt,
  });

  final String id;
  final String clientId;
  final int version;

  /// Free-form server status (`draft` | `active` | `superseded` | …).
  final String status;

  /// low | medium | high | critical
  final String overallRiskLevel;
  final List<HazardItem> hazardItems;
  final String? assessedBy;
  final DateTime? assessedAt;
  final DateTime? reviewDueDate;
  final String? documentId;
  final DateTime? createdAt;

  bool get isActive => status == 'active';
  bool get isDraft => status == 'draft';
  bool get isSuperseded => status == 'superseded';

  ReviewDueState get reviewState =>
      (isActive || isDraft) ? reviewDueState(reviewDueDate) : ReviewDueState.none;

  factory RiskAssessmentOut.fromJson(Map<String, dynamic> json) {
    return RiskAssessmentOut(
      id: json['id']?.toString() ?? '',
      clientId: json['client_id']?.toString() ?? '',
      version:
          (json['version'] as num?)?.toInt() ??
          (json['version_number'] as num?)?.toInt() ??
          1,
      status: json['status']?.toString() ?? 'draft',
      overallRiskLevel: json['overall_risk_level']?.toString() ?? 'low',
      hazardItems: HazardItem.parseAll(json['hazard_items']),
      assessedBy: _str(json['assessed_by']),
      assessedAt: _parseDate(json['assessed_at']),
      reviewDueDate: _parseDate(json['review_due_date']),
      documentId: _str(json['document_id']),
      createdAt: _parseDate(json['created_at']),
    );
  }
}

class RiskAssessmentCreateRequest {
  const RiskAssessmentCreateRequest({
    required this.overallRiskLevel,
    this.hazardItems = const [],
    this.assessedBy,
    this.assessedAt,
    this.reviewDueDate,
    this.documentId,
    this.activate = false,
  });

  final String overallRiskLevel;
  final List<HazardItem> hazardItems;
  final String? assessedBy;
  final DateTime? assessedAt;
  final DateTime? reviewDueDate;
  final String? documentId;
  final bool activate;

  Map<String, dynamic> toJson() => {
    'overall_risk_level': overallRiskLevel,
    'hazard_items': [for (final h in hazardItems) h.toJson()],
    if (assessedBy != null) 'assessed_by': assessedBy,
    if (assessedAt != null) 'assessed_at': formatApiDate(assessedAt!),
    if (reviewDueDate != null) 'review_due_date': formatApiDate(reviewDueDate!),
    if (documentId != null) 'document_id': documentId,
    'activate': activate,
  };
}

class RiskAssessmentPatchRequest {
  const RiskAssessmentPatchRequest({
    this.status,
    this.overallRiskLevel,
    this.hazardItems,
    this.assessedBy,
    this.assessedAt,
    this.reviewDueDate,
    this.documentId,
  });

  final String? status;
  final String? overallRiskLevel;
  final List<HazardItem>? hazardItems;
  final String? assessedBy;
  final DateTime? assessedAt;
  final DateTime? reviewDueDate;
  final String? documentId;

  Map<String, dynamic> toJson() => {
    if (status != null) 'status': status,
    if (overallRiskLevel != null) 'overall_risk_level': overallRiskLevel,
    if (hazardItems != null)
      'hazard_items': [for (final h in hazardItems!) h.toJson()],
    if (assessedBy != null) 'assessed_by': assessedBy,
    if (assessedAt != null) 'assessed_at': formatApiDate(assessedAt!),
    if (reviewDueDate != null) 'review_due_date': formatApiDate(reviewDueDate!),
    if (documentId != null) 'document_id': documentId,
  };
}

/// One row of `GET /v1/clients/document-expiry-digest`.
class DocumentExpiryDigestItem {
  const DocumentExpiryDigestItem({
    required this.kind,
    required this.clientId,
    this.clientName,
    this.label,
    this.dueDate,
    this.daysRemaining,
    this.referenceId,
  });

  /// service_agreement_review | risk_assessment_review |
  /// legal_acceptance_expiry
  final String kind;
  final String clientId;
  final String? clientName;
  final String? label;

  /// Review-due or expiry date.
  final DateTime? dueDate;
  final int? daysRemaining;
  final String? referenceId;

  bool get isServiceAgreement => kind == digestKindServiceAgreementReview;
  bool get isRiskAssessment => kind == digestKindRiskAssessmentReview;
  bool get isLegalExpiry => kind == digestKindLegalAcceptanceExpiry;

  /// Server `days_remaining` wins; otherwise derived from [dueDate].
  int? get effectiveDays {
    if (daysRemaining != null) return daysRemaining;
    final d = dueDate;
    return d == null ? null : daysUntil(d);
  }

  bool get isOverdue => (effectiveDays ?? 0) < 0;

  String get kindLabel {
    switch (kind) {
      case digestKindServiceAgreementReview:
        return 'Service agreement review';
      case digestKindRiskAssessmentReview:
        return 'Risk assessment review';
      case digestKindLegalAcceptanceExpiry:
        return 'Consent expiry';
      default:
        return 'Document';
    }
  }

  /// Display line, e.g. "Service agreement review overdue by 4 days".
  String get summary {
    final days = effectiveDays;
    final base = (label != null && label!.isNotEmpty) ? label! : kindLabel;
    if (days == null) return base;
    if (days < 0) {
      final n = -days;
      return '$base overdue by $n day${n == 1 ? '' : 's'}';
    }
    if (days == 0) return '$base due today';
    return '$base due in $days day${days == 1 ? '' : 's'}';
  }

  factory DocumentExpiryDigestItem.fromJson(Map<String, dynamic> json) {
    return DocumentExpiryDigestItem(
      kind: json['kind']?.toString() ?? '',
      clientId: json['client_id']?.toString() ?? '',
      clientName:
          _str(json['client_name']) ??
          _str(json['client_full_name']) ??
          _str(json['full_name']),
      label:
          _str(json['label']) ??
          _str(json['title']) ??
          _str(json['document_label']),
      dueDate:
          _parseDate(json['due_date']) ??
          _parseDate(json['expires_at']) ??
          _parseDate(json['expiry_date']) ??
          _parseDate(json['review_due_date']),
      daysRemaining:
          (json['days_remaining'] as num?)?.toInt() ??
          (json['days_until_due'] as num?)?.toInt(),
      referenceId:
          _str(json['reference_id']) ??
          _str(json['agreement_id']) ??
          _str(json['assessment_id']) ??
          _str(json['id']),
    );
  }
}

/// Accepts a bare list or an `{ "items": [...] }` envelope.
List<DocumentExpiryDigestItem> parseDocumentExpiryDigest(Object? raw) {
  final list =
      raw is Map ? (raw['items'] ?? raw['results'] ?? const []) : raw;
  if (list is! List) return const [];
  return [
    for (final e in list)
      if (e is Map)
        DocumentExpiryDigestItem.fromJson(Map<String, dynamic>.from(e)),
  ];
}
