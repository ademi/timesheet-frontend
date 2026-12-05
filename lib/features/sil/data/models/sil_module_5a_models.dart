/// SIL Module 5A house evidence models (FE-4.7, G15).
///
/// Tenancy / SDA agreements are deliberately kept in a different group from
/// Service agreements so the UI (and readiness checks) never blur the two.

/// Visual / evidential group for a house document category.
enum SilDocGroup {
  /// Housing: tenancy + SDA agreements (accommodation).
  housingTenancy,

  /// Support: service agreements (supports delivered).
  serviceSupport,

  /// Safety plans, fire drills, governance minutes, other.
  safetyGovernance;

  String get label => switch (this) {
    SilDocGroup.housingTenancy => 'Housing / tenancy',
    SilDocGroup.serviceSupport => 'Service / support',
    SilDocGroup.safetyGovernance => 'Safety & governance',
  };

  String get subtitle => switch (this) {
    SilDocGroup.housingTenancy =>
      'Tenancy and SDA agreements (where the participant lives).',
    SilDocGroup.serviceSupport =>
      'Service agreements (the supports delivered). Keep separate from tenancy.',
    SilDocGroup.safetyGovernance =>
      'Safety plans, fire drill logs, governance minutes and other records.',
  };
}

/// `sil.house_documents.category` enum.
enum SilDocCategory {
  tenancyAgreement,
  sdaAgreement,
  serviceAgreement,
  safetyPlan,
  fireDrillLog,
  governanceMinutes,
  other;

  String get apiValue => switch (this) {
    SilDocCategory.tenancyAgreement => 'tenancy_agreement',
    SilDocCategory.sdaAgreement => 'sda_agreement',
    SilDocCategory.serviceAgreement => 'service_agreement',
    SilDocCategory.safetyPlan => 'safety_plan',
    SilDocCategory.fireDrillLog => 'fire_drill_log',
    SilDocCategory.governanceMinutes => 'governance_minutes',
    SilDocCategory.other => 'other',
  };

  String get label => switch (this) {
    SilDocCategory.tenancyAgreement => 'Tenancy agreement',
    SilDocCategory.sdaAgreement => 'SDA agreement',
    SilDocCategory.serviceAgreement => 'Service agreement',
    SilDocCategory.safetyPlan => 'Safety plan',
    SilDocCategory.fireDrillLog => 'Fire drill log',
    SilDocCategory.governanceMinutes => 'Governance minutes',
    SilDocCategory.other => 'Other',
  };

  SilDocGroup get group => switch (this) {
    SilDocCategory.tenancyAgreement ||
    SilDocCategory.sdaAgreement => SilDocGroup.housingTenancy,
    SilDocCategory.serviceAgreement => SilDocGroup.serviceSupport,
    SilDocCategory.safetyPlan ||
    SilDocCategory.fireDrillLog ||
    SilDocCategory.governanceMinutes ||
    SilDocCategory.other => SilDocGroup.safetyGovernance,
  };

  bool get isTenancyOrSda => group == SilDocGroup.housingTenancy;

  bool get isService => group == SilDocGroup.serviceSupport;

  static SilDocCategory? tryParse(String? raw) {
    for (final c in SilDocCategory.values) {
      if (c.apiValue == raw) return c;
    }
    return null;
  }

  /// Unknown server values fall back to [other] (never silently re-grouped
  /// into tenancy or service).
  static SilDocCategory parseOrOther(String? raw) =>
      tryParse(raw) ?? SilDocCategory.other;
}

/// Categories in picker order: housing → service → safety/governance.
List<SilDocCategory> silDocCategoriesForPicker() => [
  for (final g in SilDocGroup.values)
    for (final c in SilDocCategory.values)
      if (c.group == g) c,
];

class SilHouseDocumentOut {
  const SilHouseDocumentOut({
    required this.id,
    required this.houseId,
    required this.category,
    required this.title,
    this.documentId,
    this.filename,
    this.notes,
    this.createdAt,
  });

  final String id;
  final String houseId;
  final SilDocCategory category;
  final String title;

  /// `docs.documents.id` (owner_type `sil_house`) when a file is attached.
  final String? documentId;
  final String? filename;
  final String? notes;
  final DateTime? createdAt;

  bool get hasFile => documentId != null && documentId!.isNotEmpty;

  factory SilHouseDocumentOut.fromJson(Map<String, dynamic> json) {
    final filename = json['filename']?.toString();
    final title = json['title']?.toString();
    final cat = SilDocCategory.parseOrOther(json['category']?.toString());
    return SilHouseDocumentOut(
      id: json['id'].toString(),
      houseId: (json['house_id'] ?? '').toString(),
      category: cat,
      title:
          (title != null && title.trim().isNotEmpty)
              ? title.trim()
              : (filename != null && filename.trim().isNotEmpty)
              ? filename.trim()
              : cat.label,
      documentId: json['document_id']?.toString(),
      filename: filename,
      notes: json['notes']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class SilHouseDocumentCreateRequest {
  const SilHouseDocumentCreateRequest({
    required this.category,
    required this.title,
    this.documentId,
    this.notes,
  });

  final SilDocCategory category;
  final String title;
  final String? documentId;
  final String? notes;

  Map<String, dynamic> toJson() => {
    'category': category.apiValue,
    'title': title,
    if (documentId != null && documentId!.isNotEmpty) 'document_id': documentId,
    if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
  };
}

/// Documents split into the three visual groups (order preserved).
class SilDocGroups {
  const SilDocGroups({
    required this.housingTenancy,
    required this.serviceSupport,
    required this.safetyGovernance,
  });

  final List<SilHouseDocumentOut> housingTenancy;
  final List<SilHouseDocumentOut> serviceSupport;
  final List<SilHouseDocumentOut> safetyGovernance;

  List<SilHouseDocumentOut> forGroup(SilDocGroup g) => switch (g) {
    SilDocGroup.housingTenancy => housingTenancy,
    SilDocGroup.serviceSupport => serviceSupport,
    SilDocGroup.safetyGovernance => safetyGovernance,
  };

  int get total =>
      housingTenancy.length + serviceSupport.length + safetyGovernance.length;

  /// Any document appearing in more than one group (should never happen).
  bool get hasCrossGroupOverlap {
    final seen = <String>{};
    for (final g in SilDocGroup.values) {
      for (final d in forGroup(g)) {
        if (!seen.add(d.id)) return true;
      }
    }
    return false;
  }
}

SilDocGroups groupSilHouseDocuments(Iterable<SilHouseDocumentOut> docs) {
  final housing = <SilHouseDocumentOut>[];
  final service = <SilHouseDocumentOut>[];
  final safety = <SilHouseDocumentOut>[];
  for (final d in docs) {
    switch (d.category.group) {
      case SilDocGroup.housingTenancy:
        housing.add(d);
      case SilDocGroup.serviceSupport:
        service.add(d);
      case SilDocGroup.safetyGovernance:
        safety.add(d);
    }
  }
  return SilDocGroups(
    housingTenancy: housing,
    serviceSupport: service,
    safetyGovernance: safety,
  );
}

/// Supported decision-making record for one resident.
class SilDecisionRecordOut {
  const SilDecisionRecordOut({
    required this.id,
    required this.houseId,
    required this.clientId,
    required this.decisionTopic,
    required this.participantChoice,
    this.clientName,
    this.supportersInvolved,
    this.recordedAt,
    this.recordedByUserId,
  });

  final String id;
  final String houseId;
  final String clientId;
  final String? clientName;
  final String decisionTopic;
  final String participantChoice;
  final String? supportersInvolved;
  final DateTime? recordedAt;
  final String? recordedByUserId;

  factory SilDecisionRecordOut.fromJson(Map<String, dynamic> json) {
    final supporters = json['supporters_involved'];
    return SilDecisionRecordOut(
      id: json['id'].toString(),
      houseId: (json['house_id'] ?? '').toString(),
      clientId: (json['client_id'] ?? '').toString(),
      clientName: json['client_name']?.toString(),
      decisionTopic: (json['decision_topic'] ?? '').toString(),
      participantChoice: (json['participant_choice'] ?? '').toString(),
      supportersInvolved:
          supporters is List
              ? supporters.map((e) => e.toString()).join(', ')
              : supporters?.toString(),
      recordedAt: DateTime.tryParse(
        (json['recorded_at'] ?? json['created_at'])?.toString() ?? '',
      ),
      recordedByUserId: json['recorded_by_user_id']?.toString(),
    );
  }
}

class SilDecisionRecordCreateRequest {
  const SilDecisionRecordCreateRequest({
    required this.clientId,
    required this.decisionTopic,
    required this.participantChoice,
    this.supportersInvolved,
  });

  final String clientId;
  final String decisionTopic;
  final String participantChoice;
  final String? supportersInvolved;

  Map<String, dynamic> toJson() => {
    'client_id': clientId,
    'decision_topic': decisionTopic,
    'participant_choice': participantChoice,
    if (supportersInvolved != null && supportersInvolved!.trim().isNotEmpty)
      'supporters_involved': supportersInvolved!.trim(),
  };
}

/// One readiness check row from `GET …/module-5a-evidence`.
class SilModule5aCheck {
  const SilModule5aCheck({
    required this.code,
    required this.label,
    required this.passed,
    this.detail,
  });

  final String code;
  final String label;
  final bool passed;
  final String? detail;

  static const tenancyServiceSeparationCode = 'tenancy_service_separation';

  bool get isTenancyServiceSeparation =>
      code == tenancyServiceSeparationCode ||
      code.contains('separation') ||
      code.contains('tenancy');

  factory SilModule5aCheck.fromJson(
    Map<String, dynamic> json, {
    String? fallbackCode,
  }) {
    final code =
        (json['code'] ?? json['key'] ?? json['id'] ?? fallbackCode ?? 'check')
            .toString();
    final rawLabel = json['label'] ?? json['name'] ?? json['title'];
    return SilModule5aCheck(
      code: code,
      label:
          rawLabel != null && rawLabel.toString().trim().isNotEmpty
              ? rawLabel.toString().trim()
              : silModule5aCheckLabel(code),
      passed: _parsePassed(json),
      detail: (json['detail'] ?? json['message'] ?? json['reason'])?.toString(),
    );
  }

  static bool _parsePassed(Map<String, dynamic> json) {
    for (final key in const ['passed', 'ok', 'pass', 'ready', 'satisfied']) {
      final v = json[key];
      if (v is bool) return v;
    }
    final status = json['status']?.toString().toLowerCase();
    return status == 'pass' ||
        status == 'passed' ||
        status == 'ok' ||
        status == 'ready';
  }
}

/// Upload content-type from filename (PDF / images / Office; else octet-stream).
String silContentTypeFor(String filename) {
  final lower = filename.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  if (lower.endsWith('.doc')) return 'application/msword';
  return 'application/octet-stream';
}

/// Human labels for known check codes; unknown codes are humanised.
String silModule5aCheckLabel(String code) {
  switch (code) {
    case 'tenancy_service_separation':
    case 'tenancy_service_agreement_separation':
    case 'tenancy_separate_from_service':
      return 'Tenancy and service agreements kept separate';
    case 'safety_plan':
    case 'has_safety_plan':
    case 'safety_plans':
      return 'Safety plan on file';
    case 'members':
    case 'present_members':
    case 'residents':
    case 'has_members':
      return 'House has present residents';
    case 'decision_records':
    case 'decisions':
    case 'has_decision_records':
      return 'Supported decision-making records';
    case 'roc':
    case 'roc_blocks':
      return 'Funded roster of care set';
    default:
      final words = code.replaceAll('_', ' ').trim();
      if (words.isEmpty) return code;
      return words[0].toUpperCase() + words.substring(1);
  }
}

/// `GET /v1/sil/houses/{id}/module-5a-evidence`.
class SilModule5aEvidenceOut {
  const SilModule5aEvidenceOut({
    required this.houseId,
    required this.ready,
    required this.checks,
    this.documentCount,
    this.decisionCount,
    this.memberCount,
  });

  final String houseId;

  /// Overall readiness (server `ready`, else all checks passed).
  final bool ready;
  final List<SilModule5aCheck> checks;
  final int? documentCount;
  final int? decisionCount;
  final int? memberCount;

  List<SilModule5aCheck> get failedChecks =>
      checks.where((c) => !c.passed).toList(growable: false);

  SilModule5aCheck? get tenancyServiceSeparationCheck {
    for (final c in checks) {
      if (c.isTenancyServiceSeparation) return c;
    }
    return null;
  }

  factory SilModule5aEvidenceOut.fromJson(Map<String, dynamic> json) {
    final checks = _parseChecks(json['checks']);
    final overall = json['ready'] ?? json['overall_ready'] ?? json['is_ready'];
    final ready =
        overall is bool
            ? overall
            : (checks.isNotEmpty && checks.every((c) => c.passed));
    return SilModule5aEvidenceOut(
      houseId: (json['house_id'] ?? '').toString(),
      ready: ready,
      checks: checks,
      documentCount: _asInt(json['document_count'] ?? json['documents_count']),
      decisionCount: _asInt(json['decision_count'] ?? json['decisions_count']),
      memberCount: _asInt(json['member_count'] ?? json['present_members']),
    );
  }

  static int? _asInt(Object? v) => v is num ? v.toInt() : null;

  static List<SilModule5aCheck> _parseChecks(Object? raw) {
    if (raw is List) {
      return [
        for (final item in raw)
          if (item is Map)
            SilModule5aCheck.fromJson(Map<String, dynamic>.from(item)),
      ];
    }
    if (raw is Map) {
      // `{ "safety_plan": true, "decision_records": {"ok": false, ...} }`
      return [
        for (final e in raw.entries)
          if (e.value is bool)
            SilModule5aCheck(
              code: e.key.toString(),
              label: silModule5aCheckLabel(e.key.toString()),
              passed: e.value as bool,
            )
          else if (e.value is Map)
            SilModule5aCheck.fromJson(
              Map<String, dynamic>.from(e.value as Map),
              fallbackCode: e.key.toString(),
            ),
      ];
    }
    return const [];
  }
}
