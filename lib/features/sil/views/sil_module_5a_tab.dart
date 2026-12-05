import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/sil_houses_controller.dart';
import '../data/models/sil_models.dart';
import '../data/models/sil_module_5a_models.dart';

/// "Module 5A Evidence" tab on SIL house detail (FE-4.7, G15).
class SilModule5aTab extends StatelessWidget {
  const SilModule5aTab({super.key, required this.controller});

  final SilHouseDetailController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final groups = controller.module5aDocGroups;
      final decisions = controller.module5aDecisions;
      final evidence = controller.module5aEvidence.value;
      final members = controller.bundle.value?.members ?? const [];
      final busy = controller.isSaving.value;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            width: PageContentWidth.narrow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (controller.isLoading5a.value)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Module 5A evidence',
                        style: Get.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed:
                          controller.isLoading5a.value
                              ? null
                              : controller.loadModule5a,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Keep tenancy / SDA agreements separate from service '
                  'agreements. Records here feed the house evidence pack.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                if (controller.module5aError.value != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    controller.module5aError.value!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 12),
                SilModule5aReadinessBanner(evidence: evidence),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('sil_5a_export_pack'),
                  onPressed: controller.exportHouseEvidencePack,
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Export House Evidence Pack'),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Opens Evidence Packs with this SIL house selected.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 24),
                Text('House documents', style: Get.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final g in SilDocGroup.values) ...[
                  SilDocGroupCard(
                    group: g,
                    docs: groups.forGroup(g),
                    busy: busy,
                    onAdd: () => _promptAddDocument(context, g),
                    onOpen: controller.openModule5aDocument,
                    onDelete: (d) => controller.removeModule5aDocument(d.id),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Supported decision-making records',
                        style: Get.textTheme.titleMedium,
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('sil_5a_add_decision'),
                      onPressed:
                          busy
                              ? null
                              : members.isEmpty
                              ? () => AppToast.error(
                                'Add a participant first',
                                'Decision records are logged per resident.',
                              )
                              : () => _promptAddDecision(context, members),
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Log how each resident was supported to make their own '
                  'decisions.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 8),
                if (decisions.isEmpty)
                  const Text(
                    'No decision records yet.',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                for (final d in decisions)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(d.decisionTopic),
                      subtitle: Text(
                        [
                          controller.decisionResidentName(d),
                          'Choice: ${d.participantChoice}',
                          if (d.supportersInvolved != null &&
                              d.supportersInvolved!.isNotEmpty)
                            'Supporters: ${d.supportersInvolved}',
                          if (d.recordedAt != null)
                            _fmtDate(d.recordedAt!.toLocal()),
                        ].join('\n'),
                      ),
                      isThreeLine: true,
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<void> _promptAddDocument(
    BuildContext context,
    SilDocGroup group,
  ) async {
    final allowed = [
      for (final c in SilDocCategory.values)
        if (c.group == group) c,
    ];
    var category = allowed.first;
    final titleCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    PlatformFile? picked;

    final ok = await Get.dialog<bool>(
      StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text('Add ${group.label.toLowerCase()} document'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      group.subtitle,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<SilDocCategory>(
                      initialValue: category,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final c in allowed)
                          DropdownMenuItem(value: c, child: Text(c.label)),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => category = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (controller.canUploadModule5aFiles) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final result = await FilePicker.platform.pickFiles(
                            withData: true,
                          );
                          if (result == null || result.files.isEmpty) return;
                          setState(() {
                            picked = result.files.first;
                            if (titleCtrl.text.trim().isEmpty) {
                              titleCtrl.text = picked!.name;
                            }
                          });
                        },
                        icon: const Icon(Icons.attach_file),
                        label: Text(picked?.name ?? 'Attach file (optional)'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty) {
                    AppToast.error('Title required', 'Name this document.');
                    return;
                  }
                  Get.back(result: true);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    await controller.addModule5aDocument(
      category: category,
      title: titleCtrl.text,
      notes: notesCtrl.text,
      filename: picked?.name,
      bytes: picked?.bytes,
    );
  }

  Future<void> _promptAddDecision(
    BuildContext context,
    List<SilHouseMemberOut> members,
  ) async {
    String clientId = members.first.clientId;
    final topicCtrl = TextEditingController();
    final choiceCtrl = TextEditingController();
    final supportersCtrl = TextEditingController();

    final ok = await Get.dialog<bool>(
      StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('Add decision record'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: clientId,
                      decoration: const InputDecoration(
                        labelText: 'Resident',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final m in members)
                          DropdownMenuItem(
                            value: m.clientId,
                            child: Text(m.clientName ?? m.clientId),
                          ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => clientId = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: topicCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Decision topic',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: choiceCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Participant choice',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: supportersCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Supporters involved (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (topicCtrl.text.trim().isEmpty ||
                      choiceCtrl.text.trim().isEmpty) {
                    AppToast.error(
                      'Missing details',
                      'Decision topic and participant choice are required.',
                    );
                    return;
                  }
                  Get.back(result: true);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    await controller.addDecisionRecord(
      clientId: clientId,
      decisionTopic: topicCtrl.text,
      participantChoice: choiceCtrl.text,
      supportersInvolved: supportersCtrl.text,
    );
  }
}

/// Overall readiness banner + per-check chips.
class SilModule5aReadinessBanner extends StatelessWidget {
  const SilModule5aReadinessBanner({super.key, required this.evidence});

  final SilModule5aEvidenceOut? evidence;

  @override
  Widget build(BuildContext context) {
    final e = evidence;
    if (e == null) {
      return Container(
        key: const Key('sil_5a_readiness_unknown'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.textMuted.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text('Readiness not available yet.'),
      );
    }
    final color = e.ready ? AppColors.success : _warning;
    return Container(
      key: const Key('sil_5a_readiness_banner'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                e.ready ? Icons.check_circle_outline : Icons.error_outline,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  e.ready
                      ? 'Module 5A evidence ready'
                      : 'Module 5A evidence not ready',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (e.checks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in e.checks)
                  Tooltip(
                    message: c.detail ?? c.label,
                    child: Chip(
                      key: Key('sil_5a_check_${c.code}'),
                      avatar: Icon(
                        c.passed ? Icons.check : Icons.close,
                        size: 16,
                        color: c.passed ? AppColors.success : AppColors.error,
                      ),
                      label: Text(c.label),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One visual block of house documents (Housing / Service / Safety).
class SilDocGroupCard extends StatelessWidget {
  const SilDocGroupCard({
    super.key,
    required this.group,
    required this.docs,
    required this.busy,
    required this.onAdd,
    required this.onOpen,
    required this.onDelete,
  });

  final SilDocGroup group;
  final List<SilHouseDocumentOut> docs;
  final bool busy;
  final VoidCallback onAdd;
  final void Function(SilHouseDocumentOut) onOpen;
  final void Function(SilHouseDocumentOut) onDelete;

  Color get _accent => switch (group) {
    SilDocGroup.housingTenancy => AppColors.primary,
    SilDocGroup.serviceSupport => AppColors.success,
    SilDocGroup.safetyGovernance => _warning,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('sil_5a_group_${group.name}'),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: _accent, width: 4)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  group.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: busy ? null : onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          Text(
            group.subtitle,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          if (docs.isEmpty)
            const Text(
              'None yet.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          for (final d in docs)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(
                d.hasFile ? Icons.description_outlined : Icons.notes_outlined,
              ),
              title: Text(d.title),
              subtitle: Text(
                [
                  d.category.label,
                  if (d.notes != null && d.notes!.isNotEmpty) d.notes,
                ].whereType<String>().join(' · '),
              ),
              onTap: d.hasFile ? () => onOpen(d) : null,
              trailing: IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline),
                onPressed: busy ? null : () => onDelete(d),
              ),
            ),
        ],
      ),
    );
  }
}

final Color _warning = Colors.orange.shade700;
