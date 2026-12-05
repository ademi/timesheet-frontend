// s 18 Worker Screening Register row
// (`GET /v1/tenants/current/credentials/screening-register`).

class ScreeningRegisterRowOut {
  const ScreeningRegisterRowOut({
    required this.credentialId,
    required this.contractorId,
    required this.credentialType,
    required this.clearanceStatus,
    required this.nwsdLinkStatus,
    required this.provenanceState,
    this.contractorName,
    this.dateOfBirth,
    this.roleName,
    this.isRiskAssessed,
    this.jurisdiction,
    this.applicationNumberMasked,
    this.applicationOrClearanceNumberMasked,
    this.clearanceOutcome,
    this.issuedOn,
    this.expiresOn,
    this.suspensionOrExceptionStatus,
    this.reviewedBy,
    this.decidedAt,
    this.engagementStart,
    this.engagementEnd,
  });

  final String credentialId;
  final String contractorId;
  final String? contractorName;
  final DateTime? dateOfBirth;
  final String? roleName;
  final bool? isRiskAssessed;
  final String credentialType;
  final String? jurisdiction;
  final String? applicationNumberMasked;
  final String? applicationOrClearanceNumberMasked;
  final String clearanceStatus;
  final String? clearanceOutcome;
  final DateTime? issuedOn;
  final DateTime? expiresOn;
  final String? suspensionOrExceptionStatus;
  final String nwsdLinkStatus;
  final String? reviewedBy;
  final DateTime? decidedAt;
  final DateTime? engagementStart;
  final DateTime? engagementEnd;
  final String provenanceState;

  String get maskedNumber =>
      applicationOrClearanceNumberMasked ?? applicationNumberMasked ?? '—';

  factory ScreeningRegisterRowOut.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(Object? raw) {
      if (raw == null) return null;
      return DateTime.tryParse(raw.toString());
    }

    return ScreeningRegisterRowOut(
      credentialId: json['credential_id'].toString(),
      contractorId: json['contractor_id'].toString(),
      contractorName: json['contractor_name']?.toString(),
      dateOfBirth: parseDate(json['date_of_birth']),
      roleName: json['role_name']?.toString(),
      isRiskAssessed: json['is_risk_assessed'] as bool?,
      credentialType: json['credential_type']?.toString() ?? '',
      jurisdiction: json['jurisdiction']?.toString(),
      applicationNumberMasked: json['application_number_masked']?.toString(),
      applicationOrClearanceNumberMasked:
          json['application_or_clearance_number_masked']?.toString(),
      clearanceStatus: json['clearance_status']?.toString() ?? '',
      clearanceOutcome: json['clearance_outcome']?.toString(),
      issuedOn: parseDate(json['issued_on']),
      expiresOn: parseDate(json['expires_on']),
      suspensionOrExceptionStatus:
          json['suspension_or_exception_status']?.toString(),
      nwsdLinkStatus: json['nwsd_link_status']?.toString() ?? '',
      reviewedBy: json['reviewed_by']?.toString(),
      decidedAt: parseDate(json['decided_at']),
      engagementStart: parseDate(json['engagement_start']),
      engagementEnd: parseDate(json['engagement_end']),
      provenanceState: json['provenance_state']?.toString() ?? '',
    );
  }
}
