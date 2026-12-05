// NDIS complaints register (`/v1/quality/complaints`) — distinct from product feedback.

class ComplaintOut {
  const ComplaintOut({
    required this.id,
    required this.tenantId,
    required this.isAnonymous,
    required this.isThirdParty,
    required this.category,
    required this.description,
    required this.receivedAt,
    required this.escalatedToCommission,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.submittedByUserId,
    this.submittedByContractorId,
    this.complainantName,
    this.complainantContact,
    this.clientId,
    this.contractorId,
    this.visitId,
    this.acknowledgedAt,
    this.resolvedAt,
    this.feedbackToComplainantAt,
    this.outcomeSummary,
    this.commissionRef,
  });

  final String id;
  final String tenantId;
  final String? submittedByUserId;
  final String? submittedByContractorId;
  final bool isAnonymous;
  final bool isThirdParty;
  final String? complainantName;
  final String? complainantContact;
  final String? clientId;
  final String? contractorId;
  final String? visitId;
  final String category;
  final String description;
  final DateTime receivedAt;
  final DateTime? acknowledgedAt;
  final DateTime? resolvedAt;
  final DateTime? feedbackToComplainantAt;
  final String? outcomeSummary;
  final bool escalatedToCommission;
  final String? commissionRef;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get statusLabel {
    switch (status) {
      case 'received':
        return 'Received';
      case 'acknowledged':
        return 'Acknowledged';
      case 'investigating':
        return 'Investigating';
      case 'resolved':
        return 'Resolved';
      case 'closed':
        return 'Closed';
      case 'withdrawn':
        return 'Withdrawn';
      default:
        return status;
    }
  }

  factory ComplaintOut.fromJson(Map<String, dynamic> json) {
    return ComplaintOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      submittedByUserId: json['submitted_by_user_id']?.toString(),
      submittedByContractorId: json['submitted_by_contractor_id']?.toString(),
      isAnonymous: json['is_anonymous'] as bool? ?? false,
      isThirdParty: json['is_third_party'] as bool? ?? false,
      complainantName: json['complainant_name']?.toString(),
      complainantContact: json['complainant_contact']?.toString(),
      clientId: json['client_id']?.toString(),
      contractorId: json['contractor_id']?.toString(),
      visitId: json['visit_id']?.toString(),
      category: json['category']?.toString() ?? 'other',
      description: json['description']?.toString() ?? '',
      receivedAt: DateTime.parse(json['received_at'].toString()),
      acknowledgedAt:
          json['acknowledged_at'] != null
              ? DateTime.tryParse(json['acknowledged_at'].toString())
              : null,
      resolvedAt:
          json['resolved_at'] != null
              ? DateTime.tryParse(json['resolved_at'].toString())
              : null,
      feedbackToComplainantAt:
          json['feedback_to_complainant_at'] != null
              ? DateTime.tryParse(json['feedback_to_complainant_at'].toString())
              : null,
      outcomeSummary: json['outcome_summary']?.toString(),
      escalatedToCommission: json['escalated_to_commission'] as bool? ?? false,
      commissionRef: json['commission_ref']?.toString(),
      status: json['status']?.toString() ?? 'received',
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
    );
  }
}
