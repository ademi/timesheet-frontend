import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/audit_cycles_controller.dart';
import '../data/models/audit_cycle_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

String _shortDate(DateTime? d) => d == null ? '—' : formatVisitDate(d);

/// App-relative public auditor path made absolute on web.
String auditorShareUrl(String token) {
  final path = '/auditor/$token';
  try {
    final base = Uri.base;
    if (base.scheme == 'http' || base.scheme == 'https') {
      return '${base.origin}$path';
    }
  } catch (_) {}
  return path;
}

class AuditCyclesView extends StatelessWidget {
  const AuditCyclesView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AuditCyclesController>();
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
            title: Text(detail?.typeLabel ?? 'Audit cycles'),
            actions: [
              if (detail == null && c.canManage)
                IconButton(
                  key: const Key('audit-cycles-add'),
                  tooltip: 'New audit cycle',
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showCycleDialog(context, c),
                  icon: const Icon(Icons.add),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed:
                    detail == null
                        ? c.loadCycles
                        : () => c.openCycle(detail.id),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Column(
            children: [
              if (c.isLoading.value ||
                  c.isSaving.value ||
                  c.isLoadingDetail.value ||
                  c.isGeneratingPacks.value)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child:
                    detail != null
                        ? _CycleDetail(
                          key: ValueKey('${detail.id}-${detail.updatedAt}'),
                          controller: c,
                          cycle: detail,
                        )
                        : _CycleList(controller: c),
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

class _CycleList extends StatelessWidget {
  const _CycleList({required this.controller});

  final AuditCyclesController controller;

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
                  'Plan verification, certification, mid-term and '
                  'recertification audits, track participant notification and '
                  'opt-outs, and keep corrective action plans together. Helps '
                  'maintain records commonly sampled in NDIS audits.',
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
                if (c.cycles.isEmpty && !c.isLoading.value)
                  QualityCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No audit cycles yet',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.canManage
                              ? 'Create a cycle to track the sample, '
                                  'participant opt-outs and any findings.'
                              : 'No audit cycles have been recorded for your '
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
                  for (final cycle in c.cycles) ...[
                    _CycleTile(
                      cycle: cycle,
                      onTap: () => c.openCycle(cycle.id),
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

class _CycleTile extends StatelessWidget {
  const _CycleTile({required this.cycle, required this.onTap});

  final AuditCycleOut cycle;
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
                  cycle.auditorOrg == null
                      ? cycle.typeLabel
                      : '${cycle.typeLabel} · ${cycle.auditorOrg}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              QualityPill(
                label: cycle.status.replaceAll('_', ' '),
                fg: cycle.isClosed ? AppColors.slate700 : AppColors.success,
                bg:
                    cycle.isClosed
                        ? AppColors.slate200
                        : AppColors.successBackground,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Stage 1 ${_shortDate(cycle.scheduledStage1At)} · '
            'Stage 2 ${_shortDate(cycle.scheduledStage2At)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          Text(
            'Sample period ${_shortDate(cycle.samplePeriodFrom)} – '
            '${_shortDate(cycle.samplePeriodTo)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (cycle.participantCount != null ||
              cycle.optedOutCount != null ||
              cycle.capCount != null) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (cycle.participantCount != null)
                  QualityPill(
                    label: '${cycle.participantCount} participants',
                    icon: Icons.people_outline,
                  ),
                if ((cycle.optedOutCount ?? 0) > 0)
                  QualityPill(
                    label: '${cycle.optedOutCount} opted out',
                    fg: QualityPill.amberFg,
                    bg: QualityPill.amberBg,
                  ),
                if (cycle.capCount != null)
                  QualityPill(
                    label: '${cycle.capCount} CAPs',
                    icon: Icons.assignment_late_outlined,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Create / edit cycle dialog
// ---------------------------------------------------------------------------

Future<void> _showCycleDialog(
  BuildContext context,
  AuditCyclesController controller, {
  AuditCycleOut? existing,
}) async {
  final orgCtrl = TextEditingController(text: existing?.auditorOrg ?? '');
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');
  var type = existing?.auditType ?? AuditCycleType.verification;
  DateTime? stage1 = existing?.scheduledStage1At?.toLocal();
  DateTime? stage2 = existing?.scheduledStage2At?.toLocal();
  DateTime? from = existing?.samplePeriodFrom?.toLocal();
  DateTime? to = existing?.samplePeriodTo?.toLocal();
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setState) {
              Widget dateField(
                String label,
                DateTime? value,
                ValueChanged<DateTime?> onChanged,
              ) => Padding(
                padding: const EdgeInsets.only(top: 12),
                child: QualityPickerField(
                  label: label,
                  valueText: value == null ? '' : _shortDate(value),
                  onTap: () async {
                    final d = await pickQualityDate(ctx, initial: value);
                    if (d != null) setState(() => onChanged(d));
                  },
                  onClear: () => setState(() => onChanged(null)),
                ),
              );
              return AlertDialog(
                title: Text(
                  existing == null ? 'New audit cycle' : 'Edit cycle',
                ),
                content: SizedBox(
                  width: 480,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: type,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Audit type',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final t in AuditCycleType.all)
                              DropdownMenuItem(
                                value: t,
                                child: Text(AuditCycleType.label(t)),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => type = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: orgCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Auditor organisation (optional)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        dateField('Stage 1', stage1, (v) => stage1 = v),
                        dateField('Stage 2', stage2, (v) => stage2 = v),
                        dateField('Sample period from', from, (v) => from = v),
                        dateField('Sample period to', to, (v) => to = v),
                        const SizedBox(height: 12),
                        TextField(
                          controller: notesCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Notes (optional)',
                            alignLabelWithHint: true,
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
                      if (from != null && to != null && to!.isBefore(from!)) {
                        AppToast.error(
                          'Audit cycle',
                          'Sample period end must be after the start',
                        );
                        return;
                      }
                      Navigator.pop(ctx, true);
                    },
                    child: Text(existing == null ? 'Create' : 'Save'),
                  ),
                ],
              );
            },
          ),
    );
    if (ok != true) return;
    if (existing == null) {
      await controller.createCycle(
        auditType: type,
        auditorOrg: orgCtrl.text,
        scheduledStage1At: stage1,
        scheduledStage2At: stage2,
        samplePeriodFrom: from,
        samplePeriodTo: to,
        notes: notesCtrl.text,
      );
    } else {
      await controller.patchSelectedCycle(
        AuditCycleRequests.create(
          auditType: type,
          auditorOrg: orgCtrl.text,
          scheduledStage1At: stage1,
          scheduledStage2At: stage2,
          samplePeriodFrom: from,
          samplePeriodTo: to,
          notes: notesCtrl.text,
        ),
      );
    }
  } finally {
    orgCtrl.dispose();
    notesCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// Detail
// ---------------------------------------------------------------------------

class _CycleDetail extends StatefulWidget {
  const _CycleDetail({
    super.key,
    required this.controller,
    required this.cycle,
  });

  final AuditCyclesController controller;
  final AuditCycleOut cycle;

  @override
  State<_CycleDetail> createState() => _CycleDetailState();
}

class _CycleDetailState extends State<_CycleDetail> {
  final _capsKey = GlobalKey();

  AuditCyclesController get c => widget.controller;
  AuditCycleOut get cycle => widget.cycle;

  void _maybeScrollToCaps() {
    if (!c.scrollToCaps.value || c.isLoadingDetail.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _capsKey.currentContext;
      if (ctx == null || !c.scrollToCaps.value) return;
      c.scrollToCaps.value = false;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 250),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      _maybeScrollToCaps();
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
                _InfoSection(controller: c, cycle: cycle),
                const SizedBox(height: 24),
                _SampleSizeSection(controller: c),
                const SizedBox(height: 24),
                _ParticipantsSection(controller: c),
                const SizedBox(height: 24),
                KeyedSubtree(key: _capsKey, child: _CapsSection(controller: c)),
                if (c.canViewShareLinks) ...[
                  const SizedBox(height: 24),
                  _ShareLinksSection(controller: c),
                ],
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actions = const []});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(title, style: Get.textTheme.titleMedium)),
          ...actions,
        ],
      ),
    );
  }
}

// --- Cycle info -------------------------------------------------------------

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.controller, required this.cycle});

  final AuditCyclesController controller;
  final AuditCycleOut cycle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Cycle',
          actions: [
            if (controller.canManage)
              TextButton.icon(
                onPressed:
                    controller.isSaving.value
                        ? null
                        : () => _showCycleDialog(
                          context,
                          controller,
                          existing: cycle,
                        ),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
          ],
        ),
        QualityCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              QualityLabeledValue(label: 'Audit type', value: cycle.typeLabel),
              QualityLabeledValue(
                label: 'Auditor',
                value: cycle.auditorOrg ?? '',
              ),
              QualityLabeledValue(label: 'Status', value: cycle.status),
              QualityLabeledValue(
                label: 'Stage 1',
                value: _shortDate(cycle.scheduledStage1At),
              ),
              QualityLabeledValue(
                label: 'Stage 2',
                value: _shortDate(cycle.scheduledStage2At),
              ),
              QualityLabeledValue(
                label: 'Sample period',
                value:
                    '${_shortDate(cycle.samplePeriodFrom)} – '
                    '${_shortDate(cycle.samplePeriodTo)}',
              ),
              if (cycle.notes != null)
                QualityLabeledValue(label: 'Notes', value: cycle.notes!),
            ],
          ),
        ),
      ],
    );
  }
}

// --- Sample size ------------------------------------------------------------

class _SampleSizeSection extends StatefulWidget {
  const _SampleSizeSection({required this.controller});

  final AuditCyclesController controller;

  @override
  State<_SampleSizeSection> createState() => _SampleSizeSectionState();
}

class _SampleSizeSectionState extends State<_SampleSizeSection> {
  final _popCtrl = TextEditingController();

  AuditCyclesController get c => widget.controller;

  @override
  void dispose() {
    _popCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final s = c.sampleSize.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeader(title: 'Sample size'),
          QualityCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Participants who opted out are excluded from the eligible '
                  'population. Currently ${c.eligiblePopulation} eligible.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    SizedBox(
                      width: 160,
                      child: TextField(
                        key: const Key('sample-population-field'),
                        controller: _popCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          labelText: 'Population',
                          hintText: '${c.eligiblePopulation}',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed:
                          c.isLoadingSampleSize.value
                              ? null
                              : () => c.loadSampleSize(
                                population: int.tryParse(_popCtrl.text.trim()),
                              ),
                      child: const Text('Estimate'),
                    ),
                  ],
                ),
                if (s != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Recommended sample: ${s.recommendedSampleSize} '
                    'of ${s.population}',
                    key: const Key('sample-size-result'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    c.sampleDisclaimer,
                    key: const Key('sample-size-disclaimer'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

// --- Participants / opt-outs -----------------------------------------------

class _ParticipantsSection extends StatelessWidget {
  const _ParticipantsSection({required this.controller});

  final AuditCyclesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final people = c.participants.toList(growable: false);
      final sampled = c.sampledParticipants.length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeader(
            title: 'Participants & opt-outs',
            actions: [
              if (c.canManage && c.canPickClients)
                FilledButton.tonalIcon(
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showAddParticipantsDialog(context, c),
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: const Text('Add'),
                ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              QualityPill(
                label: '${people.length} on cycle',
                icon: Icons.people_outline,
              ),
              QualityPill(
                label: '${c.notifiedCount} notified',
                icon: Icons.mark_email_read_outlined,
              ),
              if (c.optedOutCount > 0)
                QualityPill(
                  label: '${c.optedOutCount} opted out',
                  fg: QualityPill.amberFg,
                  bg: QualityPill.amberBg,
                ),
              QualityPill(
                label: '$sampled in sample',
                icon: Icons.fact_check_outlined,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (people.isEmpty)
            QualityCard(
              child: Text(
                c.canManage
                    ? 'No participants yet. Add the participants being '
                        'notified about this audit.'
                    : 'No participants recorded for this cycle.',
                style: const TextStyle(color: AppColors.textMuted),
              ),
            )
          else
            for (final p in people) ...[
              _ParticipantTile(controller: c, participant: p),
              const SizedBox(height: 6),
            ],
          if (c.canGeneratePacks) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const Key('generate-sample-packs'),
                onPressed:
                    c.isGeneratingPacks.value || sampled == 0
                        ? null
                        : () => c.generatePacksForSelected(),
                icon: const Icon(Icons.inventory_2_outlined, size: 18),
                label: Text(
                  sampled == 0
                      ? 'Generate sample packs'
                      : 'Generate sample packs ($sampled)',
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Creates one evidence pack per sampled participant who has not '
              'opted out, using the cycle sample period.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
          if (c.packResults.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final r in c.packResults) ...[
              QualityCard(
                child: Row(
                  children: [
                    Icon(
                      r.ok ? Icons.check_circle_outline : Icons.error_outline,
                      size: 18,
                      color: r.ok ? AppColors.success : AppColors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${c.participantName(r.participant)} — '
                        '${r.ok ? 'pack ${r.pack!.status}' : r.errorMessage}',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
            ],
            TextButton.icon(
              onPressed: c.openEvidencePacks,
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Open evidence packs'),
            ),
          ],
        ],
      );
    });
  }
}

class _ParticipantTile extends StatelessWidget {
  const _ParticipantTile({required this.controller, required this.participant});

  final AuditCyclesController controller;
  final AuditCycleParticipantOut participant;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = participant;
    final busy = c.isSaving.value;
    return QualityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.participantName(p),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (p.optedOut)
                const QualityPill(
                  label: 'Opted out',
                  fg: QualityPill.amberFg,
                  bg: QualityPill.amberBg,
                )
              else if (p.selectedInSample)
                const QualityPill(
                  label: 'In sample',
                  fg: AppColors.success,
                  bg: AppColors.successBackground,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            p.isNotified
                ? 'Notified ${_shortDate(p.notifiedAt)}'
                    '${p.method == null ? '' : ' · ${AuditNotifyMethod.label(p.method!)}'}'
                : 'Not yet notified',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (c.canManage) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!p.isNotified)
                  OutlinedButton.icon(
                    onPressed:
                        busy ? null : () => _showNotifyDialog(context, c, p),
                    icon: const Icon(Icons.mark_email_read_outlined, size: 16),
                    label: const Text('Mark notified'),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      key: Key('opt-out-${p.id}'),
                      value: p.optedOut,
                      onChanged: busy ? null : (v) => c.setOptedOut(p, v),
                    ),
                    const Text('Opted out'),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      key: Key('sample-${p.id}'),
                      value: p.selectedInSample,
                      onChanged:
                          busy || p.optedOut
                              ? null
                              : (v) => c.setSelected(p, v ?? false),
                    ),
                    const Text('In sample'),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _showNotifyDialog(
  BuildContext context,
  AuditCyclesController c,
  AuditCycleParticipantOut p,
) async {
  var method = AuditNotifyMethod.email;
  final ok = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => StatefulBuilder(
          builder:
              (ctx, setState) => AlertDialog(
                title: Text('Notified: ${c.participantName(p)}'),
                content: DropdownButtonFormField<String>(
                  initialValue: method,
                  decoration: const InputDecoration(
                    labelText: 'How were they notified?',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final m in AuditNotifyMethod.all)
                      DropdownMenuItem(
                        value: m,
                        child: Text(AuditNotifyMethod.label(m)),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => method = v);
                  },
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Mark notified'),
                  ),
                ],
              ),
        ),
  );
  if (ok == true) await c.markNotified(p, method: method);
}

Future<void> _showAddParticipantsDialog(
  BuildContext context,
  AuditCyclesController c,
) async {
  await c.loadClients();
  if (!context.mounted) return;
  final chosen = <String>{};
  final ok = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => StatefulBuilder(
          builder: (ctx, setState) {
            final options = c.addableClients;
            return AlertDialog(
              title: const Text('Add participants'),
              content: SizedBox(
                width: 420,
                height: 360,
                child:
                    options.isEmpty
                        ? const Center(
                          child: Text('No more participants to add.'),
                        )
                        : ListView(
                          children: [
                            for (final client in options)
                              CheckboxListTile(
                                dense: true,
                                value: chosen.contains(client.id),
                                title: Text(client.fullName),
                                onChanged:
                                    (v) => setState(() {
                                      if (v == true) {
                                        chosen.add(client.id);
                                      } else {
                                        chosen.remove(client.id);
                                      }
                                    }),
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
                  onPressed:
                      chosen.isEmpty ? null : () => Navigator.pop(ctx, true),
                  child: Text('Add (${chosen.length})'),
                ),
              ],
            );
          },
        ),
  );
  if (ok == true) await c.addParticipants(chosen.toList());
}

// --- CAPs -------------------------------------------------------------------

class _CapsSection extends StatelessWidget {
  const _CapsSection({required this.controller});

  final AuditCyclesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final list = c.caps.toList(growable: false);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeader(
            title: 'Corrective action plans (CAPs)',
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Export CAPs',
                icon: const Icon(Icons.download_outlined),
                onSelected: (f) => c.exportCaps(format: f),
                itemBuilder:
                    (_) => const [
                      PopupMenuItem(value: 'csv', child: Text('Export CSV')),
                      PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
                    ],
              ),
              if (c.canManage)
                FilledButton.tonalIcon(
                  key: const Key('caps-add'),
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showCapDialog(context, c),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Log finding'),
                ),
            ],
          ),
          if (list.isEmpty)
            const QualityCard(
              child: Text(
                'No findings logged for this cycle.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          else
            for (final cap in list) ...[
              _CapTile(controller: c, cap: cap),
              const SizedBox(height: 6),
            ],
        ],
      );
    });
  }
}

class _CapTile extends StatelessWidget {
  const _CapTile({required this.controller, required this.cap});

  final AuditCyclesController controller;
  final CapOut cap;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final busy = c.isSaving.value;
    return QualityCard(
      highlight: cap.isOverdue(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              QualityPill(
                label: CapFindingRating.label(cap.findingRating),
                fg: cap.isMajor ? AppColors.error : QualityPill.amberFg,
                bg:
                    cap.isMajor
                        ? AppColors.errorBackground
                        : QualityPill.amberBg,
              ),
              QualityPill(
                label: CapStatus.label(
                  cap.isClosed ? CapStatus.closed : cap.status,
                ),
              ),
              if (cap.isOverdue())
                const QualityPill(
                  label: 'Overdue',
                  fg: AppColors.error,
                  bg: AppColors.errorBackground,
                ),
              if (cap.standardCode != null)
                QualityPill(label: cap.standardCode!, icon: Icons.rule),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            cap.findingDescription ?? '—',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (cap.rootCause != null)
            Text(
              'Root cause: ${cap.rootCause}',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          if (cap.actionPlan != null)
            Text(
              'Action: ${cap.actionPlan}',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          const SizedBox(height: 4),
          Text(
            'Due ${_shortDate(cap.dueDate)}'
            '${cap.ownerName != null ? ' · Owner ${cap.ownerName}' : ''}'
            '${cap.closedAt != null ? ' · Closed ${_shortDate(cap.closedAt)}' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (cap.evidenceDocumentId != null)
                OutlinedButton.icon(
                  onPressed: () => c.openCapEvidence(cap),
                  icon: const Icon(Icons.description_outlined, size: 16),
                  label: const Text('Closure evidence'),
                ),
              if (cap.ciActionId != null)
                OutlinedButton.icon(
                  onPressed: c.openCiRegister,
                  icon: const Icon(Icons.insights_outlined, size: 16),
                  label: const Text('View CI action'),
                ),
              if (c.canManage && !cap.isClosed) ...[
                OutlinedButton.icon(
                  onPressed:
                      busy
                          ? null
                          : () async {
                            final d = await pickQualityDate(
                              context,
                              initial: cap.dueDate?.toLocal(),
                            );
                            if (d != null) await c.updateCapDueDate(cap, d);
                          },
                  icon: const Icon(Icons.event_outlined, size: 16),
                  label: const Text('Due date'),
                ),
                if (cap.ciActionId == null)
                  OutlinedButton.icon(
                    onPressed: () => c.openCreateCiAction(cap),
                    icon: const Icon(Icons.add_task, size: 16),
                    label: const Text('Create CI action'),
                  ),
                if (c.canUploadDocument)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => c.uploadCapEvidence(cap),
                    icon: const Icon(Icons.upload_file, size: 16),
                    label: const Text('Upload evidence'),
                  ),
                if (c.canUploadDocument)
                  FilledButton.icon(
                    onPressed:
                        busy
                            ? null
                            : () => c.uploadCapEvidence(cap, close: true),
                    icon: const Icon(Icons.task_alt, size: 16),
                    label: const Text('Close with evidence'),
                  ),
                TextButton(
                  onPressed:
                      busy ? null : () => c.setCapStatus(cap, CapStatus.closed),
                  child: const Text('Close'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showCapDialog(
  BuildContext context,
  AuditCyclesController c,
) async {
  final descCtrl = TextEditingController();
  final codeCtrl = TextEditingController();
  final rootCtrl = TextEditingController();
  final planCtrl = TextEditingController();
  var rating = CapFindingRating.minor;
  // Pre-filled from tenant config (`cap_default_due_days`); never hard-coded.
  DateTime? due = c.defaultCapDueDate();
  var assignToMe = false;
  var createCi = false;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Log audit finding'),
                  content: SizedBox(
                    width: 480,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<String>(
                            initialValue: rating,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Finding rating',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final r in CapFindingRating.all)
                                DropdownMenuItem(
                                  value: r,
                                  child: Text(CapFindingRating.label(r)),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => rating = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: codeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Standard code (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: descCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Finding',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: rootCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Root cause (optional)',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: planCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Action plan (optional)',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Due date',
                            valueText: due == null ? '' : _shortDate(due),
                            onTap: () async {
                              final d = await pickQualityDate(
                                ctx,
                                initial: due,
                              );
                              if (d != null) setState(() => due = d);
                            },
                            onClear: () => setState(() => due = null),
                          ),
                          if (c.capDefaultDueDays != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Defaults to ${c.capDefaultDueDays} days from '
                                'today (tenant setting).',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          if (c.currentUserId != null)
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: assignToMe,
                              title: const Text('Assign to me'),
                              onChanged:
                                  (v) =>
                                      setState(() => assignToMe = v ?? false),
                            ),
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: createCi,
                            title: const Text(
                              'Also open a continuous-improvement action',
                            ),
                            onChanged:
                                (v) => setState(() => createCi = v ?? false),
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
                        if (descCtrl.text.trim().isEmpty) {
                          AppToast.error('CAP', 'Describe the finding');
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Log finding'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    await c.createCap(
      findingRating: rating,
      findingDescription: descCtrl.text,
      standardCode: codeCtrl.text,
      rootCause: rootCtrl.text,
      actionPlan: planCtrl.text,
      assignToMe: assignToMe,
      dueDate: due,
      createCiAction: createCi,
    );
  } finally {
    descCtrl.dispose();
    codeCtrl.dispose();
    rootCtrl.dispose();
    planCtrl.dispose();
  }
}

// --- Share links ------------------------------------------------------------

class _ShareLinksSection extends StatelessWidget {
  const _ShareLinksSection({required this.controller});

  final AuditCyclesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final links = c.shareLinks.toList(growable: false);
      return Column(
        key: const Key('share-links-section'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeader(
            title: 'External auditor links',
            actions: [
              if (c.canMintShare)
                FilledButton.tonalIcon(
                  key: const Key('share-link-mint'),
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showMintDialog(context, c),
                  icon: const Icon(Icons.link, size: 18),
                  label: const Text('Create link'),
                ),
            ],
          ),
          const Text(
            'Time-limited, passcode-protected, read-only view of this cycle’s '
            'sampled participants (opted-out participants are never included). '
            'Every view is logged.',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          if (links.isEmpty)
            const QualityCard(
              child: Text(
                'No links created for this cycle.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          else
            for (final l in links) ...[
              QualityCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.label ??
                                'Link created ${_shortDate(l.createdAt)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            'Expires ${_shortDate(l.expiresAt)}'
                            '${l.maxUses != null ? ' · ${l.useCount ?? 0}/${l.maxUses} uses' : ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    QualityPill(
                      label:
                          l.isRevoked
                              ? 'Revoked'
                              : l.isExpired()
                              ? 'Expired'
                              : l.isExhausted
                              ? 'Used up'
                              : 'Active',
                      fg: l.isActive() ? AppColors.success : AppColors.slate700,
                      bg:
                          l.isActive()
                              ? AppColors.successBackground
                              : AppColors.slate200,
                    ),
                    if (c.canMintShare && l.isActive())
                      TextButton(
                        onPressed:
                            c.isSaving.value
                                ? null
                                : () => _confirmRevoke(context, c, l),
                        child: const Text('Revoke'),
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

Future<void> _confirmRevoke(
  BuildContext context,
  AuditCyclesController c,
  AuditorShareLinkOut link,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          title: const Text('Revoke link?'),
          content: const Text(
            'The auditor will lose access immediately. This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Revoke'),
            ),
          ],
        ),
  );
  if (ok == true) await c.revokeShareLink(link);
}

Future<void> _showMintDialog(
  BuildContext context,
  AuditCyclesController c,
) async {
  final labelCtrl = TextEditingController();
  final usesCtrl = TextEditingController();
  DateTime? expires = DateTime.now().add(const Duration(days: 7));
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Create auditor link'),
                  content: SizedBox(
                    width: 440,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: labelCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Label (optional)',
                              hintText: 'e.g. Stage 2 auditor',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Expires',
                            valueText:
                                expires == null ? '' : _shortDate(expires),
                            onTap: () async {
                              final d = await pickQualityDate(
                                ctx,
                                initial: expires,
                                first: DateTime.now(),
                              );
                              if (d != null) {
                                setState(
                                  () =>
                                      expires = DateTime(
                                        d.year,
                                        d.month,
                                        d.day,
                                        23,
                                        59,
                                      ),
                                );
                              }
                            },
                            onClear: () => setState(() => expires = null),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: usesCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Max views (optional)',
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
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Create link'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    final result = await c.mintShareLink(
      expiresAt: expires,
      maxUses: int.tryParse(usesCtrl.text.trim()),
      label: labelCtrl.text,
    );
    if (result == null || !context.mounted) return;
    await _showMintResult(context, result);
  } finally {
    labelCtrl.dispose();
    usesCtrl.dispose();
  }
}

/// Shows token + passcode once — they cannot be retrieved afterwards.
Future<void> _showMintResult(
  BuildContext context,
  AuditorShareCreateResult result,
) {
  final url = result.url ?? auditorShareUrl(result.token);
  Widget copyRow(String label, String value, {Key? key}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        Row(
          children: [
            Expanded(child: SelectableText(value, key: key)),
            IconButton(
              tooltip: 'Copy',
              icon: const Icon(Icons.copy, size: 18),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                AppToast.success('Copied', label);
              },
            ),
          ],
        ),
      ],
    ),
  );
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder:
        (ctx) => AlertDialog(
          title: const Text('Share this securely'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const QualityCard(
                    highlight: true,
                    child: Text(
                      'The link and passcode are shown once. Copy them now — '
                      'they cannot be retrieved later. Send the passcode '
                      'separately from the link.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  copyRow('Link', url, key: const Key('share-result-url')),
                  copyRow(
                    'Passcode',
                    result.passcode,
                    key: const Key('share-result-passcode'),
                  ),
                  Text(
                    'Expires ${_shortDate(result.link.expiresAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('I have copied them'),
            ),
          ],
        ),
  );
}
