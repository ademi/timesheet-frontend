import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/training_controller.dart';
import '../data/models/document_owner_types.dart';
import '../data/models/training_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

/// `/staff/workforce/training` — matrix, records, gap report, supervision.
class TrainingView extends StatefulWidget {
  const TrainingView({super.key});

  @override
  State<TrainingView> createState() => _TrainingViewState();
}

class _TrainingViewState extends State<TrainingView>
    with SingleTickerProviderStateMixin {
  late final TrainingController c;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    c = Get.find<TrainingController>();
    _tabs = TabController(
      length: 4,
      vsync: this,
      initialIndex: c.tabIndex.value.clamp(0, 3),
    );
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging && c.tabIndex.value != _tabs.index) {
        c.tabIndex.value = _tabs.index;
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _onAdd() {
    switch (c.tabIndex.value) {
      case 0:
        _showMatrixDialog(context, c);
      case 1:
        _showRecordDialog(context, c);
      case 3:
        _showSessionDialog(context, c);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Training & supervision'),
        actions: [
          Obx(() {
            final tab = c.tabIndex.value;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (c.canManage && tab != 2)
                  IconButton(
                    tooltip: switch (tab) {
                      0 => 'Add matrix requirement',
                      1 => 'Add training record',
                      _ => 'Log supervision session',
                    },
                    onPressed: c.isSaving.value ? null : _onAdd,
                    icon: const Icon(Icons.add),
                  ),
                if (tab == 2)
                  IconButton(
                    tooltip: 'Export CSV',
                    onPressed: c.isExporting.value ? null : c.exportGapsCsv,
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
            Tab(text: 'Required training'),
            Tab(text: 'Worker records'),
            Tab(text: 'Gap report'),
            Tab(text: 'Supervision'),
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
                _MatrixTab(controller: c),
                _RecordsTab(controller: c),
                _GapsTab(controller: c),
                _SessionsTab(controller: c),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared chrome
// ---------------------------------------------------------------------------

class _TabHeader extends StatelessWidget {
  const _TabHeader({required this.controller, required this.description});

  final TrainingController controller;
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
            style: const TextStyle(color: AppColors.error),
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

String _dateOrDash(DateTime? d) => d == null ? '—' : formatVisitDate(d);

/// Worker dropdown for filters ('' = all workers).
class _WorkerFilter extends StatelessWidget {
  const _WorkerFilter({
    required this.controller,
    required this.value,
    required this.onChanged,
  });

  final TrainingController controller;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final workers = controller.workers;
    final hasValue = value.isEmpty || workers.any((w) => w.id == value);
    return SizedBox(
      width: 240,
      child: DropdownButtonFormField<String>(
        key: ValueKey('worker-filter-$value-${workers.length}'),
        initialValue: hasValue ? value : '',
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Worker',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          const DropdownMenuItem(value: '', child: Text('All workers')),
          for (final w in workers)
            DropdownMenuItem(
              value: w.id,
              child: Text(w.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => onChanged(v ?? ''),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// (a) Role × topic matrix
// ---------------------------------------------------------------------------

class _MatrixTab extends StatelessWidget {
  const _MatrixTab({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final topics = c.matrixTopics;
      final roleIds = c.matrixRoleIds;
      final empty = c.matrix.isEmpty && !c.isLoading.value;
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
                      'Required training by role and topic. Mandatory topics '
                      'drive the gap report; topics with "roster gate" '
                      'enforcement can block rostering until completed.',
                ),
                if (empty)
                  const Text('No training requirements defined yet.')
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 48,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 64,
                      columns: [
                        const DataColumn(label: Text('Role')),
                        for (final t in topics) DataColumn(label: Text(t)),
                      ],
                      rows: [
                        for (final roleId in roleIds)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  c.roleLabel(
                                    roleId,
                                    fallback:
                                        c.matrix
                                            .firstWhereOrNull(
                                              (m) => m.roleId == roleId,
                                            )
                                            ?.roleName,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              for (final t in topics)
                                _matrixCell(context, c, roleId, t),
                            ],
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                const Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    _LegendItem(
                      icon: Icons.check_circle,
                      color: AppColors.success,
                      label: 'Mandatory',
                    ),
                    _LegendItem(
                      icon: Icons.lock_outline,
                      color: AppColors.error,
                      label: 'Roster gate enforced',
                    ),
                    _LegendItem(
                      icon: Icons.radio_button_unchecked,
                      color: AppColors.textMuted,
                      label: 'Optional',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    });
  }

  DataCell _matrixCell(
    BuildContext context,
    TrainingController c,
    String? roleId,
    String topic,
  ) {
    final row = c.matrixCell(roleId, topic);
    final VoidCallback? onTap =
        c.canManage
            ? () => _showMatrixDialog(
              context,
              c,
              existing: row,
              roleId: roleId,
              topic: topic,
            )
            : null;
    if (row == null) {
      return DataCell(
        const Text('—', style: TextStyle(color: AppColors.textMuted)),
        onTap: onTap,
      );
    }
    return DataCell(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            row.isMandatory ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 18,
            color: row.isMandatory ? AppColors.success : AppColors.textMuted,
          ),
          if (row.enforceRosterGate) ...[
            const SizedBox(width: 4),
            const Icon(Icons.lock_outline, size: 16, color: AppColors.error),
          ],
          if (row.refresherMonths != null) ...[
            const SizedBox(width: 6),
            Text(
              '${row.refresherMonths}m',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

Future<void> _showMatrixDialog(
  BuildContext context,
  TrainingController c, {
  TrainingMatrixRowOut? existing,
  String? roleId,
  String? topic,
}) async {
  final topicCtrl = TextEditingController(text: existing?.topic ?? topic ?? '');
  final monthsCtrl = TextEditingController(
    text: existing?.refresherMonths?.toString() ?? '',
  );
  var selectedRole = existing?.roleId ?? roleId ?? '';
  var mandatory = existing?.isMandatory ?? true;
  var gate = existing?.enforceRosterGate ?? false;
  final editing = existing != null;
  final lockCell = editing || (topic != null && topic.isNotEmpty);
  try {
    final action = await showDialog<String>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: Text(editing ? 'Edit requirement' : 'Add requirement'),
                  content: SizedBox(
                    width: 440,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<String>(
                            initialValue: selectedRole,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Role',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: '',
                                child: Text('All roles'),
                              ),
                              for (final r in c.roles)
                                DropdownMenuItem(
                                  value: r.id,
                                  child: Text(r.roleName),
                                ),
                            ],
                            onChanged:
                                lockCell
                                    ? null
                                    : (v) =>
                                        setState(() => selectedRole = v ?? ''),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: topicCtrl,
                            enabled: !lockCell,
                            decoration: const InputDecoration(
                              labelText: 'Topic',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Mandatory'),
                            value: mandatory,
                            onChanged: (v) => setState(() => mandatory = v),
                          ),
                          TextField(
                            controller: monthsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Refresher (months)',
                              helperText: 'Leave blank for no refresher',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Enforce roster gate'),
                            subtitle: const Text(
                              'Block rostering when this training is missing or expired.',
                            ),
                            value: gate,
                            onChanged: (v) => setState(() => gate = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    if (editing)
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, 'delete'),
                        child: const Text(
                          'Remove',
                          style: TextStyle(color: AppColors.error),
                        ),
                      ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (topicCtrl.text.trim().isEmpty) {
                          AppToast.error(
                            'Training matrix',
                            'Topic is required',
                          );
                          return;
                        }
                        Navigator.pop(ctx, 'save');
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
          ),
    );
    if (action == 'delete' && existing != null) {
      await c.deleteMatrixItem(existing);
    } else if (action == 'save') {
      final months = int.tryParse(monthsCtrl.text.trim());
      await c.saveMatrixItem(
        existing: existing,
        roleId: selectedRole.isEmpty ? null : selectedRole,
        topic: topicCtrl.text,
        isMandatory: mandatory,
        refresherMonths: months,
        enforceRosterGate: gate,
      );
    }
  } finally {
    topicCtrl.dispose();
    monthsCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// (b) Worker records + certificates + refresher alerts
// ---------------------------------------------------------------------------

class _RecordsTab extends StatelessWidget {
  const _RecordsTab({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final alerts = c.refresherAlerts;
      final visible = c.visibleRecords;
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
                      'Completed training per worker with certificates. '
                      'Refresher alerts show training expired or expiring '
                      'within ${TrainingController.refresherAlertDays} days.',
                ),
                if (alerts.isNotEmpty) ...[
                  QualityCard(
                    highlight: alerts.any((a) => a.isExpired()),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.notifications_active_outlined,
                              size: 18,
                              color: AppColors.error,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${alerts.length} refresher alert'
                              '${alerts.length == 1 ? '' : 's'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final a in alerts.take(5))
                          Text(
                            '${c.workerLabel(a.contractorId, fallback: a.contractorName)}'
                            ' · ${a.topic} · ${_expiryText(a)}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        if (alerts.length > 5)
                          Text(
                            '+ ${alerts.length - 5} more',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _WorkerFilter(
                      controller: c,
                      value: c.recordsWorkerFilter.value,
                      onChanged: c.setRecordsWorker,
                    ),
                    FilterChip(
                      label: const Text('Refresher alerts only'),
                      selected: c.refresherAlertsOnly.value,
                      onSelected: c.setRefresherAlertsOnly,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty && !c.isLoading.value)
                  const Text('No training records.')
                else
                  for (final r in visible) ...[
                    _RecordTile(record: r, controller: c),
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

String _expiryText(TrainingRecordOut r) {
  final days = r.daysUntilExpiry();
  if (days == null) return 'No expiry';
  if (days < 0) return 'Expired ${-days} day${days == -1 ? '' : 's'} ago';
  if (days == 0) return 'Expires today';
  return 'Expires in $days day${days == 1 ? '' : 's'}';
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record, required this.controller});

  final TrainingRecordOut record;
  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final c = controller;
    final expired = r.isExpired();
    final due = r.isRefresherDue(
      withinDays: TrainingController.refresherAlertDays,
    );
    final worker = c.workerLabel(r.contractorId, fallback: r.contractorName);
    return QualityCard(
      highlight: expired,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.topic,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              if (expired)
                const QualityPill(
                  label: 'Expired',
                  fg: AppColors.error,
                  bg: AppColors.errorBackground,
                  icon: Icons.warning_amber_rounded,
                )
              else if (due)
                const QualityPill(
                  label: 'Refresher due',
                  fg: QualityPill.amberFg,
                  bg: QualityPill.amberBg,
                )
              else
                QualityPill(
                  label: humanizeLabel(r.status),
                  fg: AppColors.success,
                  bg: AppColors.successBackground,
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            [
              worker,
              if (r.trainingProvider != null) r.trainingProvider!,
            ].join(' · '),
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          Text(
            'Completed ${_dateOrDash(r.completedOn)} · '
            '${r.effectiveExpiry == null ? 'No expiry' : 'Expires ${formatVisitDate(r.effectiveExpiry!)}'}'
            '${r.refresherMonths != null ? ' · ${r.refresherMonths}-month refresher' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (r.hasCertificate)
                OutlinedButton.icon(
                  onPressed:
                      () => c.openDocument(
                        r.certificateDocumentId!,
                        DocumentOwnerTypes.trainingRecord,
                      ),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('View certificate'),
                )
              else
                const Text(
                  'No certificate',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              if (c.canManage)
                OutlinedButton.icon(
                  onPressed: () => c.pickAndUploadCertificate(r.id),
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: Text(
                    r.hasCertificate
                        ? 'Replace certificate'
                        : 'Upload certificate',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showRecordDialog(
  BuildContext context,
  TrainingController c,
) async {
  final topicCtrl = TextEditingController();
  final providerCtrl = TextEditingController();
  final monthsCtrl = TextEditingController();
  String? worker;
  DateTime? completed;
  DateTime? expires;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Add training record'),
                  content: SizedBox(
                    width: 440,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _WorkerPicker(
                            controller: c,
                            value: worker,
                            onChanged: (v) => setState(() => worker = v),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: topicCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Topic',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          if (c.matrixTopics.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final t in c.matrixTopics.take(8))
                                  ActionChip(
                                    label: Text(
                                      t,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    onPressed:
                                        () =>
                                            setState(() => topicCtrl.text = t),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: providerCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Training provider',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Completed on',
                            valueText:
                                completed == null
                                    ? ''
                                    : formatVisitDate(completed!),
                            onTap: () async {
                              final p = await pickQualityDate(
                                ctx,
                                initial: completed,
                              );
                              if (p != null) setState(() => completed = p);
                            },
                            onClear: () => setState(() => completed = null),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: monthsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Refresher (months)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Expires on',
                            valueText:
                                expires == null
                                    ? ''
                                    : formatVisitDate(expires!),
                            onTap: () async {
                              final p = await pickQualityDate(
                                ctx,
                                initial: expires,
                              );
                              if (p != null) setState(() => expires = p);
                            },
                            onClear: () => setState(() => expires = null),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Upload the certificate from the record after saving.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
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
                        if (worker == null || topicCtrl.text.trim().isEmpty) {
                          AppToast.error(
                            'Training',
                            'Worker and topic are required',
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
    if (ok != true || worker == null) return;
    await c.createRecord(
      contractorId: worker!,
      topic: topicCtrl.text,
      trainingProvider: providerCtrl.text,
      completedOn: completed,
      expiresOn: expires,
      refresherMonths: int.tryParse(monthsCtrl.text.trim()),
    );
  } finally {
    topicCtrl.dispose();
    providerCtrl.dispose();
    monthsCtrl.dispose();
  }
}

/// Required worker picker for dialogs.
class _WorkerPicker extends StatelessWidget {
  const _WorkerPicker({
    required this.controller,
    required this.value,
    required this.onChanged,
  });

  final TrainingController controller;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Worker',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final w in controller.workers)
          DropdownMenuItem(
            value: w.id,
            child: Text(w.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

// ---------------------------------------------------------------------------
// (c) Gap report
// ---------------------------------------------------------------------------

class _GapsTab extends StatelessWidget {
  const _GapsTab({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final rows = c.visibleGaps;
      final reasons = c.gapReasons;
      final topics = c.matrixTopics;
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
                      'Workers missing, or with expired, training required by '
                      'their role. CSV export applies the worker, role and '
                      'topic filters.',
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _WorkerFilter(
                      controller: c,
                      value: c.gapWorkerFilter.value,
                      onChanged: c.setGapWorker,
                    ),
                    _SimpleFilter(
                      label: 'Role',
                      allLabel: 'All roles',
                      value: c.gapRoleFilter.value,
                      options: {for (final r in c.roles) r.id: r.roleName},
                      onChanged: c.setGapRole,
                    ),
                    _SimpleFilter(
                      label: 'Topic',
                      allLabel: 'All topics',
                      value: c.gapTopicFilter.value,
                      options: {for (final t in topics) t: t},
                      onChanged: c.setGapTopic,
                    ),
                    _SimpleFilter(
                      label: 'Reason',
                      allLabel: 'All reasons',
                      value: c.gapReasonFilter.value,
                      options: {for (final r in reasons) r: humanizeLabel(r)},
                      onChanged: c.setGapReason,
                    ),
                    TextButton(
                      onPressed: c.clearGapFilters,
                      child: const Text('Clear filters'),
                    ),
                    OutlinedButton.icon(
                      onPressed: c.isExporting.value ? null : c.exportGapsCsv,
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: const Text('Export CSV'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${rows.length} gap${rows.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                if (rows.isEmpty && !c.isLoading.value)
                  const Text('No training gaps for these filters.')
                else
                  for (final g in rows) ...[
                    _GapTile(gap: g, controller: c),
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

class _SimpleFilter extends StatelessWidget {
  const _SimpleFilter({
    required this.label,
    required this.allLabel,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String allLabel;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final hasValue = value.isEmpty || options.containsKey(value);
    return SizedBox(
      width: 200,
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label-$value-${options.length}'),
        initialValue: hasValue ? value : '',
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          DropdownMenuItem(value: '', child: Text(allLabel)),
          for (final e in options.entries)
            DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => onChanged(v ?? ''),
      ),
    );
  }
}

class _GapTile extends StatelessWidget {
  const _GapTile({required this.gap, required this.controller});

  final TrainingGapOut gap;
  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final g = gap;
    final worker = controller.workerLabel(
      g.contractorId,
      fallback: g.contractorName,
    );
    final expired = g.gapReason.toLowerCase().contains('expired');
    return QualityCard(
      highlight: expired,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  worker,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              QualityPill(
                label: humanizeLabel(g.gapReason),
                fg: expired ? AppColors.error : QualityPill.amberFg,
                bg: expired ? AppColors.errorBackground : QualityPill.amberBg,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            [
              g.topic,
              if (g.roleName != null) g.roleName!,
              g.isMandatory ? 'Mandatory' : 'Optional',
              if (g.enforceRosterGate) 'Roster gate',
            ].join(' · '),
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (g.lastCompletedOn != null || g.expiresOn != null) ...[
            const SizedBox(height: 4),
            Text(
              'Last completed ${_dateOrDash(g.lastCompletedOn)} · '
              'Expiry ${_dateOrDash(g.expiresOn)}',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// (d) Supervision sessions
// ---------------------------------------------------------------------------

class _SessionsTab extends StatelessWidget {
  const _SessionsTab({required this.controller});

  final TrainingController controller;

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
                      'Supervision sessions per worker, including competency '
                      'sign-off and when the next session is due.',
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _WorkerFilter(
                    controller: c,
                    value: c.sessionsWorkerFilter.value,
                    onChanged: c.setSessionsWorker,
                  ),
                ),
                const SizedBox(height: 12),
                if (c.sessions.isEmpty && !c.isLoading.value)
                  const Text('No supervision sessions logged.')
                else
                  for (final s in c.sessions) ...[
                    _SessionTile(session: s, controller: c),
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

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.controller});

  final SupervisionSessionOut session;
  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final c = controller;
    final overdue = s.isNextDueOverdue();
    return QualityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.workerLabel(s.contractorId, fallback: s.contractorName),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              if (s.competencySignoff)
                const QualityPill(
                  label: 'Competency signed off',
                  fg: AppColors.success,
                  bg: AppColors.successBackground,
                  icon: Icons.verified_outlined,
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            [
              _dateOrDash(s.sessionDate),
              if (s.sessionType != null) humanizeLabel(s.sessionType!),
              if (s.supervisorName != null) 'Supervisor ${s.supervisorName}',
            ].join(' · '),
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (s.notes != null) ...[
            const SizedBox(height: 6),
            Text(s.notes!, style: const TextStyle(fontSize: 13)),
          ],
          if (s.nextDueDate != null) ...[
            const SizedBox(height: 6),
            Text(
              'Next due ${formatVisitDate(s.nextDueDate!)}'
              '${overdue ? ' (overdue)' : ''}',
              style: TextStyle(
                fontSize: 12,
                color: overdue ? AppColors.error : AppColors.textMuted,
                fontWeight: overdue ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (s.documentId != null)
                OutlinedButton.icon(
                  onPressed:
                      () => c.openDocument(
                        s.documentId!,
                        DocumentOwnerTypes.supervisionLog,
                      ),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('View document'),
                ),
              if (c.canManage)
                OutlinedButton.icon(
                  onPressed: () => c.pickAndUploadSessionDocument(s.id),
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: Text(
                    s.documentId == null
                        ? 'Attach document'
                        : 'Replace document',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showSessionDialog(
  BuildContext context,
  TrainingController c,
) async {
  final notesCtrl = TextEditingController();
  String? worker =
      c.sessionsWorkerFilter.value.isEmpty
          ? null
          : c.sessionsWorkerFilter.value;
  var type = TrainingController.supervisionSessionTypes.first;
  var signoff = false;
  DateTime date = DateTime.now();
  DateTime? nextDue;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Log supervision session'),
                  content: SizedBox(
                    width: 440,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _WorkerPicker(
                            controller: c,
                            value: worker,
                            onChanged: (v) => setState(() => worker = v),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Session date',
                            valueText: formatVisitDate(date),
                            onTap: () async {
                              final p = await pickQualityDate(
                                ctx,
                                initial: date,
                              );
                              if (p != null) setState(() => date = p);
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: type,
                            decoration: const InputDecoration(
                              labelText: 'Session type',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final t
                                  in TrainingController.supervisionSessionTypes)
                                DropdownMenuItem(
                                  value: t,
                                  child: Text(humanizeLabel(t)),
                                ),
                            ],
                            onChanged: (v) => setState(() => type = v ?? type),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: notesCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Notes',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Competency signed off'),
                            value: signoff,
                            onChanged: (v) => setState(() => signoff = v),
                          ),
                          QualityPickerField(
                            label: 'Next session due',
                            valueText:
                                nextDue == null
                                    ? ''
                                    : formatVisitDate(nextDue!),
                            onTap: () async {
                              final p = await pickQualityDate(
                                ctx,
                                initial: nextDue,
                              );
                              if (p != null) setState(() => nextDue = p);
                            },
                            onClear: () => setState(() => nextDue = null),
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
                        if (worker == null) {
                          AppToast.error('Supervision', 'Select a worker');
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Log session'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true || worker == null) return;
    await c.createSession(
      contractorId: worker!,
      sessionDate: date,
      sessionType: type,
      notes: notesCtrl.text,
      competencySignoff: signoff,
      nextDueDate: nextDue,
    );
  } finally {
    notesCtrl.dispose();
  }
}
