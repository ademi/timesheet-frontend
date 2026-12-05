// Emergency & disaster plans (`/v1/quality/emergency-plans`) — FE-4.8 / G16.

/// Plan scope values accepted by the API.
abstract final class EmergencyPlanScope {
  EmergencyPlanScope._();

  static const org = 'org';
  static const site = 'site';
  static const silHouse = 'sil_house';

  static const all = <String>[org, site, silHouse];

  static bool requiresScopeId(String scope) =>
      scope == site || scope == silHouse;

  static String label(String scope) {
    switch (scope) {
      case org:
        return 'Organisation';
      case site:
        return 'Site';
      case silHouse:
        return 'SIL house';
      default:
        return scope;
    }
  }

  /// Returns an error message, or `null` when [scope] / [scopeId] are valid.
  ///
  /// `scope_id` is required for `site` and `sil_house`, and must be omitted
  /// for `org`.
  static String? validate(String scope, String? scopeId) {
    if (!all.contains(scope)) return 'Unknown plan scope "$scope"';
    final id = scopeId?.trim() ?? '';
    if (requiresScopeId(scope)) {
      if (id.isEmpty) {
        return '${label(scope)} plans need a ${scope == site ? 'site' : 'house'} selected';
      }
    } else if (id.isNotEmpty) {
      return 'Organisation plans cannot have a scope id';
    }
    return null;
  }
}

/// Acknowledgement subject types.
abstract final class EmergencyAckSubjectType {
  EmergencyAckSubjectType._();

  static const worker = 'worker';
  static const participant = 'participant';

  static const all = <String>[worker, participant];

  static String label(String type) {
    switch (type) {
      case worker:
        return 'Worker';
      case participant:
        return 'Participant';
      default:
        return type;
    }
  }
}

/// Acknowledgement methods (default `in_app`).
abstract final class EmergencyAckMethod {
  EmergencyAckMethod._();

  static const inApp = 'in_app';
  static const verbal = 'verbal';
  static const paper = 'paper';

  static const all = <String>[inApp, verbal, paper];

  static String label(String method) {
    switch (method) {
      case inApp:
        return 'In app';
      case verbal:
        return 'Verbal';
      case paper:
        return 'Paper';
      default:
        return method;
    }
  }
}

/// Review state derived from `review_due_date`.
enum EmergencyPlanReviewState { notSet, ok, dueSoon, overdue }

DateTime? _parseDate(Object? raw) {
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString());
}

bool? _parseBool(Object? raw) {
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  if (raw is String) {
    final v = raw.toLowerCase();
    if (v == 'true') return true;
    if (v == 'false') return false;
  }
  return null;
}

class EmergencyPlanOut {
  const EmergencyPlanOut({
    required this.id,
    required this.tenantId,
    required this.title,
    required this.scope,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.scopeId,
    this.scopeLabel,
    this.description,
    this.documentId,
    this.version,
    this.reviewDueDate,
    this.lastTestedOn,
    this.ackCount,
    this.pendingAck,
  });

  final String id;
  final String tenantId;
  final String title;

  /// `org` | `site` | `sil_house`.
  final String scope;
  final String? scopeId;

  /// Server-resolved site / house name when provided.
  final String? scopeLabel;
  final String? description;
  final String? documentId;
  final String? version;
  final DateTime? reviewDueDate;
  final DateTime? lastTestedOn;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Number of acknowledgements recorded for the current version (if provided).
  final int? ackCount;

  /// Server hint for the calling worker: `true` when this plan still needs
  /// their acknowledgement. `null` when the API does not say.
  final bool? pendingAck;

  bool get isActive => status == 'active' || status == 'published';

  String get scopeDisplay {
    final base = EmergencyPlanScope.label(scope);
    final detail = scopeLabel?.trim();
    if (detail != null && detail.isNotEmpty) return '$base · $detail';
    return base;
  }

  EmergencyPlanReviewState reviewState({DateTime? now, int dueSoonDays = 30}) {
    final due = reviewDueDate;
    if (due == null) return EmergencyPlanReviewState.notSet;
    final today = _dateOnly(now ?? DateTime.now());
    final dueDay = _dateOnly(due);
    if (dueDay.isBefore(today)) return EmergencyPlanReviewState.overdue;
    if (dueDay.difference(today).inDays <= dueSoonDays) {
      return EmergencyPlanReviewState.dueSoon;
    }
    return EmergencyPlanReviewState.ok;
  }

  static DateTime _dateOnly(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  factory EmergencyPlanOut.fromJson(Map<String, dynamic> json) {
    final created =
        DateTime.tryParse(json['created_at']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return EmergencyPlanOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id']?.toString() ?? '',
      title: json['title']?.toString() ?? json['name']?.toString() ?? '',
      scope: json['scope']?.toString() ?? EmergencyPlanScope.org,
      scopeId: json['scope_id']?.toString(),
      scopeLabel:
          json['scope_name']?.toString() ?? json['scope_label']?.toString(),
      description: json['description']?.toString() ?? json['notes']?.toString(),
      documentId: json['document_id']?.toString(),
      version: json['version']?.toString(),
      reviewDueDate: _parseDate(json['review_due_date']),
      lastTestedOn: _parseDate(
        json['last_tested_on'] ?? json['last_tested_at'],
      ),
      status: json['status']?.toString() ?? 'active',
      createdAt: created,
      updatedAt:
          DateTime.tryParse(json['updated_at']?.toString() ?? '') ?? created,
      ackCount: (json['ack_count'] as num?)?.toInt(),
      pendingAck: _parseBool(
        json['pending_ack'] ??
            json['needs_ack'] ??
            json['requires_ack'] ??
            (json['acknowledged_by_me'] != null
                ? !(_parseBool(json['acknowledged_by_me']) ?? false)
                : null),
      ),
    );
  }
}

class EmergencyPlanAckOut {
  const EmergencyPlanAckOut({
    required this.id,
    required this.planId,
    required this.subjectType,
    required this.subjectId,
    required this.method,
    required this.acknowledgedAt,
    this.subjectName,
    this.planVersion,
    this.recordedByUserId,
  });

  final String id;
  final String planId;

  /// `worker` | `participant`.
  final String subjectType;
  final String subjectId;
  final String? subjectName;
  final String method;
  final String? planVersion;
  final String? recordedByUserId;
  final DateTime acknowledgedAt;

  bool get isWorker => subjectType == EmergencyAckSubjectType.worker;

  factory EmergencyPlanAckOut.fromJson(Map<String, dynamic> json) {
    return EmergencyPlanAckOut(
      id: json['id']?.toString() ?? '',
      planId:
          json['plan_id']?.toString() ??
          json['emergency_plan_id']?.toString() ??
          '',
      subjectType:
          json['subject_type']?.toString() ?? EmergencyAckSubjectType.worker,
      subjectId: json['subject_id']?.toString() ?? '',
      subjectName:
          json['subject_name']?.toString() ?? json['display_name']?.toString(),
      method: json['method']?.toString() ?? EmergencyAckMethod.inApp,
      planVersion: json['plan_version']?.toString(),
      recordedByUserId: json['recorded_by_user_id']?.toString(),
      acknowledgedAt:
          DateTime.tryParse(json['acknowledged_at']?.toString() ?? '') ??
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

/// Request body builders (kept pure so they can be unit tested).
abstract final class EmergencyPlanRequests {
  EmergencyPlanRequests._();

  static String isoDate(DateTime d) {
    final l = DateTime(d.year, d.month, d.day);
    return '${l.year.toString().padLeft(4, '0')}-'
        '${l.month.toString().padLeft(2, '0')}-'
        '${l.day.toString().padLeft(2, '0')}';
  }

  static Map<String, dynamic> create({
    required String title,
    required String scope,
    String? scopeId,
    String? description,
    DateTime? reviewDueDate,
    DateTime? lastTestedOn,
    String? documentId,
  }) {
    final id = scopeId?.trim();
    return {
      'title': title.trim(),
      'scope': scope,
      if (EmergencyPlanScope.requiresScopeId(scope) &&
          id != null &&
          id.isNotEmpty)
        'scope_id': id,
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      if (reviewDueDate != null) 'review_due_date': isoDate(reviewDueDate),
      if (lastTestedOn != null) 'last_tested_on': isoDate(lastTestedOn),
      if (documentId != null && documentId.isNotEmpty)
        'document_id': documentId,
    };
  }

  static Map<String, dynamic> ack({
    required String subjectType,
    required String subjectId,
    String method = EmergencyAckMethod.inApp,
  }) => {
    'subject_type': subjectType,
    'subject_id': subjectId,
    'method': method,
  };

  /// Worker self-ack (`POST /v1/contractor-me/emergency-plans/{id}/ack`).
  static Map<String, dynamic> workerAck({
    String method = EmergencyAckMethod.inApp,
  }) => {'method': method};
}
