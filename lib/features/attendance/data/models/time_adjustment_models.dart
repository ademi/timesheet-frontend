// Timesheet adjustment history (`GET /v1/attendance/adjustments`).

class TimeAdjustmentOut {
  const TimeAdjustmentOut({
    required this.id,
    required this.timeEntryId,
    required this.action,
    required this.createdAt,
    this.visitId,
    this.contractorId,
    this.clientId,
    this.adminUserId,
    this.reason,
    this.oldClockInAt,
    this.oldClockOutAt,
    this.newClockInAt,
    this.newClockOutAt,
    this.amendedAfterBilling = false,
    this.amendmentReason,
  });

  final String id;
  final String timeEntryId;
  final String? visitId;
  final String? contractorId;
  final String? clientId;
  final String? adminUserId;
  final String action;
  final String? reason;
  final DateTime? oldClockInAt;
  final DateTime? oldClockOutAt;
  final DateTime? newClockInAt;
  final DateTime? newClockOutAt;
  final bool amendedAfterBilling;
  final String? amendmentReason;
  final DateTime createdAt;

  factory TimeAdjustmentOut.fromJson(Map<String, dynamic> json) {
    DateTime? parseDt(Object? raw) =>
        raw == null ? null : DateTime.tryParse(raw.toString());

    return TimeAdjustmentOut(
      id: json['id'].toString(),
      timeEntryId: json['time_entry_id'].toString(),
      visitId: json['visit_id']?.toString(),
      contractorId: json['contractor_id']?.toString(),
      clientId: json['client_id']?.toString(),
      adminUserId: json['admin_user_id']?.toString(),
      action: json['action']?.toString() ?? '',
      reason: json['reason']?.toString(),
      oldClockInAt: parseDt(json['old_clock_in_at']),
      oldClockOutAt: parseDt(json['old_clock_out_at']),
      newClockInAt: parseDt(json['new_clock_in_at']),
      newClockOutAt: parseDt(json['new_clock_out_at']),
      amendedAfterBilling: json['amended_after_billing'] == true,
      amendmentReason: json['amendment_reason']?.toString(),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class TimeAdjustmentPage {
  const TimeAdjustmentPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<TimeAdjustmentOut> items;
  final int total;
  final int limit;
  final int offset;

  factory TimeAdjustmentPage.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    final items = raw is List
        ? raw
            .whereType<Map>()
            .map((e) => TimeAdjustmentOut.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false)
        : const <TimeAdjustmentOut>[];
    return TimeAdjustmentPage(
      items: items,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      limit: (json['limit'] as num?)?.toInt() ?? 50,
      offset: (json['offset'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminEditEntryRequest {
  const AdminEditEntryRequest({
    required this.timeEntryId,
    required this.reason,
    this.clockInAt,
    this.clockOutAt,
    this.amendmentReason,
  });

  final String timeEntryId;
  final DateTime? clockInAt;
  final DateTime? clockOutAt;
  final String reason;
  final String? amendmentReason;

  Map<String, dynamic> toJson() => {
        'time_entry_id': timeEntryId,
        'action': 'admin_edit_entry',
        'reason': reason,
        if (clockInAt != null) 'clock_in_at': clockInAt!.toUtc().toIso8601String(),
        if (clockOutAt != null)
          'clock_out_at': clockOutAt!.toUtc().toIso8601String(),
        if (amendmentReason != null && amendmentReason!.trim().isNotEmpty)
          'amendment_reason': amendmentReason!.trim(),
      };
}
