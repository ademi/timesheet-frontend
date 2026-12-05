// Retention policies, legal holds, and archived records (BE-1).

class RetentionPolicyOut {
  const RetentionPolicyOut({
    required this.policyKey,
    required this.recordClass,
    required this.durationDays,
    required this.disposalAction,
    this.durationYears,
    this.legalSource,
    this.counselPending = false,
  });

  final String policyKey;
  final String recordClass;
  final int durationDays;
  final double? durationYears;
  final String disposalAction;
  final String? legalSource;
  final bool counselPending;

  factory RetentionPolicyOut.fromJson(Map<String, dynamic> json) {
    return RetentionPolicyOut(
      policyKey: json['policy_key']?.toString() ?? '',
      recordClass: json['record_class']?.toString() ?? '',
      durationDays: (json['duration_days'] as num?)?.toInt() ?? 0,
      durationYears: (json['duration_years'] as num?)?.toDouble(),
      disposalAction: json['disposal_action']?.toString() ?? '',
      legalSource: json['legal_source']?.toString(),
      counselPending: json['counsel_pending'] == true,
    );
  }
}

class LegalHoldOut {
  const LegalHoldOut({
    required this.id,
    required this.scopeType,
    required this.scopeId,
    required this.reason,
    required this.createdAt,
    this.createdByUserId,
    this.releasedByUserId,
    this.startsAt,
    this.reviewAt,
    this.releasedAt,
    this.isActive = true,
  });

  final String id;
  final String scopeType;
  final String scopeId;
  final String reason;
  final String? createdByUserId;
  final String? releasedByUserId;
  final DateTime? startsAt;
  final DateTime? reviewAt;
  final DateTime? releasedAt;
  final DateTime createdAt;
  final bool isActive;

  factory LegalHoldOut.fromJson(Map<String, dynamic> json) {
    return LegalHoldOut(
      id: json['id'].toString(),
      scopeType: json['scope_type']?.toString() ?? '',
      scopeId: json['scope_id']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      createdByUserId: json['created_by_user_id']?.toString(),
      releasedByUserId: json['released_by_user_id']?.toString(),
      startsAt:
          json['starts_at'] != null
              ? DateTime.tryParse(json['starts_at'].toString())
              : null,
      reviewAt:
          json['review_at'] != null
              ? DateTime.tryParse(json['review_at'].toString())
              : null,
      releasedAt:
          json['released_at'] != null
              ? DateTime.tryParse(json['released_at'].toString())
              : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      isActive:
          json['is_active'] == true ||
          (json['released_at'] == null && json['is_active'] != false),
    );
  }
}

class ArchivedRecordOut {
  const ArchivedRecordOut({
    required this.recordType,
    required this.recordId,
    required this.displayName,
    this.archivedAt,
    this.retainedUntil,
    this.underLegalHold = false,
    this.deletionBlocked = false,
  });

  final String recordType; // client | worker_engagement
  final String recordId;
  final String displayName;
  final DateTime? archivedAt;
  final DateTime? retainedUntil;
  final bool underLegalHold;
  final bool deletionBlocked;

  factory ArchivedRecordOut.fromJson(Map<String, dynamic> json) {
    return ArchivedRecordOut(
      recordType: json['record_type']?.toString() ?? '',
      recordId: json['record_id']?.toString() ?? '',
      displayName: json['display_name']?.toString() ?? '',
      archivedAt:
          json['archived_at'] != null
              ? DateTime.tryParse(json['archived_at'].toString())
              : null,
      retainedUntil:
          json['retained_until'] != null
              ? DateTime.tryParse(json['retained_until'].toString())
              : null,
      underLegalHold: json['under_legal_hold'] == true,
      deletionBlocked: json['deletion_blocked'] == true,
    );
  }

  int? get daysUntilRetentionEnds {
    final until = retainedUntil;
    if (until == null) return null;
    final now = DateTime.now().toUtc();
    return until.toUtc().difference(now).inDays;
  }
}

class ArchivedRecordsPage {
  const ArchivedRecordsPage({
    required this.items,
    this.total,
    this.limit,
    this.offset,
  });

  final List<ArchivedRecordOut> items;
  final int? total;
  final int? limit;
  final int? offset;

  factory ArchivedRecordsPage.fromJson(dynamic raw) {
    if (raw is List) {
      final items = raw
          .whereType<Map>()
          .map((e) => ArchivedRecordOut.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
      return ArchivedRecordsPage(items: items, total: items.length);
    }
    if (raw is Map) {
      final json = Map<String, dynamic>.from(raw);
      final list = json['items'] ?? json['records'] ?? const [];
      final items =
          list is List
              ? list
                  .whereType<Map>()
                  .map(
                    (e) => ArchivedRecordOut.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const <ArchivedRecordOut>[];
      return ArchivedRecordsPage(
        items: items,
        total: (json['total'] as num?)?.toInt(),
        limit: (json['limit'] as num?)?.toInt(),
        offset: (json['offset'] as num?)?.toInt(),
      );
    }
    return const ArchivedRecordsPage(items: []);
  }
}
