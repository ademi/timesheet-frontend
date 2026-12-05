import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/ndis_incidents_controller.dart';
import '../data/models/domain_audit_event_models.dart';
import '../data/models/ndis_incident_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

const _statusOptions = <String>[
  'open',
  'investigating',
  'awaiting_commission',
  'closed',
];

const _reportableDisclaimer =
    'The provider decides reportability and lodges in the NDIS Commission Portal.';

class NdisIncidentsView extends StatefulWidget {
  const NdisIncidentsView({super.key});

  @override
  State<NdisIncidentsView> createState() => _NdisIncidentsViewState();
}

class _NdisIncidentsViewState extends State<NdisIncidentsView> {
  @override
  void initState() {
    super.initState();
    // Deep-link prefill (e.g. unauthorised restrictive practice).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = Get.find<NdisIncidentsController>();
      final prefill = c.pendingPrefill.value;
      if (prefill == null) return;
      c.clearPendingPrefill();
      _showCreateDialog(context, c, prefill: prefill);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<NdisIncidentsController>();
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
            title: const Text('NDIS incidents'),
            actions: [
              if (detail == null && c.canManage)
                IconButton(
                  tooltip: 'Add incident',
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showCreateDialog(context, c),
                  icon: const Icon(Icons.add),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: () {
                  c.refreshAll();
                  final id = c.selected.value?.id;
                  if (id != null) c.openIncident(id);
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Column(
            children: [
              if (c.isLoading.value ||
                  c.isLoadingDetail.value ||
                  c.isSaving.value)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child:
                    detail != null
                        ? _IncidentDetail(
                          key: ValueKey('${detail.id}-${detail.updatedAt}'),
                          controller: c,
                          incident: detail,
                        )
                        : _IncidentList(controller: c),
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

class _IncidentList extends StatelessWidget {
  const _IncidentList({required this.controller});

  final NdisIncidentsController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final trends = c.trends.value;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Helps maintain records commonly sampled in NDIS audits. '
                  'Distinct from Data breaches (OAIC).',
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
                _Filters(controller: c),
                const SizedBox(height: 16),
                Text('Trends', style: Get.textTheme.titleMedium),
                const SizedBox(height: 8),
                _TrendsSection(trends: trends),
                const Divider(height: 32),
                Text('Incidents', style: Get.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (c.incidents.isEmpty && !c.isLoading.value)
                  const Text('No incidents match the current filters.')
                else
                  for (final i in c.incidents) ...[
                    _IncidentTile(
                      incident: i,
                      onTap: () => c.openIncident(i.id),
                    ),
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

class _Filters extends StatelessWidget {
  const _Filters({required this.controller});

  final NdisIncidentsController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(
      () => QualityCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey('status-${c.statusFilter.value}'),
                    initialValue: c.statusFilter.value,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All statuses'),
                      ),
                      for (final s in _statusOptions)
                        DropdownMenuItem<String?>(
                          value: s,
                          child: Text(humanizeLabel(s)),
                        ),
                    ],
                    onChanged: c.setStatusFilter,
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey('priority-${c.priorityFilter.value}'),
                    initialValue: c.priorityFilter.value,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Priority',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All priorities'),
                      ),
                      for (final p in NdisIncidentPriority.values)
                        DropdownMenuItem<String?>(
                          value: p.apiValue,
                          child: Text(p.label),
                        ),
                    ],
                    onChanged: c.setPriorityFilter,
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Reportable only'),
              value: c.reportableOnly.value,
              onChanged: c.setReportableOnly,
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendsSection extends StatelessWidget {
  const _TrendsSection({required this.trends});

  final NdisIncidentTrendsOut? trends;

  @override
  Widget build(BuildContext context) {
    final t = trends;
    if (t == null) return const Text('No trend data yet.');
    final months =
        t.byMonth.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final cats =
        t.byCategory.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return QualityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total: ${t.total}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          const Text(
            'By month',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          if (months.isEmpty)
            const Text('—')
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in months)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text('${e.key}: ${e.value}'),
                    labelStyle: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          const Text(
            'By category',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          if (cats.isEmpty)
            const Text('—')
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in cats)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${NdisIncidentCategory.tryParse(e.key)?.label ?? humanizeLabel(e.key)}: ${e.value}',
                    ),
                    labelStyle: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case 'closed':
        return QualityPill(
          label: humanizeLabel(status),
          fg: AppColors.success,
          bg: AppColors.successBackground,
        );
      case 'awaiting_commission':
        return QualityPill(
          label: humanizeLabel(status),
          fg: QualityPill.amberFg,
          bg: QualityPill.amberBg,
        );
      case 'investigating':
        return QualityPill(
          label: humanizeLabel(status),
          fg: AppColors.brandDark,
          bg: AppColors.brandSoft,
        );
      default:
        return QualityPill(label: humanizeLabel(status));
    }
  }
}

class _DeadlineChip extends StatelessWidget {
  const _DeadlineChip({required this.incident});

  final NdisIncidentOut incident;

  @override
  Widget build(BuildContext context) {
    if (incident.deadlineAt == null) return const SizedBox.shrink();
    final label = formatDeadlineCountdown(incident.deadlineAt);
    switch (incident.deadlineUrgencyValue) {
      case DeadlineChipUrgency.overdue:
        return QualityPill(
          label: label,
          fg: AppColors.error,
          bg: AppColors.errorBackground,
          icon: Icons.warning_amber_rounded,
        );
      case DeadlineChipUrgency.approaching:
        return QualityPill(
          label: label,
          fg: QualityPill.amberFg,
          bg: QualityPill.amberBg,
          icon: Icons.schedule,
        );
      case DeadlineChipUrgency.ok:
        return QualityPill(
          label: label,
          fg: AppColors.success,
          bg: AppColors.successBackground,
          icon: Icons.schedule,
        );
      case DeadlineChipUrgency.none:
        return QualityPill(label: label);
    }
  }
}

String _priorityLabel(NdisIncidentOut i) =>
    i.priorityEnum?.label ?? humanizeLabel(i.priority);

String _categoryLabel(NdisIncidentOut i) =>
    i.categoryEnum?.label ?? humanizeLabel(i.category);

class _IncidentTile extends StatelessWidget {
  const _IncidentTile({required this.incident, required this.onTap});

  final NdisIncidentOut incident;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final closed = incident.isClosed;
    return QualityCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            incident.title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            '${_categoryLabel(incident)} · Aware ${formatVisitDateTime(incident.becameAwareAt)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _StatusPill(status: incident.status),
              QualityPill(label: _priorityLabel(incident)),
              if (incident.isReportable)
                const QualityPill(
                  label: 'Reportable',
                  fg: AppColors.brandDark,
                  bg: AppColors.brandSoft,
                ),
              if (!closed) _DeadlineChip(incident: incident),
            ],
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
  NdisIncidentsController controller, {
  NdisIncidentPrefill? prefill,
}) async {
  final titleCtrl = TextEditingController(text: prefill?.title ?? '');
  final descCtrl = TextEditingController(text: prefill?.description ?? '');
  final locationCtrl = TextEditingController();
  var category =
      NdisIncidentCategory.tryParse(prefill?.category) ??
      NdisIncidentCategory.otherNonReportable;
  var becameAware = prefill?.becameAwareAt ?? DateTime.now();
  var isReportable = prefill?.isReportable ?? false;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Add NDIS incident'),
                  content: SizedBox(
                    width: 460,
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
                            controller: descCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Description',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<NdisIncidentCategory>(
                            initialValue: category,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final cat in NdisIncidentCategory.all)
                                DropdownMenuItem(
                                  value: cat,
                                  child: Text(cat.label),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => category = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Became aware at',
                            valueText: formatVisitDateTime(becameAware),
                            onTap: () async {
                              final picked = await pickQualityDateTime(
                                ctx,
                                initial: becameAware,
                              );
                              if (picked != null) {
                                setState(() => becameAware = picked);
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Reportable incident'),
                            subtitle: const Text(_reportableDisclaimer),
                            value: isReportable,
                            onChanged: (v) => setState(() => isReportable = v),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: locationCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Location (optional)',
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
                        if (titleCtrl.text.trim().isEmpty ||
                            descCtrl.text.trim().isEmpty) {
                          AppToast.error(
                            'Incident',
                            'Title and description are required',
                          );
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
    await controller.createIncident(
      title: titleCtrl.text,
      description: descCtrl.text,
      category: category.apiValue,
      becameAwareAt: becameAware,
      isReportable: isReportable,
      locationText: locationCtrl.text,
      occurredAt: prefill?.occurredAt,
      visitId: prefill?.visitId,
      participantIds: prefill?.participantIds ?? const [],
    );
  } finally {
    titleCtrl.dispose();
    descCtrl.dispose();
    locationCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// Detail
// ---------------------------------------------------------------------------

class _IncidentDetail extends StatefulWidget {
  const _IncidentDetail({
    super.key,
    required this.controller,
    required this.incident,
  });

  final NdisIncidentsController controller;
  final NdisIncidentOut incident;

  @override
  State<_IncidentDetail> createState() => _IncidentDetailState();
}

class _IncidentDetailState extends State<_IncidentDetail> {
  late final TextEditingController _refCtrl;
  late final TextEditingController _summaryCtrl;
  late final TextEditingController _rootCauseCtrl;
  DateTime? _notifiedAt;

  NdisIncidentsController get c => widget.controller;
  NdisIncidentOut get i => widget.incident;

  @override
  void initState() {
    super.initState();
    _refCtrl = TextEditingController(text: i.commissionReference ?? '');
    _summaryCtrl = TextEditingController(text: i.investigationSummary ?? '');
    _rootCauseCtrl = TextEditingController(text: i.rootCause ?? '');
    _notifiedAt = i.notifiedAt?.toLocal();
  }

  @override
  void dispose() {
    _refCtrl.dispose();
    _summaryCtrl.dispose();
    _rootCauseCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveFields() async {
    await c.patchSelected({
      'commission_reference': _refCtrl.text.trim(),
      if (_notifiedAt != null)
        'notified_at': _notifiedAt!.toUtc().toIso8601String(),
      'investigation_summary': _summaryCtrl.text.trim(),
      'root_cause': _rootCauseCtrl.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final editable = c.canManage && !i.isClosed;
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
              Text(i.title, style: Get.textTheme.titleLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _StatusPill(status: i.status),
                  QualityPill(label: _categoryLabel(i)),
                  QualityPill(label: _priorityLabel(i)),
                  if (!i.isClosed) _DeadlineChip(incident: i),
                ],
              ),
              Obx(() {
                final d = c.configDisclaimer.value;
                if (d == null || d.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.brandSoft.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(d, style: const TextStyle(fontSize: 13)),
                  ),
                );
              }),
              const SizedBox(height: 16),
              QualityCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QualityLabeledValue(
                      label: 'Description',
                      value: i.description,
                    ),
                    QualityLabeledValue(
                      label: 'Became aware at',
                      value: formatVisitDateTime(i.becameAwareAt),
                    ),
                    QualityLabeledValue(
                      label: 'Location',
                      value: i.locationText ?? i.siteLabel ?? '',
                    ),
                    if (i.deadlineAt != null)
                      QualityLabeledValue(
                        label: 'Commission deadline',
                        value: formatVisitDateTime(i.deadlineAt!),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Investigation & Commission',
                style: Get.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _refCtrl,
                enabled: editable,
                decoration: const InputDecoration(
                  labelText: 'Commission reference',
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              QualityPickerField(
                label: 'Commission notified at',
                valueText:
                    _notifiedAt == null
                        ? ''
                        : formatVisitDateTime(_notifiedAt!),
                onTap:
                    editable
                        ? () async {
                          final picked = await pickQualityDateTime(
                            context,
                            initial: _notifiedAt,
                          );
                          if (picked != null) {
                            setState(() => _notifiedAt = picked);
                          }
                        }
                        : null,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _summaryCtrl,
                enabled: editable,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Investigation summary',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _rootCauseCtrl,
                enabled: editable,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Root cause',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              if (editable) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: c.isSaving.value ? null : _saveFields,
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Save details'),
                  ),
                ),
              ],
              if (i.isReportable) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: QualityPill.amberBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '$_reportableDisclaimer This record helps evidence your '
                    'decision; it does not submit anything to the Commission.',
                    style: TextStyle(fontSize: 13, color: QualityPill.amberFg),
                  ),
                ),
              ],
              const Divider(height: 32),
              _ActionsSection(controller: c, incident: i),
              const Divider(height: 32),
              _CloseChecklist(controller: c, incident: i),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: c.exportPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Export PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: c.openCreateCiAction,
                    icon: const Icon(Icons.trending_up, size: 18),
                    label: const Text('Create CI Action'),
                  ),
                ],
              ),
              const Divider(height: 32),
              Text('History', style: Get.textTheme.titleMedium),
              const SizedBox(height: 8),
              Obx(() {
                if (c.history.isEmpty) {
                  return const Text('No history recorded yet.');
                }
                return Column(
                  children: [
                    for (var idx = 0; idx < c.history.length; idx++)
                      _HistoryRow(
                        event: c.history[idx],
                        isLast: idx == c.history.length - 1,
                      ),
                  ],
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionsSection extends StatelessWidget {
  const _ActionsSection({required this.controller, required this.incident});

  final NdisIncidentsController controller;
  final NdisIncidentOut incident;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final canEdit = c.canManage && !incident.isClosed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Corrective actions',
                style: Get.textTheme.titleMedium,
              ),
            ),
            if (canEdit)
              TextButton.icon(
                onPressed:
                    c.isSaving.value
                        ? null
                        : () => _showAddActionDialog(context, c),
                icon: const Icon(Icons.add),
                label: const Text('Add action'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (incident.actions.isEmpty)
          const Text('No corrective actions yet.')
        else
          for (final a in incident.actions) ...[
            QualityCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          a.description,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      QualityPill(
                        label: humanizeLabel(a.status),
                        fg: a.isDone ? AppColors.success : AppColors.slate700,
                        bg:
                            a.isDone
                                ? AppColors.successBackground
                                : AppColors.slate200,
                      ),
                    ],
                  ),
                  if (a.dueDate != null)
                    Text(
                      'Due ${formatVisitDate(a.dueDate!)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  if (a.completedAt != null)
                    Text(
                      'Completed ${formatVisitDateTime(a.completedAt!)}',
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
                  if (canEdit && a.isOpen) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed:
                              c.isSaving.value
                                  ? null
                                  : () => c.completeAction(a.id),
                          child: const Text('Mark complete'),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              c.isSaving.value
                                  ? null
                                  : () => c.uploadActionEvidence(a.id),
                          icon: const Icon(Icons.upload_file, size: 18),
                          label: const Text('Upload evidence'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
          ],
      ],
    );
  }

  Future<void> _showAddActionDialog(
    BuildContext context,
    NdisIncidentsController controller,
  ) async {
    final descCtrl = TextEditingController();
    DateTime? due;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => StatefulBuilder(
              builder:
                  (ctx, setState) => AlertDialog(
                    title: const Text('Add corrective action'),
                    content: SizedBox(
                      width: 420,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: descCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Description',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Due date (optional)',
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
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () {
                          if (descCtrl.text.trim().isEmpty) {
                            AppToast.error(
                              'Corrective action',
                              'Description required',
                            );
                            return;
                          }
                          Navigator.pop(ctx, true);
                        },
                        child: const Text('Add'),
                      ),
                    ],
                  ),
            ),
      );
      if (ok != true) return;
      await controller.addCorrectiveAction(
        description: descCtrl.text,
        dueDate: due,
      );
    } finally {
      descCtrl.dispose();
    }
  }
}

class _CloseChecklist extends StatelessWidget {
  const _CloseChecklist({required this.controller, required this.incident});

  final NdisIncidentsController controller;
  final NdisIncidentOut incident;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (incident.isClosed) {
      return Row(
        children: [
          const Icon(Icons.check_circle, color: AppColors.success, size: 18),
          const SizedBox(width: 8),
          Text(
            incident.closedAt != null
                ? 'Closed ${formatVisitDateTime(incident.closedAt!)}'
                : 'Closed',
          ),
        ],
      );
    }
    final blockers = c.closeBlockers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Close checklist', style: Get.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (blockers.isEmpty)
          const Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.success, size: 18),
              SizedBox(width: 8),
              Expanded(child: Text('All close requirements are met.')),
            ],
          )
        else
          for (final b in blockers)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.radio_button_unchecked,
                    color: AppColors.error,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(b)),
                ],
              ),
            ),
        if (c.canManage) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed:
                  (c.canCloseSelected && !c.isSaving.value)
                      ? c.closeSelected
                      : null,
              icon: const Icon(Icons.lock_outline, size: 18),
              label: const Text('Close incident'),
            ),
          ),
        ],
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.event, required this.isLast});

  final DomainAuditEventOut event;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: AppColors.brand,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: AppColors.slate300),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    humanizeLabel(event.action),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${event.actorEmail ?? 'System'} · '
                    '${formatVisitDateTime(event.createdAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
