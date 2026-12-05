import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/policies_controller.dart';
import '../data/models/policy_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

String _shortDate(DateTime? d) => d == null ? '—' : formatVisitDate(d);

String _categoryText(String c) {
  final spaced = c.replaceAll('_', ' ');
  return spaced[0].toUpperCase() + spaced.substring(1);
}

class PoliciesView extends StatelessWidget {
  const PoliciesView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<PoliciesController>();
    return Obx(() {
      final detail = c.selected.value;
      return PopScope(
        canPop: detail == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && detail != null) c.clearSelection();
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            leading:
                detail != null
                    ? IconButton(
                      tooltip: 'Back to list',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: c.clearSelection,
                    )
                    : null,
            title: const Text('Policies'),
            actions: [
              if (detail == null && c.canManage)
                IconButton(
                  key: const Key('policies-add'),
                  tooltip: 'Add policy',
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showCreateDialog(context, c),
                  icon: const Icon(Icons.add),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed:
                    detail == null
                        ? c.refreshAll
                        : () => c.openPolicy(detail.id),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Column(
            children: [
              if (c.isLoading.value || c.isSaving.value)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child:
                    detail != null
                        ? _PolicyDetail(
                          key: ValueKey('${detail.id}-${detail.updatedAt}'),
                          controller: c,
                          policy: detail,
                        )
                        : _PolicyList(controller: c),
              ),
            ],
          ),
        ),
      );
    });
  }
}

// ---------------------------------------------------------------------------
// List
// ---------------------------------------------------------------------------

class _ReviewPill extends StatelessWidget {
  const _ReviewPill({required this.policy});

  final PolicyOut policy;

  @override
  Widget build(BuildContext context) {
    switch (policy.reviewState()) {
      case PolicyReviewState.overdue:
        return const QualityPill(
          label: 'Review overdue',
          fg: AppColors.error,
          bg: AppColors.errorBackground,
        );
      case PolicyReviewState.dueSoon:
        return const QualityPill(
          label: 'Review due soon',
          fg: QualityPill.amberFg,
          bg: QualityPill.amberBg,
        );
      case PolicyReviewState.ok:
        return const QualityPill(
          label: 'Review on track',
          fg: AppColors.success,
          bg: AppColors.successBackground,
        );
      case PolicyReviewState.notSet:
        return const QualityPill(label: 'No review date');
    }
  }
}

class _PolicyList extends StatelessWidget {
  const _PolicyList({required this.controller});

  final PoliciesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Versioned policy library with review dates and worker '
                  'read-and-acknowledge tracking. Helps maintain records '
                  'commonly sampled in NDIS audits.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 260,
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('cat-${c.categoryFilter.value}'),
                      initialValue: c.categoryFilter.value,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All categories'),
                        ),
                        for (final cat in kPolicyCategories)
                          DropdownMenuItem<String?>(
                            value: cat,
                            child: Text(_categoryText(cat)),
                          ),
                      ],
                      onChanged: c.setCategoryFilter,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (c.policies.isEmpty && !c.isLoading.value)
                  QualityCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No policies yet',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.canManage
                              ? 'Upload a policy to track versions, reviews '
                                  'and worker acknowledgements.'
                              : 'No policies have been published for your '
                                  'organisation.',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final p in c.policies) ...[
                    _PolicyTile(policy: p, onTap: () => c.openPolicy(p.id)),
                    const SizedBox(height: 6),
                  ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _PolicyTile extends StatelessWidget {
  const _PolicyTile({required this.policy, required this.onTap});

  final PolicyOut policy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return QualityCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  policy.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              _ReviewPill(policy: policy),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            policy.version == null
                ? policy.categoryLabel
                : '${policy.categoryLabel} · v${policy.version}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!policy.isActive) QualityPill(label: policy.status),
              if (policy.documentId == null)
                const QualityPill(label: 'No document', icon: Icons.warning),
              if (policy.requiresWorkerAck)
                const QualityPill(
                  label: 'Worker ack required',
                  icon: Icons.how_to_reg_outlined,
                ),
              if (policy.ackCount != null)
                QualityPill(
                  label:
                      '${policy.ackCount} ack${policy.ackCount == 1 ? '' : 's'}',
                  icon: Icons.verified_outlined,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Effective ${_shortDate(policy.effectiveFrom)} · '
            'Review due ${_shortDate(policy.reviewDueDate)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Create dialog
// ---------------------------------------------------------------------------

Future<void> _showCreateDialog(
  BuildContext context,
  PoliciesController controller,
) async {
  final titleCtrl = TextEditingController();
  final versionCtrl = TextEditingController(text: '1.0');
  String? category;
  DateTime? effective;
  DateTime? reviewDue;
  var requiresAck = true;
  PlatformFile? file;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Add policy'),
                  content: SizedBox(
                    width: 480,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: titleCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Title',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: category,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final cat in kPolicyCategories)
                                DropdownMenuItem(
                                  value: cat,
                                  child: Text(_categoryText(cat)),
                                ),
                            ],
                            onChanged: (v) => setState(() => category = v),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: versionCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Version',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Effective from',
                            valueText:
                                effective == null ? '' : _shortDate(effective),
                            onTap: () async {
                              final d = await pickQualityDate(
                                ctx,
                                initial: effective,
                              );
                              if (d != null) setState(() => effective = d);
                            },
                            onClear: () => setState(() => effective = null),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Review due',
                            valueText:
                                reviewDue == null ? '' : _shortDate(reviewDue),
                            onTap: () async {
                              final d = await pickQualityDate(
                                ctx,
                                initial: reviewDue,
                              );
                              if (d != null) setState(() => reviewDue = d);
                            },
                            onClear: () => setState(() => reviewDue = null),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Workers must acknowledge'),
                            value: requiresAck,
                            onChanged: (v) => setState(() => requiresAck = v),
                          ),
                          if (controller.canUploadDocument)
                            OutlinedButton.icon(
                              onPressed: () async {
                                final r = await FilePicker.platform.pickFiles(
                                  withData: true,
                                );
                                if (r != null && r.files.isNotEmpty) {
                                  setState(() => file = r.files.first);
                                }
                              },
                              icon: const Icon(Icons.attach_file, size: 18),
                              label: Text(
                                file?.name ?? 'Attach policy document',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (titleCtrl.text.trim().isEmpty) {
                          AppToast.error('Policy', 'Title is required');
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Add policy'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    await controller.createPolicy(
      title: titleCtrl.text,
      category: category,
      version: versionCtrl.text,
      effectiveFrom: effective,
      reviewDueDate: reviewDue,
      requiresWorkerAck: requiresAck,
      file: file,
    );
  } finally {
    titleCtrl.dispose();
    versionCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// Detail
// ---------------------------------------------------------------------------

class _PolicyDetail extends StatefulWidget {
  const _PolicyDetail({
    super.key,
    required this.controller,
    required this.policy,
  });

  final PoliciesController controller;
  final PolicyOut policy;

  @override
  State<_PolicyDetail> createState() => _PolicyDetailState();
}

class _PolicyDetailState extends State<_PolicyDetail> {
  DateTime? _effective;
  DateTime? _reviewDue;

  PoliciesController get c => widget.controller;
  PolicyOut get policy => widget.policy;

  @override
  void initState() {
    super.initState();
    _effective = policy.effectiveFrom?.toLocal();
    _reviewDue = policy.reviewDueDate?.toLocal();
  }

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> onChanged,
  ) {
    return QualityPickerField(
      label: label,
      valueText: value == null ? '' : _shortDate(value),
      onTap:
          c.canManage
              ? () async {
                final d = await pickQualityDate(context, initial: value);
                if (d != null) setState(() => onChanged(d));
              }
              : null,
      onClear: c.canManage ? () => setState(() => onChanged(null)) : null,
    );
  }

  Future<void> _promptVersion() async {
    final ctrl = TextEditingController(text: policy.version ?? '');
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('Set policy version'),
              content: TextField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Version',
                  border: OutlineInputBorder(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Save'),
                ),
              ],
            ),
      );
      if (ok == true) await c.setVersion(ctrl.text);
    } finally {
      ctrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = c.canManage;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PageContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.isReadOnly) ...[
                const QualityReadOnlyBanner(),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: Text(policy.title, style: Get.textTheme.titleLarge),
                  ),
                  _ReviewPill(policy: policy),
                ],
              ),
              const SizedBox(height: 8),
              QualityCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QualityLabeledValue(
                      label: 'Category',
                      value: policy.categoryLabel,
                    ),
                    QualityLabeledValue(
                      label: 'Version',
                      value: policy.version ?? '',
                    ),
                    QualityLabeledValue(label: 'Status', value: policy.status),
                    QualityLabeledValue(
                      label: 'Worker acknowledgement',
                      value:
                          policy.requiresWorkerAck
                              ? 'Required'
                              : 'Not required',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('Dates', style: Get.textTheme.titleMedium),
              const SizedBox(height: 8),
              _dateField('Effective from', _effective, (v) => _effective = v),
              const SizedBox(height: 12),
              _dateField('Review due', _reviewDue, (v) => _reviewDue = v),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canEdit)
                    FilledButton.icon(
                      onPressed:
                          c.isSaving.value
                              ? null
                              : () => c.updateDates(
                                effectiveFrom: _effective,
                                reviewDueDate: _reviewDue,
                              ),
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Save dates'),
                    ),
                  if (canEdit)
                    OutlinedButton.icon(
                      onPressed: c.isSaving.value ? null : _promptVersion,
                      icon: const Icon(Icons.numbers, size: 18),
                      label: const Text('Set version'),
                    ),
                  if (canEdit)
                    OutlinedButton.icon(
                      onPressed:
                          c.isSaving.value
                              ? null
                              : () => c.setRequiresWorkerAck(
                                !policy.requiresWorkerAck,
                              ),
                      icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                      label: Text(
                        policy.requiresWorkerAck
                            ? 'Stop requiring worker ack'
                            : 'Require worker ack',
                      ),
                    ),
                  if (policy.documentId != null)
                    OutlinedButton.icon(
                      onPressed: c.openDocument,
                      icon: const Icon(Icons.description_outlined, size: 18),
                      label: const Text('Open document'),
                    ),
                  if (c.canUploadDocument)
                    OutlinedButton.icon(
                      onPressed: c.isSaving.value ? null : c.replaceDocument,
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: Text(
                        policy.documentId == null
                            ? 'Upload document'
                            : 'Replace document',
                      ),
                    ),
                  if (canEdit && policy.isActive)
                    TextButton.icon(
                      onPressed: c.isSaving.value ? null : c.archiveSelected,
                      icon: const Icon(Icons.archive_outlined, size: 18),
                      label: const Text('Archive'),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              _AckSection(controller: c),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Acknowledgement matrix
// ---------------------------------------------------------------------------

class _AckSection extends StatelessWidget {
  const _AckSection({required this.controller});

  final PoliciesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final missing = c.workersMissingAck;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Acknowledgements',
                  style: Get.textTheme.titleMedium,
                ),
              ),
              if (c.canManage)
                FilledButton.tonalIcon(
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showAckDialog(context, c),
                  icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                  label: const Text('Record'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              QualityPill(
                label:
                    '${c.workerAckCount} worker${c.workerAckCount == 1 ? '' : 's'}',
                icon: Icons.badge_outlined,
              ),
              if (c.workers.isNotEmpty && missing.isNotEmpty)
                QualityPill(
                  label: '${missing.length} workers pending',
                  fg: QualityPill.amberFg,
                  bg: QualityPill.amberBg,
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (c.isLoadingAcks.value)
            const LinearProgressIndicator(minHeight: 2)
          else if (c.workers.isNotEmpty)
            for (final w in c.workers) ...[
              _MatrixRow(
                name: w.name,
                acked: c.hasWorkerAck(w.id),
                ack: c.acks.firstWhereOrNull((a) => a.contractorId == w.id),
              ),
              const SizedBox(height: 4),
            ]
          else if (c.acks.isEmpty)
            const QualityCard(
              child: Text(
                'No acknowledgements recorded yet.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          else
            for (final a in c.acks) ...[
              _MatrixRow(
                name: a.subjectName ?? a.contractorId ?? a.userId ?? 'Unknown',
                acked: true,
                ack: a,
              ),
              const SizedBox(height: 4),
            ],
        ],
      );
    });
  }
}

class _MatrixRow extends StatelessWidget {
  const _MatrixRow({required this.name, required this.acked, this.ack});

  final String name;
  final bool acked;
  final PolicyAckOut? ack;

  @override
  Widget build(BuildContext context) {
    return QualityCard(
      child: Row(
        children: [
          Icon(
            acked ? Icons.check_circle_outline : Icons.hourglass_empty,
            size: 18,
            color: acked ? AppColors.success : AppColors.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  acked && ack != null
                      ? '${PolicyAckMethod.label(ack!.method ?? PolicyAckMethod.inApp)} · '
                          '${formatVisitDateTime(ack!.acknowledgedAt)}'
                      : acked
                      ? 'Acknowledged'
                      : 'Pending',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _showAckDialog(BuildContext context, PoliciesController c) async {
  var method = PolicyAckMethod.inApp;
  String? contractorId;
  final idCtrl = TextEditingController();
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Record acknowledgement'),
                  content: SizedBox(
                    width: 440,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (c.workers.isNotEmpty)
                          DropdownButtonFormField<String>(
                            initialValue: contractorId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Worker',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final w in c.workers)
                                DropdownMenuItem(
                                  value: w.id,
                                  child: Text(w.name),
                                ),
                            ],
                            onChanged: (v) => setState(() => contractorId = v),
                          )
                        else
                          TextField(
                            controller: idCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Worker id',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: method,
                          decoration: const InputDecoration(
                            labelText: 'Method',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final m in PolicyAckMethod.all)
                              DropdownMenuItem(
                                value: m,
                                child: Text(PolicyAckMethod.label(m)),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => method = v);
                          },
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
                      onPressed: () {
                        final id = contractorId ?? idCtrl.text.trim();
                        if (id.isEmpty) {
                          AppToast.error(
                            'Acknowledgement',
                            'Choose who is acknowledging',
                          );
                          return;
                        }
                        contractorId = id;
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Record'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true || contractorId == null) return;
    await c.recordWorkerAck(contractorId: contractorId!, method: method);
  } finally {
    idCtrl.dispose();
  }
}
