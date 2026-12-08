import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../controllers/risk_assessed_roles_controller.dart';
import '../data/models/risk_assessed_role_models.dart';
import '../widgets/quality_read_only_banner.dart';

class RiskAssessedRolesView extends StatelessWidget {
  const RiskAssessedRolesView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<RiskAssessedRolesController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Risk-assessed roles'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.onPrimary),
            onPressed:
                () => AppNavigator.push(
                  AppRoutes.staffWorkforceScreeningRegister,
                ),
            child: const Text('Screening register'),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: c.refreshAll,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: Obx(() {
        if (!c.canManage) return const SizedBox.shrink();
        return FloatingActionButton.extended(
          heroTag: 'risk-role-create',
          onPressed:
              c.isSaving.value ? null : () => _showRoleEditor(context, c),
          backgroundColor: AppColors.cta,
          foregroundColor: AppColors.onCta,
          icon: const Icon(Icons.add),
          label: const Text('Add role'),
        );
      }),
      body: Obx(() {
        return Column(
          children: [
            if (c.isLoading.value || c.isSaving.value)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PageContent(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Maintain the organisation’s risk-assessed role list '
                          '(Worker Screening Rules s 18). Updates should be '
                          'reviewed within the configured business-day window.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        if (c.isReadOnly) ...[
                          const SizedBox(height: 8),
                          const QualityReadOnlyBanner(),
                        ],
                        if (c.errorMessage.value != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            c.errorMessage.value!,
                            style: const TextStyle(color: AppColors.error),
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilterChip(
                          label: const Text('Include ended roles'),
                          selected: c.includeEnded.value,
                          onSelected: c.setIncludeEnded,
                        ),
                        const SizedBox(height: 16),
                        Text('Roles', style: Get.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        if (c.roles.isEmpty)
                          const Text('No risk-assessed roles yet.')
                        else
                          for (final role in c.roles) ...[
                            _RoleTile(role: role, controller: c),
                            const SizedBox(height: 8),
                          ],
                        const Divider(height: 32),
                        Text(
                          'Worker assignments (via Screening Register)',
                          style: Get.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Engagement ↔ role links appear on the s 18 Screening Register. '
                          'Assign by linking a role on the worker engagement; open the '
                          'register to verify the current mapping.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed:
                              () => AppNavigator.push(
                                AppRoutes.staffWorkforceScreeningRegister,
                              ),
                          icon: const Icon(Icons.badge_outlined),
                          label: const Text('Open Screening Register'),
                        ),
                        const SizedBox(height: 8),
                        if (c.roles.isNotEmpty)
                          for (final role in c.roles.where(
                            (r) => r.isActive,
                          )) ...[
                            _AssignmentSummary(
                              roleName: role.roleName,
                              count: c.assignmentsForRole(role.roleName).length,
                            ),
                          ],
                        const Divider(height: 32),
                        Text('Change log', style: Get.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          'History includes days since last review vs the '
                          '${c.history.isEmpty ? 20 : c.history.first.updateWindowBusinessDays}-business-day update window.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue:
                              c.historyRoleFilter.value.isEmpty
                                  ? ''
                                  : c.historyRoleFilter.value,
                          decoration: const InputDecoration(
                            labelText: 'Filter by role',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('All roles'),
                            ),
                            for (final role in c.roles)
                              DropdownMenuItem(
                                value: role.id,
                                child: Text(role.roleName),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) c.setHistoryRoleFilter(v);
                          },
                        ),
                        const SizedBox(height: 12),
                        if (c.history.isEmpty)
                          const Text('No change-log entries yet.')
                        else
                          for (final change in c.history) ...[
                            _HistoryTile(change: change),
                            const SizedBox(height: 8),
                          ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.role, required this.controller});

  final RiskAssessedRoleOut role;
  final RiskAssessedRolesController controller;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: ListTile(
        tileColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: Text(role.roleName),
        subtitle: Text(
          [
            role.isRiskAssessed ? 'Risk-assessed' : 'Not risk-assessed',
            'From ${formatVisitDate(role.effectiveFrom)}',
            if (role.effectiveTo != null)
              'to ${formatVisitDate(role.effectiveTo!)}',
            if (role.rationale != null && role.rationale!.isNotEmpty)
              role.rationale!,
          ].join(' · '),
        ),
        isThreeLine: true,
        trailing:
            controller.canManage
                ? PopupMenuButton<String>(
                  onSelected: (value) async {
                    switch (value) {
                      case 'edit':
                        await _showRoleEditor(context, controller, role: role);
                      case 'end':
                        await controller.endRole(role);
                      case 'reopen':
                        await controller.reopenRole(role);
                    }
                  },
                  itemBuilder:
                      (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        if (role.effectiveTo == null)
                          const PopupMenuItem(
                            value: 'end',
                            child: Text('End role'),
                          )
                        else
                          const PopupMenuItem(
                            value: 'reopen',
                            child: Text('Reopen role'),
                          ),
                      ],
                )
                : null,
      ),
    );
  }
}

class _AssignmentSummary extends StatelessWidget {
  const _AssignmentSummary({required this.roleName, required this.count});

  final String roleName;
  final int count;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(roleName),
      trailing: Text(
        '$count worker${count == 1 ? '' : 's'}',
        style: const TextStyle(color: AppColors.textMuted),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.change});

  final RiskAssessedRoleChangeOut change;

  @override
  Widget build(BuildContext context) {
    final overdue = change.exceededUpdateWindow;
    final surface = Theme.of(context).colorScheme.surface;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: ListTile(
        tileColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: Text('${change.roleName} · ${humanizeLabel(change.changeKind)}'),
        subtitle: Text(
          [
            formatVisitDateTime(change.changedAt),
            if (change.changedByEmail != null) change.changedByEmail!,
            if (change.daysSinceLastReview != null)
              '${change.daysSinceLastReview}d since last review '
                  '(window ${change.updateWindowBusinessDays} bd)',
          ].join(' · '),
        ),
        trailing:
            overdue
                ? Chip(
                  label: const Text('>20 bd'),
                  backgroundColor: AppColors.errorBackground,
                  labelStyle: const TextStyle(
                    color: AppColors.error,
                    fontSize: 12,
                  ),
                  visualDensity: VisualDensity.compact,
                )
                : Chip(
                  label: Text('${change.updateWindowBusinessDays} bd ok'),
                  visualDensity: VisualDensity.compact,
                ),
      ),
    );
  }
}

Future<void> _showRoleEditor(
  BuildContext context,
  RiskAssessedRolesController controller, {
  RiskAssessedRoleOut? role,
}) async {
  final nameCtrl = TextEditingController(text: role?.roleName ?? '');
  final rationaleCtrl = TextEditingController(text: role?.rationale ?? '');
  var isRiskAssessed = role?.isRiskAssessed ?? true;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: Text(role == null ? 'Add risk-assessed role' : 'Edit role'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Role name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: rationaleCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Rationale',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Risk-assessed'),
                    value: isRiskAssessed,
                    onChanged: (v) => setState(() => isRiskAssessed = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(role == null ? 'Create' : 'Save'),
              ),
            ],
          );
        },
      );
    },
  );

  if (saved != true) return;
  final name = nameCtrl.text.trim();
  if (name.isEmpty) return;

  if (role == null) {
    await controller.createRole(
      roleName: name,
      isRiskAssessed: isRiskAssessed,
      rationale:
          rationaleCtrl.text.trim().isEmpty ? null : rationaleCtrl.text.trim(),
    );
  } else {
    await controller.updateRole(
      role,
      roleName: name,
      isRiskAssessed: isRiskAssessed,
      rationale: rationaleCtrl.text.trim(),
    );
  }
}
