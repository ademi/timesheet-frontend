// NDIS reportable incidents (`/v1/quality/incidents`) — distinct from OAIC NDB.

enum NdisIncidentCategory {
  death,
  seriousInjury,
  abuseNeglect,
  unlawfulContact,
  sexualMisconduct,
  unauthorisedRp,
  otherNonReportable;

  String get apiValue => switch (this) {
    NdisIncidentCategory.death => 'death',
    NdisIncidentCategory.seriousInjury => 'serious_injury',
    NdisIncidentCategory.abuseNeglect => 'abuse_neglect',
    NdisIncidentCategory.unlawfulContact => 'unlawful_contact',
    NdisIncidentCategory.sexualMisconduct => 'sexual_misconduct',
    NdisIncidentCategory.unauthorisedRp => 'unauthorised_rp',
    NdisIncidentCategory.otherNonReportable => 'other_non_reportable',
  };

  String get label => switch (this) {
    NdisIncidentCategory.death => 'Death',
    NdisIncidentCategory.seriousInjury => 'Serious injury',
    NdisIncidentCategory.abuseNeglect => 'Abuse / neglect',
    NdisIncidentCategory.unlawfulContact =>
      'Unlawful sexual / physical contact',
    NdisIncidentCategory.sexualMisconduct => 'Sexual misconduct',
    NdisIncidentCategory.unauthorisedRp => 'Unauthorised restrictive practice',
    NdisIncidentCategory.otherNonReportable => 'Other (non-reportable)',
  };

  static NdisIncidentCategory? tryParse(String? raw) {
    switch (raw) {
      case 'death':
        return NdisIncidentCategory.death;
      case 'serious_injury':
        return NdisIncidentCategory.seriousInjury;
      case 'abuse_neglect':
        return NdisIncidentCategory.abuseNeglect;
      case 'unlawful_contact':
        return NdisIncidentCategory.unlawfulContact;
      case 'sexual_misconduct':
        return NdisIncidentCategory.sexualMisconduct;
      case 'unauthorised_rp':
        return NdisIncidentCategory.unauthorisedRp;
      case 'other_non_reportable':
        return NdisIncidentCategory.otherNonReportable;
      default:
        return null;
    }
  }

  static const List<NdisIncidentCategory> all = NdisIncidentCategory.values;
}

enum NdisIncidentPriority {
  p1_24h,
  p2_5bd,
  nonReportable;

  String get apiValue => switch (this) {
    NdisIncidentPriority.p1_24h => 'p1_24h',
    NdisIncidentPriority.p2_5bd => 'p2_5bd',
    NdisIncidentPriority.nonReportable => 'non_reportable',
  };

  String get label => switch (this) {
    NdisIncidentPriority.p1_24h => 'P1 — 24 hours',
    NdisIncidentPriority.p2_5bd => 'P2 — 5 business days',
    NdisIncidentPriority.nonReportable => 'Non-reportable',
  };

  static NdisIncidentPriority? tryParse(String? raw) {
    switch (raw) {
      case 'p1_24h':
        return NdisIncidentPriority.p1_24h;
      case 'p2_5bd':
        return NdisIncidentPriority.p2_5bd;
      case 'non_reportable':
        return NdisIncidentPriority.nonReportable;
      default:
        return null;
    }
  }
}

/// Prefill for "create incident" deep-links (e.g. unauthorised restrictive
/// practice → category `unauthorised_rp`). Consumed once on page open.
class NdisIncidentPrefill {
  const NdisIncidentPrefill({
    required this.category,
    required this.title,
    required this.description,
    this.occurredAt,
    this.becameAwareAt,
    this.isReportable,
    this.participantIds = const [],
    this.visitId,
    this.sourceUseId,
  });

  final String category;
  final String title;
  final String description;
  final DateTime? occurredAt;
  final DateTime? becameAwareAt;
  final bool? isReportable;
  final List<String> participantIds;
  final String? visitId;

  /// Restrictive-practice use that triggered this incident (audit breadcrumb).
  final String? sourceUseId;
}

enum DeadlineChipUrgency { none, ok, approaching, overdue }

DeadlineChipUrgency deadlineUrgency(DateTime? deadlineAt) {
  if (deadlineAt == null) return DeadlineChipUrgency.none;
  final now = DateTime.now().toUtc();
  final d = deadlineAt.toUtc();
  if (!now.isBefore(d)) return DeadlineChipUrgency.overdue;
  final remaining = d.difference(now);
  if (remaining <= const Duration(hours: 6) ||
      remaining <= const Duration(days: 2)) {
    return DeadlineChipUrgency.approaching;
  }
  return DeadlineChipUrgency.ok;
}

String formatDeadlineCountdown(DateTime? deadlineAt) {
  if (deadlineAt == null) return 'No deadline';
  final now = DateTime.now().toUtc();
  final d = deadlineAt.toUtc();
  final diff = d.difference(now);
  if (diff.isNegative) {
    final overdue = now.difference(d);
    if (overdue.inDays >= 1) return 'Overdue ${overdue.inDays}d';
    if (overdue.inHours >= 1) return 'Overdue ${overdue.inHours}h';
    return 'Overdue ${overdue.inMinutes}m';
  }
  if (diff.inDays >= 1) return '${diff.inDays}d left';
  if (diff.inHours >= 1) return '${diff.inHours}h left';
  return '${diff.inMinutes}m left';
}

class NdisIncidentActionOut {
  const NdisIncidentActionOut({
    required this.id,
    required this.incidentId,
    required this.tenantId,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.ownerUserId,
    this.dueDate,
    this.completedAt,
    this.evidenceDocumentId,
  });

  final String id;
  final String incidentId;
  final String tenantId;
  final String description;
  final String? ownerUserId;
  final DateTime? dueDate;
  final String status;
  final DateTime? completedAt;
  final String? evidenceDocumentId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isOpen => status == 'open' || status == 'in_progress';
  bool get isDone => status == 'completed' || status == 'cancelled';

  factory NdisIncidentActionOut.fromJson(Map<String, dynamic> json) {
    return NdisIncidentActionOut(
      id: json['id'].toString(),
      incidentId: json['incident_id'].toString(),
      tenantId: json['tenant_id'].toString(),
      description: json['description']?.toString() ?? '',
      ownerUserId: json['owner_user_id']?.toString(),
      dueDate:
          json['due_date'] != null
              ? DateTime.tryParse(json['due_date'].toString())
              : null,
      status: json['status']?.toString() ?? 'open',
      completedAt:
          json['completed_at'] != null
              ? DateTime.tryParse(json['completed_at'].toString())
              : null,
      evidenceDocumentId: json['evidence_document_id']?.toString(),
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
    );
  }
}

class NdisIncidentOut {
  const NdisIncidentOut({
    required this.id,
    required this.tenantId,
    required this.title,
    required this.description,
    required this.category,
    required this.priority,
    required this.severity,
    required this.isReportable,
    required this.sirsReportable,
    required this.status,
    required this.becameAwareAt,
    required this.createdAt,
    required this.updatedAt,
    this.occurredAt,
    this.locationText,
    this.siteLabel,
    this.branchId,
    this.silHouseId,
    this.visitId,
    this.reportedByUserId,
    this.reportedByContractorId,
    this.deviceRecordedAt,
    this.deadlineAt,
    this.reportingStage,
    this.commissionReference,
    this.notifiedAt,
    this.investigationSummary,
    this.rootCause,
    this.closedAt,
    this.closedByUserId,
    this.participantIds = const [],
    this.workerIds = const [],
    this.actions = const [],
  });

  final String id;
  final String tenantId;
  final String title;
  final String description;
  final String category;
  final String priority;
  final String severity;
  final bool isReportable;
  final bool sirsReportable;
  final String status;
  final DateTime? occurredAt;
  final DateTime becameAwareAt;
  final String? locationText;
  final String? siteLabel;
  final String? branchId;
  final String? silHouseId;
  final String? visitId;
  final String? reportedByUserId;
  final String? reportedByContractorId;
  final DateTime? deviceRecordedAt;
  final DateTime? deadlineAt;
  final String? reportingStage;
  final String? commissionReference;
  final DateTime? notifiedAt;
  final String? investigationSummary;
  final String? rootCause;
  final DateTime? closedAt;
  final String? closedByUserId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<String> participantIds;
  final List<String> workerIds;
  final List<NdisIncidentActionOut> actions;

  bool get isClosed => status == 'closed';

  NdisIncidentCategory? get categoryEnum =>
      NdisIncidentCategory.tryParse(category);

  NdisIncidentPriority? get priorityEnum =>
      NdisIncidentPriority.tryParse(priority);

  DeadlineChipUrgency get deadlineUrgencyValue => deadlineUrgency(deadlineAt);

  List<NdisIncidentActionOut> get openActions =>
      actions.where((a) => a.isOpen).toList(growable: false);

  /// Local close-gate checklist (mirrors BE `409 open_followups_remaining`).
  List<String> get closeBlockers {
    if (isClosed) return const ['Already closed'];
    final blockers = <String>[];
    for (final a in openActions) {
      blockers.add('Corrective action still open: ${a.description}');
    }
    if (isReportable) {
      if (commissionReference == null || commissionReference!.trim().isEmpty) {
        blockers.add('Commission reference number is required');
      }
      if (notifiedAt == null) {
        blockers.add('Commission notified date is required');
      }
      if (rootCause == null || rootCause!.trim().isEmpty) {
        blockers.add('Root cause is required');
      }
    }
    return blockers;
  }

  bool get canClose => closeBlockers.isEmpty;

  factory NdisIncidentOut.fromJson(Map<String, dynamic> json) {
    final actionsRaw = json['actions'];
    final participantsRaw = json['participant_ids'];
    final workersRaw = json['worker_ids'];
    return NdisIncidentOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      priority: json['priority']?.toString() ?? '',
      severity: json['severity']?.toString() ?? 'medium',
      isReportable: json['is_reportable'] as bool? ?? false,
      sirsReportable: json['sirs_reportable'] as bool? ?? false,
      status: json['status']?.toString() ?? 'open',
      occurredAt:
          json['occurred_at'] != null
              ? DateTime.tryParse(json['occurred_at'].toString())
              : null,
      becameAwareAt: DateTime.parse(json['became_aware_at'].toString()),
      locationText: json['location_text']?.toString(),
      siteLabel: json['site_label']?.toString(),
      branchId: json['branch_id']?.toString(),
      silHouseId: json['sil_house_id']?.toString(),
      visitId: json['visit_id']?.toString(),
      reportedByUserId: json['reported_by_user_id']?.toString(),
      reportedByContractorId: json['reported_by_contractor_id']?.toString(),
      deviceRecordedAt:
          json['device_recorded_at'] != null
              ? DateTime.tryParse(json['device_recorded_at'].toString())
              : null,
      deadlineAt:
          json['deadline_at'] != null
              ? DateTime.tryParse(json['deadline_at'].toString())
              : null,
      reportingStage: json['reporting_stage']?.toString(),
      commissionReference: json['commission_reference']?.toString(),
      notifiedAt:
          json['notified_at'] != null
              ? DateTime.tryParse(json['notified_at'].toString())
              : null,
      investigationSummary: json['investigation_summary']?.toString(),
      rootCause: json['root_cause']?.toString(),
      closedAt:
          json['closed_at'] != null
              ? DateTime.tryParse(json['closed_at'].toString())
              : null,
      closedByUserId: json['closed_by_user_id']?.toString(),
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
      participantIds:
          participantsRaw is List
              ? participantsRaw.map((e) => e.toString()).toList(growable: false)
              : const [],
      workerIds:
          workersRaw is List
              ? workersRaw.map((e) => e.toString()).toList(growable: false)
              : const [],
      actions:
          actionsRaw is List
              ? actionsRaw
                  .whereType<Map>()
                  .map(
                    (e) => NdisIncidentActionOut.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList(growable: false)
              : const [],
    );
  }
}

class NdisIncidentTrendsOut {
  const NdisIncidentTrendsOut({
    required this.byMonth,
    required this.byCategory,
    required this.bySeverity,
    required this.bySite,
    required this.total,
    this.dateFrom,
    this.dateTo,
    this.buckets = const [],
  });

  final DateTime? dateFrom;
  final DateTime? dateTo;
  final Map<String, int> byMonth;
  final Map<String, int> byCategory;
  final Map<String, int> bySeverity;
  final Map<String, int> bySite;
  final List<Map<String, dynamic>> buckets;
  final int total;

  factory NdisIncidentTrendsOut.fromJson(Map<String, dynamic> json) {
    Map<String, int> asIntMap(dynamic raw) {
      if (raw is! Map) return const {};
      return raw.map(
        (k, v) => MapEntry(
          k.toString(),
          (v is num) ? v.toInt() : int.tryParse('$v') ?? 0,
        ),
      );
    }

    final bucketsRaw = json['buckets'];
    return NdisIncidentTrendsOut(
      dateFrom:
          json['date_from'] != null
              ? DateTime.tryParse(json['date_from'].toString())
              : null,
      dateTo:
          json['date_to'] != null
              ? DateTime.tryParse(json['date_to'].toString())
              : null,
      byMonth: asIntMap(json['by_month']),
      byCategory: asIntMap(json['by_category']),
      bySeverity: asIntMap(json['by_severity']),
      bySite: asIntMap(json['by_site']),
      buckets:
          bucketsRaw is List
              ? bucketsRaw
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList(growable: false)
              : const [],
      total:
          (json['total'] is num)
              ? (json['total'] as num).toInt()
              : int.tryParse('${json['total']}') ?? 0,
    );
  }
}
