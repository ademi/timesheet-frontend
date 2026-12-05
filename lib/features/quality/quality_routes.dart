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
import 'views/quality_compliance_hub_view.dart';
import 'views/quality_section_placeholder_view.dart';

abstract final class QualityPages {
  QualityPages._();

  static List<GetPage> get routes => [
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
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Audit evidence packs',
          blurb:
              'One-click participant, worker, and SIL house evidence packs '
              '(PDF + CSV + manifest).',
        ),
      ),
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
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'NDIS incidents',
          blurb:
              'Reportable NDIS incidents with 24h / 5-business-day deadlines '
              'and corrective actions.',
        ),
      ),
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
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Complaints',
          blurb:
              'NDIS complaints register — separate from in-app product feedback.',
        ),
      ),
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
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Risk & continuous improvement',
          blurb:
              'Organisation risk register, continuous improvement actions, '
              'and internal audit schedule.',
        ),
      ),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceAuditTrail,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(anyOf: [AppPermissions.auditDomainView]),
      ],
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Audit trail',
          blurb:
              'Append-only domain events with filters, JSON diffs, and CSV export.',
        ),
      ),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceRetention,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(anyOf: [AppPermissions.complianceRetentionRead]),
      ],
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Retention & legal holds',
          blurb:
              '7-year retention policies, archived records, and legal holds.',
        ),
      ),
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
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Policies',
          blurb: 'Versioned policy library and worker acknowledgements.',
        ),
      ),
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
      page: () => staffShellPage(
        const StaffComplianceView(
          mode: StaffComplianceMode.dataBreaches,
        ),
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
      page: () => staffShellPage(
        const StaffComplianceView(
          mode: StaffComplianceMode.rightsAccess,
        ),
      ),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: AppRoutes.staffComplianceRestrictivePractices,
      middlewares: [
        AuthGuard(),
        ActorGuard(),
        PermissionGuard(
          anyOf: [
            AppPermissions.qualityRpRead,
            AppPermissions.qualityRpManage,
          ],
        ),
      ],
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Restrictive practices',
          blurb: 'Module 2A authorised practices, usage log, and monthly report.',
        ),
      ),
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
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Emergency & disaster plans',
          blurb: 'Org/site/house emergency plans and acknowledgements.',
        ),
      ),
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
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Audit cycles',
          blurb:
              'Verification/certification cycles, participant opt-outs, and CAPs.',
        ),
      ),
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
      binding: QualitySectionPlaceholderBinding(),
      page: () => staffShellPage(
        const QualitySectionPlaceholderView(
          title: 'Commission notifications',
          blurb: 'Central log of lodgements to the NDIS Commission.',
        ),
      ),
      transition: Transition.fadeIn,
    ),
  ];
}
