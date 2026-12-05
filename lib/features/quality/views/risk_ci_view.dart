import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/risk_ci_controller.dart';
import '../data/models/risk_ci_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

class RiskCiView extends StatefulWidget {
  const RiskCiView({super.key});

  @override
  State<RiskCiView> createState() => _RiskCiViewState();
}

class _RiskCiViewState extends State<RiskCiView>
    with SingleTickerProviderStateMixin {
  late final RiskCiController c;
  late final TabController _tabs;
  Worker? _tabWorker;

  @override
  void initState() {
    super.initState();
    c = Get.find<RiskCiController>();
    _tabs = TabController(
      length: 3,
      vsync: this,
      initialIndex: c.tabIndex.value.clamp(0, 2),
    );
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging && c.tabIndex.value != _tabs.index) {
        c.tabIndex.value = _tabs.index;
      }
    });
    _tabWorker = ever<int>(c.tabIndex, (i) {
      final next = i.clamp(0, 2);
      if (mounted && _tabs.index != next) _tabs.animateTo(next);
    });
    // Arrived from an incident / complaint "Create CI Action" deep link.
    if (c.pendingCiTitle.value != null && c.canManage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showCiDialog(context, c);
      });
    }
  }

  @override
  void dispose() {
    _tabWorker?.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _onAdd() {
    switch (c.tabIndex.value) {
      case 0:
        _showRiskDialog(context, c);
      case 1:
        _showCiDialog(context, c);
      default:
        _showAuditDialog(context, c);
    }
  }

  void _onExport() {
    switch (c.tabIndex.value) {
      case 0:
        c.exportRisks();
      case 1:
        c.exportCi();
      default:
        c.exportInternalAudits();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Risk & continuous improvement'),
        actions: [
          Obx(() {
            final tab = c.tabIndex.value;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (c.canManage)
                  IconButton(
                    tooltip: switch (tab) {
                      0 => 'Add risk',
                      1 => 'Add CI action',
                      _ => 'Schedule audit',
                    },
                    onPressed: c.isSaving.value ? null : _onAdd,
                    icon: const Icon(Icons.add),
                  ),
                IconButton(
                  tooltip: 'Export CSV',
                  onPressed: _onExport,
                  icon: const Icon(Icons.download_outlined),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: c.refreshAll,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            );
          }),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Risk Register'),
            Tab(text: 'Continuous Improvement'),
            Tab(text: 'Internal Audits'),
          ],
        ),
      ),
      body: Column(
        children: [
          Obx(
            () =>
                (c.isLoading.value || c.isSaving.value)
                    ? const LinearProgressIndicator(minHeight: 2)
                    : const SizedBox(height: 2),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _RiskTab(controller: c),
                _CiTab(controller: c),
                _AuditsTab(controller: c),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared tab chrome
// ---------------------------------------------------------------------------

class _TabHeader extends StatelessWidget {
  const _TabHeader({required this.controller, required this.description});

  final RiskCiController controller;
  final String description;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          description,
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
        const SizedBox(height: 12),
      ],
    );
  }
}

String _dateOrDash(DateTime? d) => d == null ? '—' : formatVisitDate(d);

// ---------------------------------------------------------------------------
// Risk register
// ---------------------------------------------------------------------------

class _RiskTab extends StatelessWidget {
  const _RiskTab({required this.controller});

  final RiskCiController controller;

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
                _TabHeader(
                  controller: c,
                  description:
                      'Organisational risk register using a 5×5 likelihood × '
                      'consequence matrix. Helps maintain records commonly '
                      'sampled in NDIS audits.',
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Overdue reviews only'),
                  value: c.overdueRisksOnly.value,
                  onChanged: c.setOverdueRisksOnly,
                ),
                const SizedBox(height: 8),
                if (c.risks.isEmpty && !c.isLoading.value)
                  const Text('No risks recorded.')
                else
                  for (final r in c.risks) ...[
                    _RiskTile(risk: r),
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

({Color fg, Color bg}) _ratingColors(int rating) {
  if (rating >= 15) {
    return (fg: AppColors.error, bg: AppColors.errorBackground);
  }
  if (rating >= 8) {
    return (fg: QualityPill.amberFg, bg: QualityPill.amberBg);
  }
  return (fg: AppColors.success, bg: AppColors.successBackground);
}

class _RiskTile extends StatelessWidget {
  const _RiskTile({required this.risk});

  final OrgRiskOut risk;

  @override
  Widget build(BuildContext context) {
    final overdue = risk.isReviewOverdue;
    final colors = _ratingColors(risk.riskRating);
    return QualityCard(
      highlight: overdue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  risk.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              QualityPill(
                label: risk.matrixLabel,
                fg: colors.fg,
                bg: colors.bg,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${humanizeLabel(risk.category)} · ${humanizeLabel(risk.status)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (risk.controls?.isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Text(
              'Controls: ${risk.controls}',
              style: const TextStyle(fontSize: 13),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                'Review due ${_dateOrDash(risk.reviewDueDate)}',
                style: TextStyle(
                  fontSize: 12,
                  color: overdue ? AppColors.error : AppColors.textMuted,
                  fontWeight: overdue ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              if (overdue) ...[
                const SizedBox(width: 8),
                const QualityPill(
                  label: 'Review overdue',
                  fg: AppColors.error,
                  bg: AppColors.errorBackground,
                  icon: Icons.warning_amber_rounded,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showRiskDialog(BuildContext context, RiskCiController c) async {
  final titleCtrl = TextEditingController();
  final controlsCtrl = TextEditingController();
  var likelihood = 3;
  var consequence = 3;
  DateTime? reviewDue;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Add risk'),
                  content: SizedBox(
                    width: 440,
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
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  initialValue: likelihood,
                                  decoration: const InputDecoration(
                                    labelText: 'Likelihood (1–5)',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: [
                                    for (var i = 1; i <= 5; i++)
                                      DropdownMenuItem(
                                        value: i,
                                        child: Text('$i'),
                                      ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => likelihood = v);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  initialValue: consequence,
                                  decoration: const InputDecoration(
                                    labelText: 'Consequence (1–5)',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: [
                                    for (var i = 1; i <= 5; i++)
                                      DropdownMenuItem(
                                        value: i,
                                        child: Text('$i'),
                                      ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => consequence = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Rating: ${likelihood * consequence}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: controlsCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Controls',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Review due',
                            valueText:
                                reviewDue == null
                                    ? ''
                                    : formatVisitDate(reviewDue!),
                            onTap: () async {
                              final picked = await pickQualityDate(
                                ctx,
                                initial: reviewDue,
                              );
                              if (picked != null) {
                                setState(() => reviewDue = picked);
                              }
                            },
                            onClear: () => setState(() => reviewDue = null),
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
                          AppToast.error('Risk', 'Title is required');
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Add risk'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    await c.createRisk(
      title: titleCtrl.text,
      likelihood: likelihood,
      consequence: consequence,
      controls: controlsCtrl.text,
      reviewDueDate: reviewDue,
    );
  } finally {
    titleCtrl.dispose();
    controlsCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// Continuous improvement
// ---------------------------------------------------------------------------

class _CiTab extends StatelessWidget {
  const _CiTab({required this.controller});

  final RiskCiController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final pendingTitle = c.pendingCiTitle.value;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TabHeader(
                  controller: c,
                  description:
                      'Continuous improvement actions raised from incidents, '
                      'complaints, audits and feedback — with closure evidence.',
                ),
                if (pendingTitle != null && c.canManage) ...[
                  QualityCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Draft CI action: $pendingTitle',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Prefilled from ${humanizeLabel(c.pendingCiSourceType.value ?? 'manual')}.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () => _showCiDialog(context, c),
                              child: const Text('Review & create'),
                            ),
                            TextButton(
                              onPressed: () {
                                c.pendingCiSourceType.value = null;
                                c.pendingCiSourceId.value = null;
                                c.pendingCiTitle.value = null;
                                c.pendingCiDescription.value = null;
                              },
                              child: const Text('Dismiss'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Overdue actions only'),
                  value: c.overdueCiOnly.value,
                  onChanged: c.setOverdueCiOnly,
                ),
                const SizedBox(height: 8),
                if (c.ciActions.isEmpty && !c.isLoading.value)
                  const Text('No continuous improvement actions yet.')
                else
                  for (final a in c.ciActions) ...[
                    _CiTile(action: a, controller: c),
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

class _CiTile extends StatelessWidget {
  const _CiTile({required this.action, required this.controller});

  final CiActionOut action;
  final RiskCiController controller;

  @override
  Widget build(BuildContext context) {
    final a = action;
    final c = controller;
    final overdue = a.isOverdue;
    final canClose =
        c.canManage && a.status != 'closed' && a.status != 'cancelled';
    return QualityCard(
      highlight: overdue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  a.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              QualityPill(
                label: a.sourceLabel,
                fg: AppColors.brandDark,
                bg: AppColors.brandSoft,
              ),
            ],
          ),
          if (a.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              a.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              QualityPill(
                label: humanizeLabel(a.status),
                fg:
                    a.status == 'closed'
                        ? AppColors.success
                        : AppColors.slate700,
                bg:
                    a.status == 'closed'
                        ? AppColors.successBackground
                        : AppColors.slate200,
              ),
              Text(
                'Due ${_dateOrDash(a.dueDate)}',
                style: TextStyle(
                  fontSize: 12,
                  color: overdue ? AppColors.error : AppColors.textMuted,
                  fontWeight: overdue ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              if (overdue)
                const QualityPill(
                  label: 'Overdue',
                  fg: AppColors.error,
                  bg: AppColors.errorBackground,
                  icon: Icons.warning_amber_rounded,
                ),
              if (a.closedAt != null)
                Text(
                  'Closed ${formatVisitDate(a.closedAt!)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              if (a.evidenceDocumentId != null)
                const Text(
                  'Evidence attached',
                  style: TextStyle(fontSize: 12, color: AppColors.success),
                ),
            ],
          ),
          if (canClose) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showCloseDialog(context, c, a),
                  child: const Text('Close'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      c.isSaving.value ? null : () => c.uploadCiEvidence(a.id),
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: const Text('Upload evidence & close'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _showCloseDialog(
  BuildContext context,
  RiskCiController c,
  CiActionOut action,
) async {
  final evidenceCtrl = TextEditingController();
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Close CI action'),
            content: SizedBox(
              width: 420,
              child: TextField(
                controller: evidenceCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Closure evidence / notes',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Close action'),
              ),
            ],
          ),
    );
    if (ok != true) return;
    await c.closeCiAction(
      action.id,
      closureEvidence:
          evidenceCtrl.text.trim().isEmpty ? null : evidenceCtrl.text.trim(),
    );
  } finally {
    evidenceCtrl.dispose();
  }
}

Future<void> _showCiDialog(BuildContext context, RiskCiController c) async {
  final titleCtrl = TextEditingController(text: c.pendingCiTitle.value ?? '');
  final descCtrl = TextEditingController(
    text: c.pendingCiDescription.value ?? '',
  );
  final sourceType = c.pendingCiSourceType.value ?? 'manual';
  final sourceId = c.pendingCiSourceId.value;
  DateTime? due;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Add CI action'),
                  content: SizedBox(
                    width: 440,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (sourceType != 'manual') ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: QualityPill(
                                label: 'Source: ${humanizeLabel(sourceType)}',
                                fg: AppColors.brandDark,
                                bg: AppColors.brandSoft,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextField(
                            controller: titleCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Title',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: descCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Description',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Due date',
                            valueText: due == null ? '' : formatVisitDate(due!),
                            onTap: () async {
                              final picked = await pickQualityDate(
                                ctx,
                                initial: due,
                              );
                              if (picked != null) setState(() => due = picked);
                            },
                            onClear: () => setState(() => due = null),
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
                          AppToast.error('CI action', 'Title is required');
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Create'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    // Controller clears pendingCi* fields after a successful create.
    await c.createCiAction(
      title: titleCtrl.text,
      description: descCtrl.text,
      sourceType: sourceType,
      sourceId: sourceId,
      dueDate: due,
    );
  } finally {
    titleCtrl.dispose();
    descCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// Internal audits
// ---------------------------------------------------------------------------

class _AuditsTab extends StatelessWidget {
  const _AuditsTab({required this.controller});

  final RiskCiController controller;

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
                _TabHeader(
                  controller: c,
                  description:
                      'Scheduled internal audits. Completing an audit records '
                      'findings and raises a continuous improvement action.',
                ),
                if (c.internalAudits.isEmpty && !c.isLoading.value)
                  const Text('No internal audits scheduled.')
                else
                  for (final a in c.internalAudits) ...[
                    _AuditTile(audit: a, controller: c),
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

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.audit, required this.controller});

  final InternalAuditOut audit;
  final RiskCiController controller;

  @override
  Widget build(BuildContext context) {
    final a = audit;
    final c = controller;
    final done = a.status == 'completed';
    return QualityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  a.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              QualityPill(
                label: humanizeLabel(a.status),
                fg: done ? AppColors.success : AppColors.slate700,
                bg: done ? AppColors.successBackground : AppColors.slate200,
              ),
            ],
          ),
          if (a.standardScope?.isNotEmpty == true)
            Text(
              a.standardScope!,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          const SizedBox(height: 6),
          Text(
            'Scheduled ${_dateOrDash(a.scheduledDate)}'
            '${a.completedDate != null ? ' · Completed ${formatVisitDate(a.completedDate!)}' : ''}'
            '${a.auditorName?.isNotEmpty == true ? ' · Auditor ${a.auditorName}' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (a.findingsSummary?.isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Text(
              'Findings: ${a.findingsSummary}',
              style: const TextStyle(fontSize: 13),
            ),
          ],
          if (c.canManage && !done && a.status != 'cancelled') ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed:
                    c.isSaving.value
                        ? null
                        : () => _showCompleteDialog(context, c, a),
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: const Text('Complete & log finding'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _showAuditDialog(BuildContext context, RiskCiController c) async {
  final titleCtrl = TextEditingController();
  final scopeCtrl = TextEditingController();
  final auditorCtrl = TextEditingController();
  DateTime? scheduled;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Schedule internal audit'),
                  content: SizedBox(
                    width: 440,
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
                          TextField(
                            controller: scopeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Standard / scope',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Scheduled date',
                            valueText:
                                scheduled == null
                                    ? ''
                                    : formatVisitDate(scheduled!),
                            onTap: () async {
                              final picked = await pickQualityDate(
                                ctx,
                                initial: scheduled,
                              );
                              if (picked != null) {
                                setState(() => scheduled = picked);
                              }
                            },
                            onClear: () => setState(() => scheduled = null),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: auditorCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Auditor name',
                              border: OutlineInputBorder(),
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
                          AppToast.error('Internal audit', 'Title is required');
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Schedule'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    await c.createInternalAudit(
      title: titleCtrl.text,
      standardScope: scopeCtrl.text,
      scheduledDate: scheduled,
      auditorName: auditorCtrl.text,
    );
  } finally {
    titleCtrl.dispose();
    scopeCtrl.dispose();
    auditorCtrl.dispose();
  }
}

Future<void> _showCompleteDialog(
  BuildContext context,
  RiskCiController c,
  InternalAuditOut audit,
) async {
  final findingsCtrl = TextEditingController();
  final ciTitleCtrl = TextEditingController(text: 'Finding: ${audit.title}');
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Complete audit & log finding'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: findingsCtrl,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Findings summary',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: ciTitleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'CI action title',
                        helperText:
                            'A continuous improvement action is created from this finding.',
                        border: OutlineInputBorder(),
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
                  if (findingsCtrl.text.trim().isEmpty ||
                      ciTitleCtrl.text.trim().isEmpty) {
                    AppToast.error(
                      'Internal audit',
                      'Findings and CI title are required',
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Complete'),
              ),
            ],
          ),
    );
    if (ok != true) return;
    await c.completeInternalAuditAndCreateFinding(
      auditId: audit.id,
      findingsSummary: findingsCtrl.text,
      ciTitle: ciTitleCtrl.text,
    );
  } finally {
    findingsCtrl.dispose();
    ciTitleCtrl.dispose();
  }
}
