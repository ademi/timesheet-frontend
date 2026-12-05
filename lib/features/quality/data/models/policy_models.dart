// Policy library (`/v1/quality/policies`) + acknowledgements — FE-5.4(a) / G20.

import 'quality_json.dart';

/// Review state derived from `review_due_date`.
enum PolicyReviewState { notSet, ok, dueSoon, overdue }

/// Acknowledgement methods (default `in_app`).
abstract final class PolicyAckMethod {
  PolicyAckMethod._();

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

/// Suggested policy categories (free text on the API).
const List<String> kPolicyCategories = <String>[
  'governance',
  'safeguarding',
  'complaints',
  'incident_management',
  'privacy',
  'workforce',
  'restrictive_practices',
  'emergency',
  'other',
];

class PolicyOut {
  const PolicyOut({
    required this.id,
    required this.tenantId,
    required this.title,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.category,
    this.version,
    this.effectiveFrom,
    this.reviewDueDate,
    this.documentId,
    this.requiresWorkerAck = false,
    this.ackCount,
    this.pendingAck,
  });

  final String id;
  final String tenantId;
  final String title;
  final String? category;
  final String? version;
  final DateTime? effectiveFrom;
  final DateTime? reviewDueDate;
  final String? documentId;
  final bool requiresWorkerAck;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Acknowledgements recorded for the current version (when provided).
  final int? ackCount;

  /// Server hint for the calling worker (`null` when the API does not say).
  final bool? pendingAck;

  bool get isActive =>
      status == 'active' || status == 'published' || status == 'current';

  String get categoryLabel {
    final c = category;
    if (c == null || c.isEmpty) return 'Uncategorised';
    final spaced = c.replaceAll('_', ' ');
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  PolicyReviewState reviewState({DateTime? now, int dueSoonDays = 30}) {
    final due = reviewDueDate;
    if (due == null) return PolicyReviewState.notSet;
    DateTime dateOnly(DateTime d) {
      final l = d.toLocal();
      return DateTime(l.year, l.month, l.day);
    }

    final today = dateOnly(now ?? DateTime.now());
    final dueDay = dateOnly(due);
    if (dueDay.isBefore(today)) return PolicyReviewState.overdue;
    if (dueDay.difference(today).inDays <= dueSoonDays) {
      return PolicyReviewState.dueSoon;
    }
    return PolicyReviewState.ok;
  }

  factory PolicyOut.fromJson(Map<String, dynamic> json) {
    final created = qjDateOr(json['created_at'], qjEpoch);
    return PolicyOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id']?.toString() ?? '',
      title: json['title']?.toString() ?? json['name']?.toString() ?? '',
      category: qjString(json['category']),
      version: qjString(json['version']),
      effectiveFrom: qjDate(json['effective_from']),
      reviewDueDate: qjDate(json['review_due_date']),
      documentId: qjString(json['document_id']),
      requiresWorkerAck: qjBool(json['requires_worker_ack']) ?? false,
      status: json['status']?.toString() ?? 'active',
      createdAt: created,
      updatedAt: qjDateOr(json['updated_at'], created),
      ackCount: qjInt(json['ack_count']),
      pendingAck: qjBool(
        json['pending_ack'] ??
            json['needs_ack'] ??
            (json['acknowledged_by_me'] != null
                ? !(qjBool(json['acknowledged_by_me']) ?? false)
                : null),
      ),
    );
  }
}

class PolicyAckOut {
  const PolicyAckOut({
    required this.id,
    required this.policyId,
    required this.acknowledgedAt,
    this.userId,
    this.contractorId,
    this.subjectName,
    this.policyVersion,
    this.method,
  });

  final String id;
  final String policyId;
  final String? userId;
  final String? contractorId;
  final String? subjectName;
  final String? policyVersion;
  final String? method;
  final DateTime acknowledgedAt;

  bool get isWorker => contractorId != null && contractorId!.isNotEmpty;

  factory PolicyAckOut.fromJson(Map<String, dynamic> json) {
    return PolicyAckOut(
      id: json['id']?.toString() ?? '',
      policyId:
          json['policy_id']?.toString() ?? json['policy']?.toString() ?? '',
      userId: qjString(json['user_id']),
      contractorId:
          qjString(json['contractor_id']) ??
          (json['subject_type']?.toString() == 'worker'
              ? qjString(json['subject_id'])
              : null),
      subjectName:
          qjString(json['subject_name']) ?? qjString(json['display_name']),
      policyVersion: qjString(json['policy_version'] ?? json['version']),
      method: qjString(json['method']),
      acknowledgedAt:
          qjDate(json['acknowledged_at']) ??
          qjDate(json['created_at']) ??
          qjEpoch,
    );
  }
}

/// Pure helpers for the worker "pending policy acknowledgement" banner.
abstract final class PolicyPending {
  PolicyPending._();

  /// `true` when [policy] still needs an acknowledgement from [contractorId].
  ///
  /// Only active policies flagged `requires_worker_ack` count. A server hint
  /// (`pending_ack` / `acknowledged_by_me`) wins; otherwise [acks] are checked
  /// for the current policy version.
  static bool isPendingFor(
    PolicyOut policy,
    List<PolicyAckOut> acks,
    String contractorId,
  ) {
    if (!policy.isActive || !policy.requiresWorkerAck) return false;
    final hint = policy.pendingAck;
    if (hint != null) return hint;
    final acked = acks.any(
      (a) =>
          a.contractorId == contractorId &&
          (policy.version == null ||
              a.policyVersion == null ||
              a.policyVersion == policy.version),
    );
    return !acked;
  }
}

abstract final class PolicyRequests {
  PolicyRequests._();

  static Map<String, dynamic> create({
    required String title,
    String? category,
    String? version,
    DateTime? effectiveFrom,
    DateTime? reviewDueDate,
    String? documentId,
    bool requiresWorkerAck = false,
  }) => {
    'title': title.trim(),
    if (qjTrimmed(category) != null) 'category': qjTrimmed(category),
    if (qjTrimmed(version) != null) 'version': qjTrimmed(version),
    if (effectiveFrom != null) 'effective_from': qjIsoDate(effectiveFrom),
    if (reviewDueDate != null) 'review_due_date': qjIsoDate(reviewDueDate),
    if (documentId != null && documentId.isNotEmpty) 'document_id': documentId,
    'requires_worker_ack': requiresWorkerAck,
  };

  /// Staff-recorded acknowledgement for a worker (`contractor_id`) or staff
  /// member (`user_id`).
  static Map<String, dynamic> ack({
    String? contractorId,
    String? userId,
    String method = PolicyAckMethod.inApp,
  }) => {
    if (qjTrimmed(contractorId) != null)
      'contractor_id': qjTrimmed(contractorId),
    if (qjTrimmed(userId) != null) 'user_id': qjTrimmed(userId),
    'method': method,
  };

  /// Worker self-ack (`POST /v1/contractor-me/policies/{id}/ack`).
  static Map<String, dynamic> workerAck({
    String method = PolicyAckMethod.inApp,
  }) => {'method': method};
}
