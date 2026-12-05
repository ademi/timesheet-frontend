import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/services/session_service.dart';

/// Thin hub controller — permission helpers for Quality & Compliance.
class QualityHubController extends GetxController {
  QualityHubController({required SessionService session}) : _session = session;

  final SessionService _session;

  bool get canExportAuditPacks => _session.hasAny([
    AppPermissions.qualityAuditPacksExport,
    AppPermissions.auditDomainView,
  ]);

  bool get canReadIncidents => _session.hasAny([
    AppPermissions.qualityIncidentsRead,
    AppPermissions.qualityIncidentsManage,
  ]);

  bool get canManageIncidents =>
      _session.hasPermission(AppPermissions.qualityIncidentsManage);

  bool get canReadComplaints => _session.hasAny([
    AppPermissions.qualityComplaintsRead,
    AppPermissions.qualityComplaintsManage,
  ]);

  bool get canManageComplaints =>
      _session.hasPermission(AppPermissions.qualityComplaintsManage);

  bool get canReadRisk => _session.hasAny([
    AppPermissions.qualityRiskRead,
    AppPermissions.qualityRiskManage,
  ]);

  bool get canManageRisk =>
      _session.hasPermission(AppPermissions.qualityRiskManage);

  bool get canViewAuditTrail =>
      _session.hasPermission(AppPermissions.auditDomainView);

  bool get canReadRetention =>
      _session.hasPermission(AppPermissions.complianceRetentionRead);

  bool get canManageRetention =>
      _session.hasPermission(AppPermissions.complianceRetentionManage);

  bool get canReadPolicies => _session.hasAny([
    AppPermissions.qualityPoliciesRead,
    AppPermissions.qualityPoliciesManage,
  ]);

  bool get canManagePolicies =>
      _session.hasPermission(AppPermissions.qualityPoliciesManage);

  /// Auditor preset is read/export only — hide create/edit/delete CTAs.
  bool get isReadOnlyAuditor =>
      canViewAuditTrail &&
      !canManageIncidents &&
      !canManageComplaints &&
      !canManageRisk &&
      !canManagePolicies &&
      !canManageRetention;
}
