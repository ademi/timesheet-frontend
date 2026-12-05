import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/emergency_plans_controller.dart';
import '../data/models/emergency_plan_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

String _shortDate(DateTime? d) => d == null ? '—' : formatVisitDate(d);

class EmergencyPlansView extends StatelessWidget {
  const EmergencyPlansView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<EmergencyPlansController>();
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
            title: const Text('Emergency & disaster plans'),
            actions: [
              if (detail == null && c.canManage)
                IconButton(
                  tooltip: 'Add plan',
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showCreateDialog(context, c),
                  icon: const Icon(Icons.add),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed:
                    detail == null ? c.refreshAll : () => c.openPlan(detail.id),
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
                        ? _PlanDetail(
                          key: ValueKey('${detail.id}-${detail.updatedAt}'),
                          controller: c,
                          plan: detail,
                        )
                        : _PlanList(controller: c),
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
  const _ReviewPill({required this.plan});

  final EmergencyPlanOut plan;

  @override
  Widget build(BuildContext context) {
    switch (plan.reviewState()) {
      case EmergencyPlanReviewState.overdue:
        return const QualityPill(
          label: 'Review overdue',
          fg: AppColors.error,
          bg: AppColors.errorBackground,
        );
      case EmergencyPlanReviewState.dueSoon:
        return const QualityPill(
          label: 'Review due soon',
          fg: QualityPill.amberFg,
          bg: QualityPill.amberBg,
        );
      case EmergencyPlanReviewState.ok:
        return const QualityPill(
          label: 'Review on track',
          fg: AppColors.success,
          bg: AppColors.successBackground,
        );
      case EmergencyPlanReviewState.notSet:
        return const QualityPill(label: 'No review date');
    }
  }
}

class _PlanList extends StatelessWidget {
  const _PlanList({required this.controller});

  final EmergencyPlansController controller;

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
                  'Organisation, site and SIL-house emergency and disaster '
                  'plans, with review dates, last test dates and worker / '
                  'participant acknowledgements.',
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
                      key: ValueKey('scope-${c.scopeFilter.value}'),
                      initialValue: c.scopeFilter.value,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Scope',
                        border: OutlineInputBorder(),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All scopes'),
                        ),
                        for (final s in EmergencyPlanScope.all)
                          DropdownMenuItem<String?>(
                            value: s,
                            child: Text(EmergencyPlanScope.label(s)),
                          ),
                      ],
                      onChanged: c.setScopeFilter,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (c.plans.isEmpty && !c.isLoading.value)
                  QualityCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No emergency plans yet',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.canManage
                              ? 'Upload an organisation, site or SIL-house '
                                  'plan to start tracking reviews, tests and '
                                  'acknowledgements.'
                              : 'Nothing has been published for your '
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
                  for (final p in c.plans) ...[
                    _PlanTile(
                      plan: p,
                      scopeText: _scopeText(c, p),
                      onTap: () => c.openPlan(p.id),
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

String _scopeText(EmergencyPlansController c, EmergencyPlanOut p) {
  if (p.scopeLabel?.trim().isNotEmpty == true) return p.scopeDisplay;
  if (p.scope == EmergencyPlanScope.silHouse) {
    final name = c.houseName(p.scopeId);
    if (name != null) return '${EmergencyPlanScope.label(p.scope)} · $name';
  }
  return p.scopeDisplay;
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.plan,
    required this.scopeText,
    required this.onTap,
  });

  final EmergencyPlanOut plan;
  final String scopeText;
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
                  plan.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              _ReviewPill(plan: plan),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            scopeText,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!plan.isActive) QualityPill(label: plan.status),
              if (plan.documentId == null)
                const QualityPill(label: 'No document', icon: Icons.warning),
              if (plan.ackCount != null)
                QualityPill(
                  label: '${plan.ackCount} ack${plan.ackCount == 1 ? '' : 's'}',
                  icon: Icons.verified_outlined,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Review due ${_shortDate(plan.reviewDueDate)} · '
            'Last tested ${_shortDate(plan.lastTestedOn)}',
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
  EmergencyPlansController controller,
) async {
  final titleCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final scopeIdCtrl = TextEditingController();
  var scope = EmergencyPlanScope.org;
  String? houseId;
  DateTime? reviewDue;
  DateTime? lastTested;
  PlatformFile? file;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Add emergency plan'),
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
                            initialValue: scope,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Scope',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final s in EmergencyPlanScope.all)
                                DropdownMenuItem(
                                  value: s,
                                  child: Text(EmergencyPlanScope.label(s)),
                                ),
                            ],
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                scope = v;
                                houseId = null;
                                scopeIdCtrl.clear();
                              });
                            },
                          ),
                          if (scope == EmergencyPlanScope.silHouse) ...[
                            const SizedBox(height: 12),
                            if (controller.houses.isNotEmpty)
                              DropdownButtonFormField<String>(
                                initialValue: houseId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'SIL house',
                                  border: OutlineInputBorder(),
                                ),
                                items: [
                                  for (final h in controller.houses)
                                    DropdownMenuItem(
                                      value: h.id,
                                      child: Text(h.name),
                                    ),
                                ],
                                onChanged: (v) => setState(() => houseId = v),
                              )
                            else
                              TextField(
                                controller: scopeIdCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'SIL house id',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                          ],
                          if (scope == EmergencyPlanScope.site) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: scopeIdCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Site id',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: descCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Notes (optional)',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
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
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Last tested',
                            valueText:
                                lastTested == null
                                    ? ''
                                    : _shortDate(lastTested),
                            onTap: () async {
                              final d = await pickQualityDate(
                                ctx,
                                initial: lastTested,
                                last: DateTime.now(),
                              );
                              if (d != null) setState(() => lastTested = d);
                            },
                            onClear: () => setState(() => lastTested = null),
                          ),
                          if (controller.canUploadDocument) ...[
                            const SizedBox(height: 12),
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
                              label: Text(file?.name ?? 'Attach plan document'),
                            ),
                          ],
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
                          AppToast.error('Emergency plan', 'Title is required');
                          return;
                        }
                        final err = controller.validateScope(
                          scope,
                          houseId ?? scopeIdCtrl.text,
                        );
                        if (err != null) {
                          AppToast.error('Emergency plan', err);
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Add plan'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    await controller.createPlan(
      title: titleCtrl.text,
      scope: scope,
      scopeId:
          scope == EmergencyPlanScope.org
              ? null
              : (houseId ?? scopeIdCtrl.text),
      description: descCtrl.text,
      reviewDueDate: reviewDue,
      lastTestedOn: lastTested,
      file: file,
    );
  } finally {
    titleCtrl.dispose();
    descCtrl.dispose();
    scopeIdCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// Detail
// ---------------------------------------------------------------------------

class _PlanDetail extends StatefulWidget {
  const _PlanDetail({super.key, required this.controller, required this.plan});

  final EmergencyPlansController controller;
  final EmergencyPlanOut plan;

  @override
  State<_PlanDetail> createState() => _PlanDetailState();
}

class _PlanDetailState extends State<_PlanDetail> {
  DateTime? _reviewDue;
  DateTime? _lastTested;

  EmergencyPlansController get c => widget.controller;
  EmergencyPlanOut get plan => widget.plan;

  @override
  void initState() {
    super.initState();
    _reviewDue = plan.reviewDueDate?.toLocal();
    _lastTested = plan.lastTestedOn?.toLocal();
  }

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> onChanged, {
    DateTime? last,
  }) {
    return QualityPickerField(
      label: label,
      valueText: value == null ? '' : _shortDate(value),
      onTap:
          c.canManage
              ? () async {
                final d = await pickQualityDate(
                  context,
                  initial: value,
                  last: last,
                );
                if (d != null) setState(() => onChanged(d));
              }
              : null,
      onClear: c.canManage ? () => setState(() => onChanged(null)) : null,
    );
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
                    child: Text(plan.title, style: Get.textTheme.titleLarge),
                  ),
                  _ReviewPill(plan: plan),
                ],
              ),
              const SizedBox(height: 8),
              QualityCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QualityLabeledValue(
                      label: 'Scope',
                      value: _scopeText(c, plan),
                    ),
                    if (plan.description?.isNotEmpty == true)
                      QualityLabeledValue(
                        label: 'Notes',
                        value: plan.description!,
                      ),
                    QualityLabeledValue(label: 'Status', value: plan.status),
                    if (plan.version != null)
                      QualityLabeledValue(
                        label: 'Version',
                        value: plan.version!,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('Review & testing', style: Get.textTheme.titleMedium),
              const SizedBox(height: 8),
              _dateField('Review due', _reviewDue, (v) => _reviewDue = v),
              const SizedBox(height: 12),
              _dateField(
                'Last tested',
                _lastTested,
                (v) => _lastTested = v,
                last: DateTime.now(),
              ),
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
                                reviewDueDate: _reviewDue,
                                lastTestedOn: _lastTested,
                              ),
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Save dates'),
                    ),
                  if (plan.documentId != null)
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
                        plan.documentId == null
                            ? 'Upload document'
                            : 'Replace document',
                      ),
                    ),
                  if (canEdit && plan.isActive)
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
// Acknowledgements
// ---------------------------------------------------------------------------

class _AckSection extends StatelessWidget {
  const _AckSection({required this.controller});

  final EmergencyPlansController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final workerAcks = c.ackCountFor(EmergencyAckSubjectType.worker);
      final participantAcks = c.ackCountFor(
        EmergencyAckSubjectType.participant,
      );
      final missingWorkers = c.workersMissingAck;
      final missingParticipants = c.participantsMissingAck;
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
                label: '$workerAcks worker${workerAcks == 1 ? '' : 's'}',
                icon: Icons.badge_outlined,
              ),
              QualityPill(
                label:
                    '$participantAcks participant${participantAcks == 1 ? '' : 's'}',
                icon: Icons.person_outline,
              ),
              if (c.workers.isNotEmpty && missingWorkers.isNotEmpty)
                QualityPill(
                  label: '${missingWorkers.length} workers pending',
                  fg: QualityPill.amberFg,
                  bg: QualityPill.amberBg,
                ),
              if (c.participants.isNotEmpty && missingParticipants.isNotEmpty)
                QualityPill(
                  label: '${missingParticipants.length} participants pending',
                  fg: QualityPill.amberFg,
                  bg: QualityPill.amberBg,
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (c.isLoadingAcks.value)
            const LinearProgressIndicator(minHeight: 2)
          else if (c.acks.isEmpty)
            const QualityCard(
              child: Text(
                'No acknowledgements recorded yet.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          else
            for (final a in c.acks) ...[
              QualityCard(
                child: Row(
                  children: [
                    Icon(
                      a.isWorker ? Icons.badge_outlined : Icons.person_outline,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.subjectName ??
                                c.subjectName(a.subjectType, a.subjectId) ??
                                a.subjectId,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${EmergencyAckSubjectType.label(a.subjectType)} · '
                            '${EmergencyAckMethod.label(a.method)} · '
                            '${formatVisitDateTime(a.acknowledgedAt)}',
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
              ),
              const SizedBox(height: 6),
            ],
        ],
      );
    });
  }
}

Future<void> _showAckDialog(
  BuildContext context,
  EmergencyPlansController c,
) async {
  var subjectType = EmergencyAckSubjectType.worker;
  var method = EmergencyAckMethod.inApp;
  String? subjectId;
  final idCtrl = TextEditingController();
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setState) {
              final options =
                  subjectType == EmergencyAckSubjectType.worker
                      ? c.workers
                      : c.participants;
              return AlertDialog(
                title: const Text('Record acknowledgement'),
                content: SizedBox(
                  width: 440,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: subjectType,
                        decoration: const InputDecoration(
                          labelText: 'Who',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final t in EmergencyAckSubjectType.all)
                            DropdownMenuItem(
                              value: t,
                              child: Text(EmergencyAckSubjectType.label(t)),
                            ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            subjectType = v;
                            subjectId = null;
                            idCtrl.clear();
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      if (options.isNotEmpty)
                        DropdownButtonFormField<String>(
                          key: ValueKey('subject-$subjectType'),
                          initialValue: subjectId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: EmergencyAckSubjectType.label(
                              subjectType,
                            ),
                            border: const OutlineInputBorder(),
                          ),
                          items: [
                            for (final o in options)
                              DropdownMenuItem(
                                value: o.id,
                                child: Text(o.name),
                              ),
                          ],
                          onChanged: (v) => setState(() => subjectId = v),
                        )
                      else
                        TextField(
                          controller: idCtrl,
                          decoration: InputDecoration(
                            labelText:
                                '${EmergencyAckSubjectType.label(subjectType)} id',
                            border: const OutlineInputBorder(),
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
                          for (final m in EmergencyAckMethod.all)
                            DropdownMenuItem(
                              value: m,
                              child: Text(EmergencyAckMethod.label(m)),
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
                      final id = subjectId ?? idCtrl.text.trim();
                      if (id.isEmpty) {
                        AppToast.error(
                          'Acknowledgement',
                          'Choose who is acknowledging',
                        );
                        return;
                      }
                      subjectId = id;
                      Navigator.pop(ctx, true);
                    },
                    child: const Text('Record'),
                  ),
                ],
              );
            },
          ),
    );
    if (ok != true || subjectId == null) return;
    await c.recordAck(
      subjectType: subjectType,
      subjectId: subjectId!,
      method: method,
    );
  } finally {
    idCtrl.dispose();
  }
}
