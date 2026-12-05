// Risk-assessed roles (`/v1/tenants/current/risk-assessed-roles`).

class RiskAssessedRoleOut {
  const RiskAssessedRoleOut({
    required this.id,
    required this.tenantId,
    required this.roleName,
    required this.isRiskAssessed,
    required this.effectiveFrom,
    required this.createdAt,
    required this.updatedAt,
    this.rationale,
    this.effectiveTo,
    this.updatedByUserId,
  });

  final String id;
  final String tenantId;
  final String roleName;
  final bool isRiskAssessed;
  final String? rationale;
  final DateTime effectiveFrom;
  final DateTime? effectiveTo;
  final String? updatedByUserId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isActive =>
      effectiveTo == null || effectiveTo!.isAfter(DateTime.now());

  factory RiskAssessedRoleOut.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(Object raw) => DateTime.parse(raw.toString());
    DateTime? parseOptionalDate(Object? raw) =>
        raw == null ? null : DateTime.tryParse(raw.toString());

    return RiskAssessedRoleOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      roleName: json['role_name']?.toString() ?? '',
      isRiskAssessed: json['is_risk_assessed'] == true,
      rationale: json['rationale']?.toString(),
      effectiveFrom: parseDate(json['effective_from']),
      effectiveTo: parseOptionalDate(json['effective_to']),
      updatedByUserId: json['updated_by_user_id']?.toString(),
      createdAt: parseDate(json['created_at']),
      updatedAt: parseDate(json['updated_at']),
    );
  }
}

class RiskAssessedRoleChangeOut {
  const RiskAssessedRoleChangeOut({
    required this.id,
    required this.tenantId,
    required this.roleId,
    required this.changeKind,
    required this.roleName,
    required this.isRiskAssessed,
    required this.effectiveFrom,
    required this.changedAt,
    required this.updateWindowBusinessDays,
    required this.exceededUpdateWindow,
    this.rationale,
    this.effectiveTo,
    this.changedByUserId,
    this.changedByEmail,
    this.daysSinceLastReview,
  });

  final String id;
  final String tenantId;
  final String roleId;
  final String changeKind;
  final String roleName;
  final bool isRiskAssessed;
  final String? rationale;
  final DateTime effectiveFrom;
  final DateTime? effectiveTo;
  final String? changedByUserId;
  final String? changedByEmail;
  final DateTime changedAt;
  final int? daysSinceLastReview;
  final int updateWindowBusinessDays;
  final bool exceededUpdateWindow;

  factory RiskAssessedRoleChangeOut.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(Object raw) => DateTime.parse(raw.toString());
    DateTime? parseOptionalDate(Object? raw) =>
        raw == null ? null : DateTime.tryParse(raw.toString());

    return RiskAssessedRoleChangeOut(
      id: json['id'].toString(),
      tenantId: json['tenant_id'].toString(),
      roleId: json['role_id'].toString(),
      changeKind: json['change_kind']?.toString() ?? '',
      roleName: json['role_name']?.toString() ?? '',
      isRiskAssessed: json['is_risk_assessed'] == true,
      rationale: json['rationale']?.toString(),
      effectiveFrom: parseDate(json['effective_from']),
      effectiveTo: parseOptionalDate(json['effective_to']),
      changedByUserId: json['changed_by_user_id']?.toString(),
      changedByEmail: json['changed_by_email']?.toString(),
      changedAt: parseDate(json['changed_at']),
      daysSinceLastReview: (json['days_since_last_review'] as num?)?.toInt(),
      updateWindowBusinessDays:
          (json['update_window_business_days'] as num?)?.toInt() ?? 20,
      exceededUpdateWindow: json['exceeded_update_window'] == true,
    );
  }
}
