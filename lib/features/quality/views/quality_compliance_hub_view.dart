import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../core/services/session_service.dart';
import '../../compliance_ops/widgets/notification_bell_button.dart';
import '../controllers/quality_hub_controller.dart';

/// Staff Quality & Compliance hub — section cards for QMS + OAIC privacy.
class QualityComplianceHubView extends StatelessWidget {
  const QualityComplianceHubView({super.key});

  SessionService? get _session =>
      Get.isRegistered<SessionService>() ? Get.find<SessionService>() : null;

  bool _any(List<String> keys) {
    final session = _session;
    if (session == null) return false;
    return session.hasAny(keys);
  }

  @override
  Widget build(BuildContext context) {
    final hub =
        Get.isRegistered<QualityHubController>()
            ? Get.find<QualityHubController>()
            : null;
    if (hub == null) return _buildScaffold(context, rpEnabled: false);
    // Module 2A gate: Restrictive practices card only when tenant enables it.
    return Obx(
      () =>
          _buildScaffold(context, rpEnabled: hub.module2aEnabled.value == true),
    );
  }

  Widget _buildScaffold(BuildContext context, {required bool rpEnabled}) {
    final sections = _visibleSections(rpEnabled: rpEnabled);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Quality & Compliance'),
        actions: shellAppBarActions(
          leadingActions: [
            if (_any([AppPermissions.credentialsReview]))
              TextButton(
                onPressed:
                    () => AppNavigator.push(AppRoutes.staffCredentialReview),
                child: const Text('Credential review'),
              ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Helps maintain records commonly sampled in NDIS audits.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: 16),
                if (sections.isEmpty)
                  const Text(
                    'No Quality & Compliance modules are available for your role.',
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 720;
                      final crossAxisCount = wide ? 2 : 1;
                      return GridView.count(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: wide ? 2.6 : 3.2,
                        children: [
                          for (final section in sections)
                            _HubCard(section: section),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<_HubSection> _visibleSections({required bool rpEnabled}) {
    final all = <_HubSection>[
      _HubSection(
        title: 'Audit evidence packs',
        subtitle: 'Generate participant, worker, or SIL house packs.',
        icon: Icons.inventory_2_outlined,
        route: AppRoutes.staffComplianceEvidencePacks,
        anyOf: [
          AppPermissions.qualityAuditPacksExport,
          AppPermissions.auditDomainView,
        ],
      ),
      _HubSection(
        title: 'NDIS incidents',
        subtitle: 'Reportable incidents, CAP follow-ups, and deadlines.',
        icon: Icons.report_outlined,
        route: AppRoutes.staffComplianceNdisIncidents,
        anyOf: [
          AppPermissions.qualityIncidentsRead,
          AppPermissions.qualityIncidentsManage,
        ],
      ),
      _HubSection(
        title: 'Complaints',
        subtitle: 'NDIS complaints register (separate from app feedback).',
        icon: Icons.feedback_outlined,
        route: AppRoutes.staffComplianceComplaints,
        anyOf: [
          AppPermissions.qualityComplaintsRead,
          AppPermissions.qualityComplaintsManage,
        ],
      ),
      _HubSection(
        title: 'Risk & continuous improvement',
        subtitle: 'Org risk register, CI actions, and internal audits.',
        icon: Icons.insights_outlined,
        route: AppRoutes.staffComplianceRiskCi,
        anyOf: [
          AppPermissions.qualityRiskRead,
          AppPermissions.qualityRiskManage,
        ],
      ),
      if (rpEnabled)
        _HubSection(
          title: 'Restrictive practices',
          subtitle:
              'Module 2A authorised practices, usage log, monthly report.',
          icon: Icons.health_and_safety_outlined,
          route: AppRoutes.staffComplianceRestrictivePractices,
          anyOf: [AppPermissions.qualityRpRead, AppPermissions.qualityRpManage],
        ),
      _HubSection(
        title: 'Audit trail',
        subtitle: 'Append-only domain events with diffs and CSV export.',
        icon: Icons.history_outlined,
        route: AppRoutes.staffComplianceAuditTrail,
        anyOf: [AppPermissions.auditDomainView],
      ),
      _HubSection(
        title: 'Retention & legal holds',
        subtitle: '7-year retention policies, archives, and holds.',
        icon: Icons.lock_clock_outlined,
        route: AppRoutes.staffComplianceRetention,
        anyOf: [AppPermissions.complianceRetentionRead],
      ),
      _HubSection(
        title: 'Audit cycles',
        subtitle:
            'Cycles, participant opt-outs, sample size, CAPs, auditor links.',
        icon: Icons.event_available_outlined,
        route: AppRoutes.staffComplianceAuditCycles,
        anyOf: [
          AppPermissions.qualityRiskRead,
          AppPermissions.qualityRiskManage,
          AppPermissions.qualityAuditPacksExport,
          AppPermissions.auditDomainView,
        ],
      ),
      _HubSection(
        title: 'Policies',
        subtitle: 'Policy library and acknowledgements.',
        icon: Icons.menu_book_outlined,
        route: AppRoutes.staffCompliancePolicies,
        anyOf: [
          AppPermissions.qualityPoliciesRead,
          AppPermissions.qualityPoliciesManage,
        ],
      ),
      _HubSection(
        title: 'Emergency plans',
        subtitle:
            'Org, site and SIL-house plans with reviews and acknowledgements.',
        icon: Icons.emergency_outlined,
        route: AppRoutes.staffComplianceEmergencyPlans,
        anyOf: [
          AppPermissions.qualityPoliciesRead,
          AppPermissions.qualityPoliciesManage,
        ],
      ),
      _HubSection(
        title: 'Commission notifications',
        subtitle: 'Log of events notified to the NDIS Commission.',
        icon: Icons.outgoing_mail,
        route: AppRoutes.staffComplianceCommissionNotifications,
        anyOf: [
          AppPermissions.qualityPoliciesRead,
          AppPermissions.qualityPoliciesManage,
        ],
      ),
      _HubSection(
        title: 'Data breaches (OAIC)',
        subtitle: 'Notifiable data breaches — not NDIS participant incidents.',
        icon: Icons.security_outlined,
        route: AppRoutes.staffComplianceDataBreaches,
        anyOf: [AppPermissions.complianceIncidentsManage],
      ),
      _HubSection(
        title: 'Rights & access',
        subtitle: 'Privacy rights requests and credential access history.',
        icon: Icons.gavel_outlined,
        route: AppRoutes.staffComplianceRightsAccess,
        anyOf: [
          AppPermissions.complianceRightsManage,
          AppPermissions.complianceAuditView,
          AppPermissions.credentialsReview,
        ],
      ),
    ];

    return all.where((s) => _any(s.anyOf)).toList(growable: false);
  }
}

class _HubSection {
  const _HubSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    required this.anyOf,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final List<String> anyOf;
}

class _HubCard extends StatelessWidget {
  const _HubCard({required this.section});

  final _HubSection section;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => AppNavigator.go(section.route),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(section.icon, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      section.title,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      section.subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
