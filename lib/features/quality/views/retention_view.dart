import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../controllers/retention_controller.dart';
import '../data/models/retention_models.dart';
import '../widgets/quality_read_only_banner.dart';

class RetentionView extends StatelessWidget {
  const RetentionView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<RetentionController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Retention & legal holds'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: c.refreshAll,
            icon: const Icon(Icons.refresh),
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
                          'Statutory retention clocks and legal holds for archived '
                          'participants and ended worker engagements.',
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
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          'Retention policies',
                          style: Get.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (c.policies.isEmpty)
                          const Text('No retention policies returned.')
                        else
                          for (final p in c.policies) ...[
                            _PolicyTile(policy: p),
                            const SizedBox(height: 6),
                          ],
                        const Divider(height: 32),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Legal holds',
                                style: Get.textTheme.titleMedium,
                              ),
                            ),
                            if (c.canManage)
                              TextButton.icon(
                                onPressed:
                                    c.isSaving.value
                                        ? null
                                        : () =>
                                            _showPlaceHoldDialog(context, c),
                                icon: const Icon(Icons.add),
                                label: const Text('Place hold'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (c.holds.isEmpty)
                          const Text('No active legal holds.')
                        else
                          for (final h in c.holds) ...[
                            _HoldTile(hold: h, controller: c),
                            const SizedBox(height: 6),
                          ],
                        const Divider(height: 32),
                        Text(
                          'Archived records',
                          style: Get.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('All'),
                              selected: c.archivedTypeFilter.value.isEmpty,
                              onSelected: (_) => c.setArchivedTypeFilter(''),
                            ),
                            ChoiceChip(
                              label: const Text('Clients'),
                              selected: c.archivedTypeFilter.value == 'client',
                              onSelected:
                                  (_) => c.setArchivedTypeFilter('client'),
                            ),
                            ChoiceChip(
                              label: const Text('Worker engagements'),
                              selected:
                                  c.archivedTypeFilter.value ==
                                  'worker_engagement',
                              onSelected:
                                  (_) => c.setArchivedTypeFilter(
                                    'worker_engagement',
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (c.archived.isEmpty)
                          const Text('No archived records.')
                        else
                          for (final r in c.archived) ...[
                            _ArchivedTile(record: r),
                            const SizedBox(height: 6),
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

  Future<void> _showPlaceHoldDialog(
    BuildContext context,
    RetentionController controller,
  ) async {
    final scopeType = 'client'.obs;
    final scopeIdCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            title: const Text('Place legal hold'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Obx(
                    () => DropdownButtonFormField<String>(
                      initialValue: scopeType.value,
                      decoration: const InputDecoration(
                        labelText: 'Scope type',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'client',
                          child: Text('Client'),
                        ),
                        DropdownMenuItem(
                          value: 'engagement',
                          child: Text('Engagement'),
                        ),
                        DropdownMenuItem(
                          value: 'contractor',
                          child: Text('Contractor'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) scopeType.value = v;
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: scopeIdCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Scope ID',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Reason',
                      border: OutlineInputBorder(),
                    ),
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
                child: const Text('Place hold'),
              ),
            ],
          );
        },
      );
      if (ok != true) return;
      await controller.placeHold(
        scopeType: scopeType.value,
        scopeId: scopeIdCtrl.text.trim(),
        reason: reasonCtrl.text.trim(),
      );
    } finally {
      scopeIdCtrl.dispose();
      reasonCtrl.dispose();
    }
  }
}

class _PolicyTile extends StatelessWidget {
  const _PolicyTile({required this.policy});

  final RetentionPolicyOut policy;

  @override
  Widget build(BuildContext context) {
    final years = policy.durationYears ?? (policy.durationDays / 365.0);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  policy.policyKey,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (policy.counselPending)
                const Chip(
                  label: Text('Pending legal review'),
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(fontSize: 11),
                ),
            ],
          ),
          Text(
            '${humanizeLabel(policy.recordClass)} · '
            '${years.toStringAsFixed(years >= 1 ? 0 : 1)} years · '
            '${humanizeLabel(policy.disposalAction)}',
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          if (policy.legalSource?.isNotEmpty == true)
            Text(
              policy.legalSource!,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }
}

class _HoldTile extends StatelessWidget {
  const _HoldTile({required this.hold, required this.controller});

  final LegalHoldOut hold;
  final RetentionController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${humanizeLabel(hold.scopeType)} · ${hold.scopeId}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Text(hold.reason),
          Text(
            'Placed ${formatVisitDateTime(hold.createdAt)}'
            '${hold.isActive ? ' · Active' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (controller.canManage && hold.isActive) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed:
                    controller.isSaving.value
                        ? null
                        : () => controller.releaseHold(hold.id),
                child: const Text('Release'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ArchivedTile extends StatelessWidget {
  const _ArchivedTile({required this.record});

  final ArchivedRecordOut record;

  @override
  Widget build(BuildContext context) {
    final days = record.daysUntilRetentionEnds;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            record.displayName,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Text(
            '${humanizeLabel(record.recordType)} · ${record.recordId}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (record.retainedUntil != null)
            Text(
              'Retained until ${formatVisitDateTime(record.retainedUntil!)}'
              '${days != null ? ' ($days days)' : ''}',
              style: const TextStyle(fontSize: 13),
            ),
          if (record.underLegalHold || record.deletionBlocked)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Deletion blocked',
                style: TextStyle(color: AppColors.openSlot, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}
