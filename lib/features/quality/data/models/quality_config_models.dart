// Tenant quality config + Practice Standards catalogue / evidence mappings (FE-4.1).
//
// Parsing is defensive: the API may add/omit fields, and numerics can arrive
// as int, double or string.

int? _asInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim());
  return null;
}

bool? _asBool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
  }
  return null;
}

String? _asString(dynamic v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

DateTime? _asDate(dynamic v) {
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  return null;
}

List<int> _asIntList(dynamic v) {
  if (v is! List) return const [];
  final out = <int>[];
  for (final e in v) {
    final n = _asInt(e);
    if (n != null) out.add(n);
  }
  return out;
}

Map<String, dynamic> _asMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};

/// SA roster gate modes accepted by the API.
const List<String> kSaRosterGateModes = ['off', 'warn', 'hard'];

/// Keys of the tenant-editable regulatory constants (PATCH body keys).
abstract final class QualityConfigKeys {
  QualityConfigKeys._();

  static const p1IncidentHours = 'p1_incident_hours';
  static const p2IncidentBusinessDays = 'p2_incident_business_days';
  static const capDefaultDueDays = 'cap_default_due_days';
  static const credentialAlertLeadDays = 'credential_alert_lead_days';
  static const noteLateGraceMinutes = 'note_late_grace_minutes';
  static const saRosterGateMode = 'sa_roster_gate_mode';
  static const module2aEnabled = 'module_2a_enabled';
  static const auditExternalShare = 'audit_external_share';

  static const editable = <String>[
    p1IncidentHours,
    p2IncidentBusinessDays,
    capDefaultDueDays,
    credentialAlertLeadDays,
    noteLateGraceMinutes,
    saRosterGateMode,
    module2aEnabled,
    auditExternalShare,
  ];
}

class QualityConfigEffective {
  const QualityConfigEffective({
    this.p1IncidentHours,
    this.p2IncidentBusinessDays,
    this.capDefaultDueDays,
    this.riskRoleUpdateBusinessDays,
    this.retentionYears,
    this.credentialAlertLeadDays = const [],
    this.noteLateGraceMinutes,
    this.saRosterGateMode,
    this.module2aEnabled,
    this.auditExternalShare,
  });

  final int? p1IncidentHours;
  final int? p2IncidentBusinessDays;
  final int? capDefaultDueDays;
  final int? riskRoleUpdateBusinessDays;
  final int? retentionYears;
  final List<int> credentialAlertLeadDays;
  final int? noteLateGraceMinutes;
  final String? saRosterGateMode;
  final bool? module2aEnabled;

  /// Shape not fixed by the API (bool or object) — kept raw for display only.
  final dynamic auditExternalShare;

  /// `true` only when the tenant has external auditor share links enabled.
  ///
  /// Accepts a plain bool or an object with an `enabled` flag; anything else
  /// (including `null`) is treated as disabled.
  bool get auditExternalShareEnabled {
    final v = auditExternalShare;
    if (v is bool) return v;
    if (v is Map) return _asBool(v['enabled']) ?? false;
    return _asBool(v) ?? false;
  }

  factory QualityConfigEffective.fromJson(Map<String, dynamic> json) {
    return QualityConfigEffective(
      p1IncidentHours: _asInt(json['p1_incident_hours']),
      p2IncidentBusinessDays: _asInt(json['p2_incident_business_days']),
      capDefaultDueDays: _asInt(json['cap_default_due_days']),
      riskRoleUpdateBusinessDays: _asInt(
        json['risk_role_update_business_days'],
      ),
      retentionYears: _asInt(json['retention_years']),
      credentialAlertLeadDays: _asIntList(json['credential_alert_lead_days']),
      noteLateGraceMinutes: _asInt(json['note_late_grace_minutes']),
      saRosterGateMode: _asString(json['sa_roster_gate_mode']),
      module2aEnabled: _asBool(json['module_2a_enabled']),
      auditExternalShare: json['audit_external_share'],
    );
  }
}

class QualityConfigOut {
  const QualityConfigOut({
    required this.tenantId,
    required this.effective,
    this.platformDefaults = const {},
    this.tenantOverrides = const {},
    this.overriddenFields = const [],
    this.updatedAt,
    this.disclaimer = '',
  });

  final String tenantId;
  final QualityConfigEffective effective;
  final Map<String, dynamic> platformDefaults;
  final Map<String, dynamic> tenantOverrides;
  final List<String> overriddenFields;
  final DateTime? updatedAt;
  final String disclaimer;

  /// True when [key] is a tenant override (not inherited from the platform).
  bool isOverridden(String key) {
    if (overriddenFields.contains(key)) return true;
    return tenantOverrides[key] != null;
  }

  factory QualityConfigOut.fromJson(Map<String, dynamic> json) {
    final overridden = json['overridden_fields'];
    return QualityConfigOut(
      tenantId: json['tenant_id']?.toString() ?? '',
      effective: QualityConfigEffective.fromJson(_asMap(json['effective'])),
      platformDefaults: _asMap(json['platform_defaults']),
      tenantOverrides: _asMap(json['tenant_overrides']),
      overriddenFields:
          overridden is List
              ? overridden.map((e) => e.toString()).toList(growable: false)
              : const [],
      updatedAt: _asDate(json['updated_at']),
      disclaimer: json['disclaimer']?.toString().trim() ?? '',
    );
  }
}

class PracticeStandardOut {
  const PracticeStandardOut({
    required this.id,
    required this.code,
    this.frameworkCode = '',
    this.domain,
    this.module,
    this.title,
    this.indicatorText = '',
    this.active = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String frameworkCode;
  final String? domain;
  final String? module;
  final String code;
  final String? title;
  final String indicatorText;
  final bool active;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory PracticeStandardOut.fromJson(Map<String, dynamic> json) {
    return PracticeStandardOut(
      id: json['id']?.toString() ?? '',
      frameworkCode: json['framework_code']?.toString() ?? '',
      domain: _asString(json['domain']),
      module: _asString(json['module']),
      code: json['code']?.toString() ?? '',
      title: _asString(json['title']),
      indicatorText:
          (json['indicator_text'] ?? json['description'] ?? '').toString(),
      active: _asBool(json['active'] ?? json['is_active']) ?? true,
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }
}

class EvidenceMappingOut {
  const EvidenceMappingOut({
    required this.id,
    required this.standardId,
    this.recordType,
    this.docCategory,
    this.entityType,
    this.standardCode,
    this.active = true,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String standardId;
  final String? recordType;
  final String? docCategory;
  final String? entityType;

  /// Denormalised code from the API, when provided.
  final String? standardCode;
  final bool active;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory EvidenceMappingOut.fromJson(Map<String, dynamic> json) {
    return EvidenceMappingOut(
      id: json['id']?.toString() ?? '',
      standardId:
          (json['standard_id'] ?? json['practice_standard_id'] ?? '')
              .toString(),
      recordType: _asString(json['record_type']),
      docCategory: _asString(json['doc_category']),
      entityType: _asString(json['entity_type']),
      standardCode: _asString(json['standard_code']),
      active: _asBool(json['active'] ?? json['is_active']) ?? true,
      notes: _asString(json['notes']),
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }
}
