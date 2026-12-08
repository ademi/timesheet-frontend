import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../controllers/screening_register_controller.dart';
import '../data/models/screening_register_models.dart';

class ScreeningRegisterView extends StatelessWidget {
  const ScreeningRegisterView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<ScreeningRegisterController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Worker Screening Register (s 18)'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.onPrimary),
            onPressed:
                () => AppNavigator.push(
                  AppRoutes.staffWorkforceRiskAssessedRoles,
                ),
            child: const Text('Risk roles'),
          ),
          Obx(
            () => TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.onPrimary,
                disabledForegroundColor: AppColors.onPrimary.withValues(
                  alpha: 0.5,
                ),
              ),
              onPressed: c.isExporting.value ? null : c.exportCsv,
              icon:
                  c.isExporting.value
                      ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onPrimary,
                        ),
                      )
                      : const Icon(Icons.download_outlined),
              label: const Text('Export CSV'),
            ),
          ),
        ],
      ),
      body: Obx(() {
        return Column(
          children: [
            if (c.isLoading.value) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PageContent(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Point-in-time Worker Screening Register for records '
                          'commonly sampled in NDIS audits.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 16),
                        _Filters(controller: c),
                        if (c.errorMessage.value != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            c.errorMessage.value!,
                            style: const TextStyle(color: AppColors.error),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          '${c.rows.length} row${c.rows.length == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (!c.isLoading.value && c.rows.isEmpty)
                          const Text(
                            'No screening register rows for these filters.',
                          )
                        else
                          for (final row in c.rows) ...[
                            _RegisterRowCard(row: row),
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

class _Filters extends StatelessWidget {
  const _Filters({required this.controller});

  final ScreeningRegisterController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final asOf = controller.asOfDate.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => controller.pickAsOf(context),
                icon: const Icon(Icons.event),
                label: Text(
                  asOf == null
                      ? 'As of date'
                      : 'As of ${formatVisitDate(asOf)}',
                ),
              ),
              if (asOf != null)
                TextButton(
                  onPressed: controller.clearAsOf,
                  child: const Text('Clear as-of'),
                ),
              FilterChip(
                label: const Text('Include departed workers'),
                selected: controller.includeEnded.value,
                onSelected: controller.setIncludeEnded,
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: controller.load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ],
      );
    });
  }
}

class _RegisterRowCard extends StatelessWidget {
  const _RegisterRowCard({required this.row});

  final ScreeningRegisterRowOut row;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(8),
      child: ExpansionTile(
        title: Text(row.contractorName ?? row.contractorId),
        subtitle: Text(
          [
            humanizeLabel(row.credentialType),
            if (row.roleName != null) row.roleName!,
            if (row.isRiskAssessed == true) 'Risk-assessed',
          ].join(' · '),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          _kv('Clearance status', humanizeLabel(row.clearanceStatus)),
          _kv('Clearance outcome', row.clearanceOutcome ?? '—'),
          _kv('Number (masked)', row.maskedNumber),
          _kv('Jurisdiction', row.jurisdiction ?? '—'),
          _kv(
            'Issued',
            row.issuedOn == null ? '—' : formatVisitDate(row.issuedOn!),
          ),
          _kv(
            'Expires',
            row.expiresOn == null ? '—' : formatVisitDate(row.expiresOn!),
          ),
          _kv(
            'DOB',
            row.dateOfBirth == null ? '—' : formatVisitDate(row.dateOfBirth!),
          ),
          _kv('Suspension / exception', row.suspensionOrExceptionStatus ?? '—'),
          _kv('NWSD link', humanizeLabel(row.nwsdLinkStatus)),
          _kv('Reviewed by', row.reviewedBy ?? '—'),
          _kv(
            'Decided',
            row.decidedAt == null ? '—' : formatVisitDateTime(row.decidedAt!),
          ),
          _kv(
            'Engagement',
            [
              if (row.engagementStart != null)
                formatVisitDate(row.engagementStart!),
              if (row.engagementEnd != null)
                '→ ${formatVisitDate(row.engagementEnd!)}',
            ].join(' '),
          ),
          _kv('Provenance', humanizeLabel(row.provenanceState)),
        ],
      ),
    );
  }

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          Expanded(child: Text(value.isEmpty ? '—' : value)),
        ],
      ),
    );
  }
}
