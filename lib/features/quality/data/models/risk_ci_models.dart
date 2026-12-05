// Org risk, continuous improvement, and internal audits (`/v1/quality/risks|ci-actions|internal-audits`).

class OrgRiskOut {
  const OrgRiskOut({
    required this.id,
    required this.tenantId,
    required this.category,
    required this.title,
    required this.description,
    required this.likelihood,
    required this.consequence,
    required this.riskRating,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.controls,
    this.treatmentPlan,
    this.ownerUserId,
    this.reviewDueDate,
    this.lastReviewedAt,
  });

  final String id;
  final String tenantId;
  final String category;
  final String title;
  final String description;
  final int likelihood;
  final int consequence;
  final int riskRating;
  final String? controls;
  final String? treatmentPlan;
  final String? ownerUserId;
  final DateTime? reviewDueDate;
  final DateTime? lastReviewedAt;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isReviewOverdue {
    if (reviewDueDate == null) return false;
    if (status == 'closed' || status == 'accepted') return false;
    final due = DateTime(
      reviewDueDate!.year,
      reviewDueDate!.month,
      reviewDueDate!.day,
    );
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    return due.isBefore(todayDate);
  }

  String get matrixLabel => '$likelihood×$consequence → $riskRating';

  factory OrgRiskOut.fromJson(Map<String, dynamic> json) {
    return OrgRiskOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      category: json['category']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      likelihood:
          (json['likelihood'] is num)
              ? (json['likelihood'] as num).toInt()
              : int.tryParse('${json['likelihood']}') ?? 1,
      consequence:
          (json['consequence'] is num)
              ? (json['consequence'] as num).toInt()
              : int.tryParse('${json['consequence']}') ?? 1,
      riskRating:
          (json['risk_rating'] is num)
              ? (json['risk_rating'] as num).toInt()
              : int.tryParse('${json['risk_rating']}') ?? 1,
      controls: json['controls']?.toString(),
      treatmentPlan: json['treatment_plan']?.toString(),
      ownerUserId: json['owner_user_id']?.toString(),
      reviewDueDate:
          json['review_due_date'] != null
              ? DateTime.tryParse(json['review_due_date'].toString())
              : null,
      lastReviewedAt:
          json['last_reviewed_at'] != null
              ? DateTime.tryParse(json['last_reviewed_at'].toString())
              : null,
      status: json['status']?.toString() ?? 'open',
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
    );
  }
}

class CiActionOut {
  const CiActionOut({
    required this.id,
    required this.tenantId,
    required this.sourceType,
    required this.title,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.sourceId,
    this.ownerUserId,
    this.dueDate,
    this.closedAt,
    this.closureEvidence,
    this.evidenceDocumentId,
  });

  final String id;
  final String tenantId;
  final String sourceType;
  final String? sourceId;
  final String title;
  final String description;
  final String? ownerUserId;
  final DateTime? dueDate;
  final DateTime? closedAt;
  final String? closureEvidence;
  final String? evidenceDocumentId;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isOverdue {
    if (dueDate == null) return false;
    if (status == 'closed' || status == 'cancelled') return false;
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    return due.isBefore(todayDate);
  }

  String get sourceLabel {
    switch (sourceType) {
      case 'ndis_incident':
        return 'NDIS incident';
      case 'complaint':
        return 'Complaint';
      case 'internal_audit':
        return 'Internal audit';
      case 'external_cap':
        return 'External CAP';
      case 'feedback':
        return 'Feedback';
      case 'manual':
        return 'Manual';
      default:
        return sourceType;
    }
  }

  factory CiActionOut.fromJson(Map<String, dynamic> json) {
    return CiActionOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      sourceType: json['source_type']?.toString() ?? 'manual',
      sourceId: json['source_id']?.toString(),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      ownerUserId: json['owner_user_id']?.toString(),
      dueDate:
          json['due_date'] != null
              ? DateTime.tryParse(json['due_date'].toString())
              : null,
      closedAt:
          json['closed_at'] != null
              ? DateTime.tryParse(json['closed_at'].toString())
              : null,
      closureEvidence: json['closure_evidence']?.toString(),
      evidenceDocumentId: json['evidence_document_id']?.toString(),
      status: json['status']?.toString() ?? 'open',
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
    );
  }
}

class InternalAuditOut {
  const InternalAuditOut({
    required this.id,
    required this.tenantId,
    required this.title,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.standardScope,
    this.scheduledDate,
    this.completedDate,
    this.auditorName,
    this.findingsSummary,
  });

  final String id;
  final String tenantId;
  final String title;
  final String? standardScope;
  final DateTime? scheduledDate;
  final DateTime? completedDate;
  final String? auditorName;
  final String? findingsSummary;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory InternalAuditOut.fromJson(Map<String, dynamic> json) {
    return InternalAuditOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      title: json['title']?.toString() ?? '',
      standardScope: json['standard_scope']?.toString(),
      scheduledDate:
          json['scheduled_date'] != null
              ? DateTime.tryParse(json['scheduled_date'].toString())
              : null,
      completedDate:
          json['completed_date'] != null
              ? DateTime.tryParse(json['completed_date'].toString())
              : null,
      auditorName: json['auditor_name']?.toString(),
      findingsSummary: json['findings_summary']?.toString(),
      status: json['status']?.toString() ?? 'planned',
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
    );
  }
}
