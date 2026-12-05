// Domain audit trail models (`GET /v1/audit/domain-events`).
class DomainAuditEventOut {
  const DomainAuditEventOut({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.createdAt,
    this.actorUserId,
    this.actorEmail,
    this.payload = const {},
    this.isBackfilled = false,
    this.backfillReason,
    this.deviceRecordedAt,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String action;
  final String? actorUserId;
  final String? actorEmail;
  final Map<String, dynamic> payload;
  final bool isBackfilled;
  final String? backfillReason;
  final DateTime? deviceRecordedAt;
  final DateTime createdAt;

  factory DomainAuditEventOut.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    Map<String, dynamic> payload = const {};
    if (rawPayload is Map) {
      payload = Map<String, dynamic>.from(rawPayload);
    } else if (rawPayload is String && rawPayload.trim().isNotEmpty) {
      // Older rows may store a JSON string; leave empty if unparseable here.
      payload = {'raw': rawPayload};
    }
    return DomainAuditEventOut(
      id: json['id'].toString(),
      entityType: json['entity_type']?.toString() ?? '',
      entityId: json['entity_id']?.toString() ?? '',
      action: json['action']?.toString() ?? payload['action']?.toString() ?? '',
      actorUserId: json['actor_user_id']?.toString(),
      actorEmail: json['actor_email']?.toString(),
      payload: payload,
      isBackfilled: json['is_backfilled'] == true,
      backfillReason: json['backfill_reason']?.toString(),
      deviceRecordedAt:
          json['device_recorded_at'] != null
              ? DateTime.tryParse(json['device_recorded_at'].toString())
              : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class DomainAuditEventPage {
  const DomainAuditEventPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<DomainAuditEventOut> items;
  final int total;
  final int limit;
  final int offset;

  factory DomainAuditEventPage.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    final items =
        raw is List
            ? raw
                .whereType<Map>()
                .map(
                  (e) => DomainAuditEventOut.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList(growable: false)
            : const <DomainAuditEventOut>[];
    return DomainAuditEventPage(
      items: items,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      limit: (json['limit'] as num?)?.toInt() ?? 50,
      offset: (json['offset'] as num?)?.toInt() ?? 0,
    );
  }
}
