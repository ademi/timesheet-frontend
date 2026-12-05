// Evidence pack / audit pack export models (`/v1/quality/audit-packs`).

enum AuditPackScopeType {
  participant,
  worker,
  silHouse;

  String get apiValue => switch (this) {
    AuditPackScopeType.participant => 'participant',
    AuditPackScopeType.worker => 'worker',
    AuditPackScopeType.silHouse => 'sil_house',
  };

  String get label => switch (this) {
    AuditPackScopeType.participant => 'Participant',
    AuditPackScopeType.worker => 'Support worker',
    AuditPackScopeType.silHouse => 'SIL house',
  };

  static AuditPackScopeType? tryParse(String? raw) {
    switch (raw) {
      case 'participant':
        return AuditPackScopeType.participant;
      case 'worker':
        return AuditPackScopeType.worker;
      case 'sil_house':
        return AuditPackScopeType.silHouse;
      default:
        return null;
    }
  }
}

class AuditPackOut {
  const AuditPackOut({
    required this.id,
    required this.tenantId,
    required this.scopeType,
    required this.scopeId,
    required this.dateFrom,
    required this.dateTo,
    required this.status,
    required this.createdAt,
    this.requestedByUserId,
    this.documentId,
    this.manifestJson = const {},
    this.sha256Checksum,
    this.errorDetail,
    this.completedAt,
  });

  final String id;
  final String tenantId;
  final String scopeType;
  final String scopeId;
  final DateTime dateFrom;
  final DateTime dateTo;
  final String? requestedByUserId;
  final String status;
  final String? documentId;
  final Map<String, dynamic> manifestJson;
  final String? sha256Checksum;
  final String? errorDetail;
  final DateTime createdAt;
  final DateTime? completedAt;

  bool get isReady => status == 'ready';
  bool get isFailed => status == 'failed';
  bool get isPending => status == 'pending';

  AuditPackScopeType? get scopeTypeEnum =>
      AuditPackScopeType.tryParse(scopeType);

  String get scopeTypeLabel => scopeTypeEnum?.label ?? scopeType;

  factory AuditPackOut.fromJson(Map<String, dynamic> json) {
    final rawManifest = json['manifest_json'];
    return AuditPackOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      scopeType: json['scope_type']?.toString() ?? '',
      scopeId: json['scope_id']?.toString() ?? '',
      dateFrom: DateTime.parse(json['date_from'].toString()),
      dateTo: DateTime.parse(json['date_to'].toString()),
      requestedByUserId: json['requested_by_user_id']?.toString(),
      status: json['status']?.toString() ?? '',
      documentId: json['document_id']?.toString(),
      manifestJson:
          rawManifest is Map
              ? Map<String, dynamic>.from(rawManifest)
              : const {},
      sha256Checksum: json['sha256_checksum']?.toString(),
      errorDetail: json['error_detail']?.toString(),
      createdAt: DateTime.parse(json['created_at'].toString()),
      completedAt:
          json['completed_at'] != null
              ? DateTime.tryParse(json['completed_at'].toString())
              : null,
    );
  }
}
