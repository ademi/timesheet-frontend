// Revision history for progress notes and support plans (BE-1).

class FormSubmissionRevisionOut {
  const FormSubmissionRevisionOut({
    required this.revisionNo,
    required this.changeKind,
    this.payloadJson = const {},
    this.submittedByUserId,
    this.isBackfilled = false,
    this.backfillReason,
    this.deviceRecordedAt,
    this.validFrom,
    this.validTo,
    this.changedByUserId,
    this.amendedAfterBilling = false,
    this.amendmentReason,
  });

  final int revisionNo;
  final String changeKind; // update | delete
  final Map<String, dynamic> payloadJson;
  final String? submittedByUserId;
  final bool isBackfilled;
  final String? backfillReason;
  final DateTime? deviceRecordedAt;
  final DateTime? validFrom;
  final DateTime? validTo;
  final String? changedByUserId;
  final bool amendedAfterBilling;
  final String? amendmentReason;

  factory FormSubmissionRevisionOut.fromJson(Map<String, dynamic> json) {
    final payload = json['payload_json'];
    return FormSubmissionRevisionOut(
      revisionNo: (json['revision_no'] as num?)?.toInt() ?? 0,
      changeKind: json['change_kind']?.toString() ?? 'update',
      payloadJson:
          payload is Map ? Map<String, dynamic>.from(payload) : const {},
      submittedByUserId: json['submitted_by_user_id']?.toString(),
      isBackfilled: json['is_backfilled'] == true,
      backfillReason: json['backfill_reason']?.toString(),
      deviceRecordedAt:
          json['device_recorded_at'] != null
              ? DateTime.tryParse(json['device_recorded_at'].toString())
              : null,
      validFrom:
          json['valid_from'] != null
              ? DateTime.tryParse(json['valid_from'].toString())
              : null,
      validTo:
          json['valid_to'] != null
              ? DateTime.tryParse(json['valid_to'].toString())
              : null,
      changedByUserId: json['changed_by_user_id']?.toString(),
      amendedAfterBilling: json['amended_after_billing'] == true,
      amendmentReason: json['amendment_reason']?.toString(),
    );
  }
}

class FormSubmissionRevisionsOut {
  const FormSubmissionRevisionsOut({
    required this.visitId,
    required this.formTemplateId,
    this.current,
    this.revisions = const [],
  });

  final String visitId;
  final String formTemplateId;
  final Map<String, dynamic>? current;
  final List<FormSubmissionRevisionOut> revisions;

  factory FormSubmissionRevisionsOut.fromJson(Map<String, dynamic> json) {
    final current = json['current'];
    final revs = json['revisions'];
    return FormSubmissionRevisionsOut(
      visitId: json['visit_id']?.toString() ?? '',
      formTemplateId: json['form_template_id']?.toString() ?? '',
      current: current is Map ? Map<String, dynamic>.from(current) : null,
      revisions:
          revs is List
              ? revs
                  .whereType<Map>()
                  .map(
                    (e) => FormSubmissionRevisionOut.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const [],
    );
  }
}

class SupportPlanRevisionOut {
  const SupportPlanRevisionOut({
    required this.revisionNo,
    required this.changeKind,
    this.status,
    this.nextReviewAt,
    this.body,
    this.validFrom,
    this.validTo,
    this.changedByUserId,
  });

  final int revisionNo;
  final String changeKind;
  final String? status;
  final DateTime? nextReviewAt;
  final Map<String, dynamic>? body;
  final DateTime? validFrom;
  final DateTime? validTo;
  final String? changedByUserId;

  factory SupportPlanRevisionOut.fromJson(Map<String, dynamic> json) {
    final body = json['body'];
    return SupportPlanRevisionOut(
      revisionNo: (json['revision_no'] as num?)?.toInt() ?? 0,
      changeKind: json['change_kind']?.toString() ?? 'update',
      status: json['status']?.toString(),
      nextReviewAt:
          json['next_review_at'] != null
              ? DateTime.tryParse(json['next_review_at'].toString())
              : null,
      body: body is Map ? Map<String, dynamic>.from(body) : null,
      validFrom:
          json['valid_from'] != null
              ? DateTime.tryParse(json['valid_from'].toString())
              : null,
      validTo:
          json['valid_to'] != null
              ? DateTime.tryParse(json['valid_to'].toString())
              : null,
      changedByUserId: json['changed_by_user_id']?.toString(),
    );
  }
}

class SupportPlanRevisionsOut {
  const SupportPlanRevisionsOut({
    required this.planId,
    required this.clientId,
    this.currentStatus,
    this.currentUpdatedAt,
    this.revisions = const [],
  });

  final String planId;
  final String clientId;
  final String? currentStatus;
  final DateTime? currentUpdatedAt;
  final List<SupportPlanRevisionOut> revisions;

  factory SupportPlanRevisionsOut.fromJson(Map<String, dynamic> json) {
    final revs = json['revisions'];
    return SupportPlanRevisionsOut(
      planId: json['plan_id']?.toString() ?? '',
      clientId: json['client_id']?.toString() ?? '',
      currentStatus: json['current_status']?.toString(),
      currentUpdatedAt:
          json['current_updated_at'] != null
              ? DateTime.tryParse(json['current_updated_at'].toString())
              : null,
      revisions:
          revs is List
              ? revs
                  .whereType<Map>()
                  .map(
                    (e) => SupportPlanRevisionOut.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const [],
    );
  }
}
