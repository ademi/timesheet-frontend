/// Visits DTOs (design §6.8 / wiring guide §9).

import 'package:rostiq/features/quality/data/models/eligibility_as_of_models.dart';
import 'package:rostiq/shared/utils/select_option.dart';

/// Attached job form-catalog row (`GET /v1/jobs/{id}/form-catalog`).
class JobFormCatalogItem {
  const JobFormCatalogItem({
    required this.formTemplateId,
    required this.name,
    required this.isActive,
    this.clientId,
  });

  final String formTemplateId;
  final String name;
  final bool isActive;
  final String? clientId;

  factory JobFormCatalogItem.fromJson(Map<String, dynamic> json) {
    return JobFormCatalogItem(
      formTemplateId: json['form_template_id'].toString(),
      name: json['name'] as String? ?? 'Form',
      isActive: json['is_active'] as bool? ?? true,
      clientId: json['client_id']?.toString(),
    );
  }
}

class VisitTaskOut {
  const VisitTaskOut({
    required this.id,
    required this.visitId,
    required this.title,
    required this.sortOrder,
    required this.isDone,
    this.doneAt,
    this.tenantId,
    this.supportItemCode,
    this.billableMinutes,
  });

  final String id;
  final String? tenantId;
  final String visitId;
  final String title;
  final int sortOrder;
  final bool isDone;
  final DateTime? doneAt;
  final String? supportItemCode;
  final int? billableMinutes;

  factory VisitTaskOut.fromJson(Map<String, dynamic> json) {
    return VisitTaskOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id']?.toString(),
      visitId: json['visit_id'].toString(),
      title: json['title'] as String? ?? '',
      sortOrder: json['sort_order'] as int? ?? 0,
      isDone: json['is_done'] as bool? ?? false,
      doneAt:
          json['done_at'] != null
              ? DateTime.tryParse(json['done_at'].toString())
              : null,
      supportItemCode: json['support_item_code'] as String?,
      billableMinutes: json['billable_minutes'] as int?,
    );
  }

  VisitTaskOut copyWith({
    bool? isDone,
    DateTime? doneAt,
    String? supportItemCode,
    int? billableMinutes,
  }) {
    return VisitTaskOut(
      id: id,
      tenantId: tenantId,
      visitId: visitId,
      title: title,
      sortOrder: sortOrder,
      isDone: isDone ?? this.isDone,
      doneAt: doneAt ?? this.doneAt,
      supportItemCode: supportItemCode ?? this.supportItemCode,
      billableMinutes: billableMinutes ?? this.billableMinutes,
    );
  }
}

class VisitFormRequirement {
  const VisitFormRequirement({
    required this.formTemplateId,
    this.isRequired = true,
    this.name,
    this.schemaJson = const {},
  });

  final String formTemplateId;
  final bool isRequired;
  final String? name;
  final Map<String, dynamic> schemaJson;

  List<VisitFormFieldSchema> get fields {
    final raw = schemaJson['fields'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => VisitFormFieldSchema.fromJson(Map<String, dynamic>.from(e)))
        .where((f) => f.id.isNotEmpty)
        .toList(growable: false);
  }

  factory VisitFormRequirement.fromJson(Map<String, dynamic> json) {
    final schema = json['schema_json'];
    return VisitFormRequirement(
      formTemplateId: (json['form_template_id'] ?? json['id']).toString(),
      isRequired: json['is_required'] as bool? ?? true,
      name: json['name'] as String? ?? json['form_template_name'] as String?,
      schemaJson:
          schema is Map
              ? Map<String, dynamic>.from(schema)
              : const <String, dynamic>{},
    );
  }
}

typedef VisitFormSelectOption = SelectOptionEntry;

class VisitFormFieldSchema {
  const VisitFormFieldSchema({
    required this.id,
    required this.type,
    required this.label,
    required this.required,
    this.options = const [],
    this.optionEntries = const [],
    this.section,
    this.accept = const [],
  });

  final String id;
  final String type;
  final String label;
  final bool required;

  /// Wire values for dropdowns (stable codes when API sends `{value, label}`).
  final List<String> options;
  final List<VisitFormSelectOption> optionEntries;
  final String? section;
  final List<String> accept;

  factory VisitFormFieldSchema.fromJson(Map<String, dynamic> json) {
    final acceptRaw = json['accept'];
    final entries = parseSelectOptionList(json['options']);
    return VisitFormFieldSchema(
      id: (json['id'] ?? json['key'] ?? '').toString(),
      type: json['type'] as String? ?? 'text',
      label: json['label'] as String? ?? '',
      required: json['required'] as bool? ?? false,
      options: entries.map((e) => e.value).toList(growable: false),
      optionEntries: entries,
      section: json['section']?.toString(),
      accept:
          acceptRaw is List
              ? acceptRaw
                  .map((e) => e.toString())
                  .where((s) => s.isNotEmpty)
                  .toList()
              : const <String>[],
    );
  }
}

class VisitFormSubmissionOut {
  const VisitFormSubmissionOut({
    required this.id,
    required this.formTemplateId,
    this.payloadJson = const {},
    this.createdAt,
    this.updatedAt,
    this.isBackfilled = false,
    this.backfillReason,
    this.deviceRecordedAt,
    this.authorName,
    this.authorRole,
    this.isLateEntry = false,
    this.lateEntryMinutes,
    this.linkedGoalIds = const <String>[],
  });

  final String id;
  final String formTemplateId;
  final Map<String, dynamic> payloadJson;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isBackfilled;
  final String? backfillReason;
  final DateTime? deviceRecordedAt;
  final String? authorName;
  final String? authorRole;
  final bool isLateEntry;
  final int? lateEntryMinutes;

  /// Support plan goal ids linked to this progress note (G12).
  final List<String> linkedGoalIds;

  factory VisitFormSubmissionOut.fromJson(Map<String, dynamic> json) {
    final payload = json['payload_json'];
    final goalsRaw = json['linked_goal_ids'];
    return VisitFormSubmissionOut(
      id: json['id'].toString(),
      formTemplateId: json['form_template_id'].toString(),
      payloadJson:
          payload is Map ? Map<String, dynamic>.from(payload) : const {},
      createdAt:
          json['created_at'] != null
              ? DateTime.tryParse(json['created_at'].toString())
              : null,
      updatedAt:
          json['updated_at'] != null
              ? DateTime.tryParse(json['updated_at'].toString())
              : null,
      isBackfilled: json['is_backfilled'] == true,
      backfillReason: json['backfill_reason']?.toString(),
      deviceRecordedAt: json['device_recorded_at'] != null
          ? DateTime.tryParse(json['device_recorded_at'].toString())
          : null,
      authorName: json['author_name']?.toString(),
      authorRole: json['author_role']?.toString(),
      isLateEntry: json['is_late_entry'] == true,
      lateEntryMinutes: (json['late_entry_minutes'] as num?)?.toInt(),
      linkedGoalIds: goalsRaw is List
          ? goalsRaw
              .map((e) => e.toString())
              .where((s) => s.isNotEmpty)
              .toList()
          : const <String>[],
    );
  }
}

class VisitOut {
  const VisitOut({
    required this.id,
    required this.tenantId,
    required this.jobId,
    required this.contractorId,
    required this.scheduledStart,
    required this.scheduledEnd,
    required this.status,
    required this.source,
    required this.geofenceRadiusM,
    required this.geofenceMode,
    required this.paymentStatus,
    required this.createdAt,
    required this.updatedAt,
    this.invoiceStatus = 'pending',
    this.recurrenceRuleId,
    this.latitude,
    this.longitude,
    this.completedAt,
    this.clockInAt,
    this.clockOutAt,
    this.jobTitle,
    this.tenantName,
    this.contractorName,
    this.locationLabel,
    this.tasks = const [],
    this.formRequirements = const [],
    this.formSubmissions = const [],
    this.engagementId,
    this.shiftId,
    this.shiftKind = 'standard',
    this.supportItemCode,
    this.supportItemName,
    this.priceTierOverride,
    this.tripKms,
    this.tripKmsTravelClaimId,
    this.credentialValidityOnDate,
  });

  final String id;
  final String tenantId;
  final String jobId;
  final String contractorId;
  final String? engagementId;
  final String? shiftId;
  final String shiftKind;
  final DateTime scheduledStart;
  final DateTime scheduledEnd;
  final String status; // scheduled | checked_in | completed | cancelled
  final String source;
  final String? recurrenceRuleId;
  final double? latitude;
  final double? longitude;
  final int geofenceRadiusM;
  final String geofenceMode;
  final String paymentStatus;
  final String invoiceStatus;
  final DateTime? completedAt;
  final DateTime? clockInAt;
  final DateTime? clockOutAt;
  final String? jobTitle;
  final String? tenantName;
  final String? contractorName;
  final String? locationLabel;
  final String? supportItemCode;
  final String? supportItemName;
  final String? priceTierOverride;
  final double? tripKms;
  final String? tripKmsTravelClaimId;
  final List<VisitTaskOut> tasks;
  final List<VisitFormRequirement> formRequirements;
  final List<VisitFormSubmissionOut> formSubmissions;
  final CredentialValidityOnDateOut? credentialValidityOnDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isScheduled => status == 'scheduled';
  bool get isCheckedIn => status == 'checked_in';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';
  bool get isInvoiceExported => invoiceStatus == 'exported';
  bool get isBilledOrExported =>
      paymentStatus == 'paid' || isInvoiceExported;

  bool get geofenceEnforced =>
      geofenceMode == 'enforced' || geofenceMode == 'enforce';

  factory VisitOut.fromJson(Map<String, dynamic> json) {
    List<T> mapList<T>(Object? raw, T Function(Map<String, dynamic>) map) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => map(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    }

    return VisitOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      jobId: json['job_id'].toString(),
      contractorId: json['contractor_id'].toString(),
      engagementId: json['engagement_id']?.toString(),
      shiftId: json['shift_id']?.toString(),
      shiftKind: json['shift_kind'] as String? ?? 'standard',
      scheduledStart: DateTime.parse(json['scheduled_start'] as String),
      scheduledEnd: DateTime.parse(json['scheduled_end'] as String),
      status: json['status'] as String? ?? 'scheduled',
      source: json['source'] as String? ?? 'manual',
      recurrenceRuleId: json['recurrence_rule_id']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      geofenceRadiusM: json['geofence_radius_m'] as int? ?? 100,
      geofenceMode: json['geofence_mode'] as String? ?? 'informational',
      paymentStatus: json['payment_status'] as String? ?? 'unpaid',
      invoiceStatus: json['invoice_status'] as String? ?? 'pending',
      completedAt:
          json['completed_at'] != null
              ? DateTime.tryParse(json['completed_at'].toString())
              : null,
      clockInAt:
          json['clock_in_at'] != null
              ? DateTime.tryParse(json['clock_in_at'].toString())
              : null,
      clockOutAt:
          json['clock_out_at'] != null
              ? DateTime.tryParse(json['clock_out_at'].toString())
              : null,
      jobTitle: json['job_title'] as String?,
      tenantName: json['tenant_name'] as String?,
      contractorName: json['contractor_name'] as String?,
      locationLabel: json['location_label'] as String?,
      supportItemCode: json['support_item_code'] as String?,
      supportItemName: json['support_item_name'] as String?,
      priceTierOverride: json['price_tier_override'] as String?,
      tripKms: (json['trip_kms'] as num?)?.toDouble(),
      tripKmsTravelClaimId: json['trip_kms_travel_claim_id']?.toString(),
      tasks: mapList(json['tasks'], VisitTaskOut.fromJson),
      formRequirements: mapList(
        json['form_requirements'] ?? json['required_forms'],
        VisitFormRequirement.fromJson,
      ),
      formSubmissions: mapList(
        json['form_submissions'],
        VisitFormSubmissionOut.fromJson,
      ),
      credentialValidityOnDate: json['credential_validity_on_date'] is Map
          ? CredentialValidityOnDateOut.fromJson(
              Map<String, dynamic>.from(
                json['credential_validity_on_date'] as Map,
              ),
            )
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  VisitOut copyWith({
    String? status,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? clockInAt,
    DateTime? clockOutAt,
    List<VisitTaskOut>? tasks,
    List<VisitFormRequirement>? formRequirements,
    List<VisitFormSubmissionOut>? formSubmissions,
    DateTime? scheduledStart,
    DateTime? scheduledEnd,
    CredentialValidityOnDateOut? credentialValidityOnDate,
  }) {
    return VisitOut(
      id: id,
      tenantId: tenantId,
      jobId: jobId,
      contractorId: contractorId,
      engagementId: engagementId,
      shiftId: shiftId,
      shiftKind: shiftKind,
      scheduledStart: scheduledStart ?? this.scheduledStart,
      scheduledEnd: scheduledEnd ?? this.scheduledEnd,
      status: status ?? this.status,
      source: source,
      recurrenceRuleId: recurrenceRuleId,
      latitude: latitude,
      longitude: longitude,
      geofenceRadiusM: geofenceRadiusM,
      geofenceMode: geofenceMode,
      paymentStatus: paymentStatus,
      invoiceStatus: invoiceStatus,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
      clockInAt: clockInAt ?? this.clockInAt,
      clockOutAt: clockOutAt ?? this.clockOutAt,
      jobTitle: jobTitle,
      tenantName: tenantName,
      contractorName: contractorName,
      locationLabel: locationLabel,
      supportItemCode: supportItemCode,
      supportItemName: supportItemName,
      priceTierOverride: priceTierOverride,
      tripKms: tripKms,
      tripKmsTravelClaimId: tripKmsTravelClaimId,
      tasks: tasks ?? this.tasks,
      formRequirements: formRequirements ?? this.formRequirements,
      formSubmissions: formSubmissions ?? this.formSubmissions,
      credentialValidityOnDate:
          credentialValidityOnDate ?? this.credentialValidityOnDate,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class VisitGpsBody {
  const VisitGpsBody({
    this.lat,
    this.lng,
    this.accuracyM,
    this.clientEventId,
    this.tapTime,
    this.locationStatus = 'captured',
    this.locationFailReason,
    this.deviceOffline = false,
    this.lateReasonCode,
  });

  final double? lat;
  final double? lng;
  final double? accuracyM;
  final String? clientEventId;
  final DateTime? tapTime;
  final String locationStatus;
  final String? locationFailReason;
  final bool deviceOffline;
  final String? lateReasonCode;

  Map<String, dynamic> toJson() => {
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
    if (accuracyM != null) 'accuracy_m': accuracyM,
    if (clientEventId != null) 'client_event_id': clientEventId,
    if (tapTime != null) 'tap_time': tapTime!.toUtc().toIso8601String(),
    'location_status': locationStatus,
    if (locationFailReason != null)
      'location_fail_reason': locationFailReason,
    if (deviceOffline) 'device_offline': deviceOffline,
    if (lateReasonCode != null && lateReasonCode!.isNotEmpty)
      'late_reason_code': lateReasonCode,
  };
}

/// A19 late check-in reason codes (must match BE allowlist).
const lateCheckInReasonCodes = <String>[
  'traffic',
  'client_delay',
  'prior_visit_overrun',
  'equipment_issue',
  'other',
];

const lateCheckInReasonLabels = <String, String>{
  'traffic': 'Traffic / travel delay',
  'client_delay': 'Participant was not ready',
  'prior_visit_overrun': 'Previous visit ran over',
  'equipment_issue': 'Equipment / admin issue',
  'other': 'Other',
};

/// Grace after scheduled start before punch is considered late (matches BE).
const lateCheckInGrace = Duration(minutes: 5);

bool isLateCheckIn({
  required DateTime scheduledStart,
  required DateTime tapTime,
  Duration grace = lateCheckInGrace,
}) =>
    tapTime.toUtc().isAfter(scheduledStart.toUtc().add(grace));

class VisitCheckInOut {
  const VisitCheckInOut({
    required this.visitId,
    required this.status,
    this.timeEntryId,
  });

  final String visitId;
  final String status;
  final String? timeEntryId;

  factory VisitCheckInOut.fromJson(Map<String, dynamic> json) {
    return VisitCheckInOut(
      visitId: json['visit_id'].toString(),
      status: json['status'] as String? ?? 'checked_in',
      timeEntryId: json['time_entry_id']?.toString(),
    );
  }
}

class VisitCompleteOut {
  const VisitCompleteOut({
    required this.visitId,
    required this.status,
    this.completedAt,
  });

  final String visitId;
  final String status;
  final DateTime? completedAt;

  factory VisitCompleteOut.fromJson(Map<String, dynamic> json) {
    return VisitCompleteOut(
      visitId: json['visit_id'].toString(),
      status: json['status'] as String? ?? 'completed',
      completedAt:
          json['completed_at'] != null
              ? DateTime.tryParse(json['completed_at'].toString())
              : null,
    );
  }
}

class VisitFormSubmitRequest {
  const VisitFormSubmitRequest({
    required this.formTemplateId,
    required this.payloadJson,
    this.clientEventId,
    this.deviceRecordedAt,
    this.backfillReason,
    this.amendmentReason,
    this.linkedGoalIds = const <String>[],
  });

  final String formTemplateId;
  final Map<String, dynamic> payloadJson;
  final String? clientEventId;
  final DateTime? deviceRecordedAt;
  final String? backfillReason;
  final String? amendmentReason;
  final List<String> linkedGoalIds;

  Map<String, dynamic> toJson() => {
    'form_template_id': formTemplateId,
    'payload_json': payloadJson,
    if (clientEventId != null && clientEventId!.isNotEmpty)
      'client_event_id': clientEventId,
    if (deviceRecordedAt != null)
      'device_recorded_at': deviceRecordedAt!.toUtc().toIso8601String(),
    if (backfillReason != null && backfillReason!.trim().isNotEmpty)
      'backfill_reason': backfillReason!.trim(),
    if (amendmentReason != null && amendmentReason!.trim().isNotEmpty)
      'amendment_reason': amendmentReason!.trim(),
    if (linkedGoalIds.isNotEmpty) 'linked_goal_ids': linkedGoalIds,
  };
}

class AdminRecordVisitRequest {
  const AdminRecordVisitRequest({
    required this.visitId,
    required this.clockInAt,
    required this.clockOutAt,
    required this.reason,
  });

  final String visitId;
  final DateTime clockInAt;
  final DateTime clockOutAt;
  final String reason;

  Map<String, dynamic> toJson() => {
    'visit_id': visitId,
    'action': 'admin_record_visit',
    'clock_in_at': clockInAt.toUtc().toIso8601String(),
    'clock_out_at': clockOutAt.toUtc().toIso8601String(),
    'reason': reason,
  };
}

class AdminRecordVisitOut {
  const AdminRecordVisitOut({
    required this.adjustmentId,
    required this.timeEntryId,
    required this.visitId,
    required this.status,
    required this.visitStatus,
  });

  final String adjustmentId;
  final String timeEntryId;
  final String visitId;
  final String status;
  final String visitStatus;

  factory AdminRecordVisitOut.fromJson(Map<String, dynamic> json) {
    return AdminRecordVisitOut(
      adjustmentId: json['adjustment_id'].toString(),
      timeEntryId: json['time_entry_id'].toString(),
      visitId: json['visit_id'].toString(),
      status: json['status'] as String? ?? 'closed',
      visitStatus: json['visit_status'] as String? ?? '',
    );
  }
}
