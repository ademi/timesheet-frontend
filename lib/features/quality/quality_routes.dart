import 'package:get/get.dart';

import '../../app/constants/app_permissions.dart';
import '../../app/routes/app_routes.dart';
import '../../app/routes/middlewares/actor_guard.dart';
import '../../app/routes/middlewares/auth_guard.dart';
import '../../app/routes/middlewares/permission_guard.dart';
import '../compliance_ops/bindings/compliance_ops_binding.dart';
import '../compliance_ops/views/staff_compliance_view.dart';
import '../shell/staff_shell.dart';
import 'bindings/quality_bindings.dart';
import 'controllers/key_personnel_controller.dart';
import 'views/audit_config_view.dart';
import 'views/audit_cycles_view.dart';
import 'views/audit_trail_view.dart';
import 'views/auditor_share_view.dart';
import 'views/commission_notifications_view.dart';
import 'views/complaints_view.dart';
import 'views/key_personnel_view.dart';
import 'views/policies_view.dart';
import 'views/emergency_plans_view.dart';
import 'views/evidence_packs_view.dart';
import 'views/ndis_incidents_view.dart';
import 'views/quality_compliance_hub_view.dart';
import 'views/restrictive_practices_view.dart';
import 'views/retention_view.dart';
import 'views/risk_ci_view.dart';

abstract final class QualityPages {
  QualityPages._();

  static List<GetPage> get routes => [
    GetPage(
      name: AppRoutes.staffAuditConfig,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(anyOf: AppPermissions.auditConfigReadAnyOf),
      ],
      binding: AuditConfigBinding(),
      page: () => const AuditConfigView(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.staffCompliance,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(anyOf: AppPermissions.qualityComplianceHubAnyOf),
      ],
      binding: QualityHubBinding(),
      page: () => staffShellPage(const QualityComplianceHubView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceEvidencePacks,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityAuditPacksExport,
            AppPermissions.auditDomainView,
          ],
        ),
      ],
      binding: EvidencePackBinding(),
      page: () => staffShellPage(const EvidencePacksView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceNdisIncidents,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityIncidentsRead,
            AppPermissions.qualityIncidentsManage,
          ],
        ),
      ],
      binding: NdisIncidentsBinding(),
      page: () => staffShellPage(const NdisIncidentsView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceComplaints,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityComplaintsRead,
            AppPermissions.qualityComplaintsManage,
          ],
        ),
      ],
      binding: ComplaintsBinding(),
      page: () => staffShellPage(const ComplaintsView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceRiskCi,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityRiskRead,
            AppPermissions.qualityRiskManage,
          ],
        ),
      ],
      binding: RiskCiBinding(),
      page: () => staffShellPage(const RiskCiView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceAuditTrail,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(anyOf: [AppPermissions.auditDomainView]),
      ],
      binding: AuditTrailBinding(),
      page: () => staffShellPage(const AuditTrailView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceRetention,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(anyOf: [AppPermissions.complianceRetentionRead]),
      ],
      binding: RetentionBinding(),
      page: () => staffShellPage(const RetentionView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffCompliancePolicies,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityPoliciesRead,
            AppPermissions.qualityPoliciesManage,
          ],
        ),
      ],
      binding: PoliciesBinding(),
      page: () => staffShellPage(const PoliciesView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceDataBreaches,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(anyOf: [AppPermissions.complianceIncidentsManage]),
      ],
      binding: StaffComplianceBinding(),
      page:
          () => staffShellPage(
            const StaffComplianceView(mode: StaffComplianceMode.dataBreaches),
          ),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceRightsAccess,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.complianceRightsManage,
            AppPermissions.complianceAuditView,
            AppPermissions.credentialsReview,
          ],
        ),
      ],
      binding: StaffComplianceBinding(),
      page:
          () => staffShellPage(
            const StaffComplianceView(mode: StaffComplianceMode.rightsAccess),
          ),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceRestrictivePractices,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [AppPermissions.qualityRpRead, AppPermissions.qualityRpManage],
        ),
      ],
      binding: RestrictivePracticesBinding(),
      page: () => staffShellPage(const RestrictivePracticesView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceEmergencyPlans,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityPoliciesRead,
            AppPermissions.qualityPoliciesManage,
          ],
        ),
      ],
      binding: EmergencyPlansBinding(),
      page: () => staffShellPage(const EmergencyPlansView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceAuditCycles,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityRiskRead,
            AppPermissions.qualityRiskManage,
            AppPermissions.qualityAuditPacksExport,
            AppPermissions.auditDomainView,
          ],
        ),
      ],
      binding: AuditCyclesBinding(),
      page: () => staffShellPage(const AuditCyclesView()),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceCommissionNotifications,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityPoliciesRead,
            AppPermissions.qualityPoliciesManage,
          ],
        ),
      ],
      binding: CommissionNotificationsBinding(),
      page: () => staffShellPage(const CommissionNotificationsView()),
      transition: Transition.fadeIn,
    ),
    // FE-5.2 deep link: audit cycle opened and scrolled to its CAP tracker.
    GetPage(
      name: AppRoutes.staffComplianceAuditCycleCaps,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityRiskRead,
            AppPermissions.qualityRiskManage,
            AppPermissions.qualityAuditPacksExport,
            AppPermissions.auditDomainView,
          ],
        ),
      ],
      binding: AuditCyclesBinding(),
      page: () => staffShellPage(const AuditCyclesView()),
      transition: Transition.fadeIn,
    ),
    // FE-5.4c — Settings → Key personnel.
    GetPage(
      name: AppRoutes.staffKeyPersonnel,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(anyOf: KeyPersonnelController.readAnyOf),
      ],
      binding: KeyPersonnelBinding(),
      page: () => const KeyPersonnelView(),
      transition: Transition.rightToLeft,
    ),
    // FE-5.3 — public external auditor viewer (no login; passcode gated).
    GetPage(
      name: AppRoutes.publicAuditorShare,
      binding: AuditorShareBinding(),
      page: () => const AuditorShareView(),
      transition: Transition.fadeIn,
    ),
  ];
}
