import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/restrictive_practices_controller.dart';
import '../data/models/restrictive_practice_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

const _rpDisclaimer =
    'Records help evidence your restrictive practice authorisations and use. '
    'The provider decides reportability and lodges in the NDIS Commission '
    'Portal — nothing here is submitted on your behalf.';

/// Module 2A — authorised practices, usage log, monthly Commission report.
class RestrictivePracticesView extends GetView<RestrictivePracticesController> {
  const RestrictivePracticesView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final detail = c.selected.value;
      final enabled = c.module2aEnabled.value != false;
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
                      tooltip: 'Back to register',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: c.clearSelection,
                    )
                    : null,
            title: const Text('Restrictive practices'),
            actions: [
              if (enabled && detail == null && c.canManage)
                IconButton(
                  key: const Key('rp-add-practice'),
                  tooltip: 'Add authorised practice',
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showPracticeDialog(context, c),
                  icon: const Icon(Icons.add),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: () {
                  c.bootstrap();
                  final id = c.selected.value?.id;
                  if (id != null) c.loadUses(id);
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Column(
            children: [
              if (c.isLoading.value ||
                  c.isLoadingUses.value ||
                  c.isSaving.value)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child:
                    !enabled
                        ? _ModuleDisabledPanel(controller: c)
                        : c.module2aEnabled.value == null &&
                            c.practices.isEmpty &&
                            c.isLoading.value
                        ? const Center(child: CircularProgressIndicator())
                        : detail != null
                        ? _PracticeDetail(
                          key: ValueKey('${detail.id}-${detail.updatedAt}'),
                          controller: c,
                          practice: detail,
                        )
                        : _PracticeList(controller: c),
              ),
            ],
          ),
        ),
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Module disabled
// ---------------------------------------------------------------------------

class _ModuleDisabledPanel extends StatelessWidget {
  const _ModuleDisabledPanel({required this.controller});

  final RestrictivePracticesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PageContent(
          child: QualityCard(
            key: const Key('rp-module-disabled'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.block_outlined,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Module 2A is not enabled',
                        style: Get.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Restrictive practices (Module 2A) is only available when '
                  'your organisation turns it on. It is off by default, so '
                  'this register is hidden for organisations that do not '
                  'implement restrictive practices.',
                ),
                const SizedBox(height: 12),
                if (c.canManageConfig)
                  FilledButton.icon(
                    key: const Key('rp-open-audit-config'),
                    onPressed:
                        () => AppNavigator.push(AppRoutes.staffAuditConfig),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('Open audit constants'),
                  )
                else
                  const Text(
                    'Ask an administrator with settings access to enable '
                    '“Restrictive practices (Module 2A)” under Settings → '
                    'Audit constants.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// List
// ---------------------------------------------------------------------------

class _PracticeList extends StatelessWidget {
  const _PracticeList({required this.controller});

  final RestrictivePracticesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(
      () => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _rpDisclaimer,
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
                _MonthlyReportCard(controller: c),
                const Divider(height: 32),
                Text('Authorised practices', style: Get.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (c.practices.isEmpty && !c.isLoading.value)
                  const Text('No restrictive practices match the filters.')
                else
                  for (final p in c.practices) ...[
                    _PracticeTile(
                      practice: p,
                      onTap: () => c.openPractice(p.id),
                    ),
                    const SizedBox(height: 6),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({required this.controller});

  final RestrictivePracticesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(
      () => QualityCard(
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 280,
              child: DropdownButtonFormField<String?>(
                key: ValueKey('rp-client-${c.clientFilter.value}'),
                initialValue: c.clientFilter.value,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Participant',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All participants'),
                  ),
                  for (final cl in c.clients)
                    DropdownMenuItem<String?>(
                      value: cl.id,
                      child: Text(cl.fullName, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: c.setClientFilter,
              ),
            ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<String?>(
                key: ValueKey('rp-status-${c.statusFilter.value}'),
                initialValue: c.statusFilter.value,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All statuses'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'active',
                    child: Text('Active'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'inactive',
                    child: Text('Inactive'),
                  ),
                ],
                onChanged: c.setStatusFilter,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyReportCard extends StatelessWidget {
  const _MonthlyReportCard({required this.controller});

  final RestrictivePracticesController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(
      () => QualityCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Monthly Commission report', style: Get.textTheme.titleSmall),
            const SizedBox(height: 4),
            const Text(
              'Download the monthly restrictive practices summary to support '
              'your reporting to the NDIS Commission.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 200,
                  child: QualityPickerField(
                    label: 'Month',
                    valueText: c.reportMonthParam,
                    onTap: () async {
                      final picked = await pickQualityDate(
                        context,
                        initial: c.reportMonth.value,
                      );
                      if (picked != null) c.setReportMonth(picked);
                    },
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('rp-report-csv'),
                  onPressed:
                      c.isDownloading.value
                          ? null
                          : () => c.downloadMonthlyReport('csv'),
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: const Text('Download CSV'),
                ),
                OutlinedButton.icon(
                  key: const Key('rp-report-pdf'),
                  onPressed:
                      c.isDownloading.value
                          ? null
                          : () => c.downloadMonthlyReport('pdf'),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('Download PDF'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PracticeTile extends StatelessWidget {
  const _PracticeTile({required this.practice, required this.onTap});

  final RestrictivePracticeOut practice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = practice;
    final window = _authWindowText(p);
    return QualityCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${p.typeLabel} — ${p.clientName ?? p.clientId}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            window,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              QualityPill(label: humanizeLabel(p.status)),
              if (p.isExpired)
                const QualityPill(
                  label: 'Authorisation expired',
                  fg: AppColors.error,
                  bg: AppColors.errorBackground,
                  icon: Icons.warning_amber_rounded,
                ),
              if (p.bspDocumentId != null)
                const QualityPill(
                  label: 'BSP attached',
                  fg: AppColors.success,
                  bg: AppColors.successBackground,
                  icon: Icons.attach_file,
                )
              else
                const QualityPill(
                  label: 'No BSP',
                  fg: QualityPill.amberFg,
                  bg: QualityPill.amberBg,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String _authWindowText(RestrictivePracticeOut p) {
  final from =
      p.authorisedFrom != null ? formatVisitDate(p.authorisedFrom!) : '—';
  final to = p.authorisedTo != null ? formatVisitDate(p.authorisedTo!) : 'open';
  final ref =
      p.stateAuthorisationRef != null
          ? ' · Ref ${p.stateAuthorisationRef}'
          : '';
  return 'Authorised $from → $to$ref';
}

// ---------------------------------------------------------------------------
// Detail + usage log
// ---------------------------------------------------------------------------

class _PracticeDetail extends StatelessWidget {
  const _PracticeDetail({
    super.key,
    required this.controller,
    required this.practice,
  });

  final RestrictivePracticesController controller;
  final RestrictivePracticeOut practice;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = practice;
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
              Text(p.typeLabel, style: Get.textTheme.titleLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  QualityPill(label: humanizeLabel(p.status)),
                  if (p.isExpired)
                    const QualityPill(
                      label: 'Authorisation expired',
                      fg: AppColors.error,
                      bg: AppColors.errorBackground,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              QualityCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QualityLabeledValue(
                      label: 'Participant',
                      value: p.clientName ?? c.clientName(p.clientId),
                    ),
                    QualityLabeledValue(
                      label: 'State / territory authorisation ref',
                      value: p.stateAuthorisationRef ?? '',
                    ),
                    QualityLabeledValue(
                      label: 'Authorised from',
                      value:
                          p.authorisedFrom != null
                              ? formatVisitDate(p.authorisedFrom!)
                              : '',
                    ),
                    QualityLabeledValue(
                      label: 'Authorised to',
                      value:
                          p.authorisedTo != null
                              ? formatVisitDate(p.authorisedTo!)
                              : 'Open-ended',
                    ),
                    QualityLabeledValue(
                      label: 'Practitioner',
                      value: [
                        if (p.practitionerName != null) p.practitionerName!,
                        if (p.practitionerNdisId != null)
                          '(NDIS ${p.practitionerNdisId})',
                      ].join(' '),
                    ),
                    QualityLabeledValue(
                      label: 'Behaviour Support Plan document',
                      value:
                          p.bspDocumentId != null
                              ? 'Attached (${p.bspDocumentId})'
                              : '',
                    ),
                    if (c.canManage)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            key: const Key('rp-attach-bsp'),
                            onPressed:
                                c.isSaving.value ? null : c.attachBspDocument,
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: Text(
                              p.bspDocumentId == null
                                  ? 'Attach BSP document'
                                  : 'Replace BSP document',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                c.isSaving.value
                                    ? null
                                    : () => c.patchSelected({
                                      'status':
                                          p.isActive ? 'inactive' : 'active',
                                    }),
                            icon: Icon(
                              p.isActive
                                  ? Icons.pause_circle_outline
                                  : Icons.play_circle_outline,
                              size: 18,
                            ),
                            label: Text(
                              p.isActive ? 'Mark inactive' : 'Mark active',
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Divider(height: 32),
              Row(
                children: [
                  Expanded(
                    child: Text('Usage log', style: Get.textTheme.titleMedium),
                  ),
                  if (c.canManage)
                    FilledButton.icon(
                      key: const Key('rp-log-use'),
                      onPressed:
                          c.isSaving.value
                              ? null
                              : () => _showLogUseDialog(context, c, p),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Log use'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Obx(() {
                if (c.uses.isEmpty) {
                  return Text(
                    c.isLoadingUses.value
                        ? 'Loading usage log…'
                        : 'No uses recorded for this practice.',
                  );
                }
                return Column(
                  children: [
                    for (final u in c.uses) ...[
                      _UseTile(controller: c, use: u),
                      const SizedBox(height: 6),
                    ],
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

class _UseTile extends StatelessWidget {
  const _UseTile({required this.controller, required this.use});

  final RestrictivePracticesController controller;
  final RestrictivePracticeUseOut use;

  @override
  Widget build(BuildContext context) {
    final u = use;
    return QualityCard(
      highlight: !u.wasAuthorised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatVisitDateTime(u.usedAt),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (u.wasAuthorised)
                const QualityPill(
                  label: 'Authorised',
                  fg: AppColors.success,
                  bg: AppColors.successBackground,
                )
              else
                const QualityPill(
                  label: 'Unauthorised',
                  fg: AppColors.error,
                  bg: AppColors.errorBackground,
                  icon: Icons.warning_amber_rounded,
                ),
            ],
          ),
          if (u.durationMinutes != null)
            Text(
              '${u.durationMinutes} min',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          if (u.circumstances != null) ...[
            const SizedBox(height: 4),
            Text(u.circumstances!),
          ],
          if (u.deescalationTried != null) ...[
            const SizedBox(height: 4),
            Text(
              'De-escalation: ${u.deescalationTried}',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
          if (u.linkedIncidentId != null) ...[
            const SizedBox(height: 4),
            const Text(
              'NDIS incident linked',
              style: TextStyle(fontSize: 12, color: AppColors.success),
            ),
          ],
          if (controller.shouldPromptIncident(u)) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              key: ValueKey('rp-create-incident-${u.id}'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => controller.openCreateIncident(u),
              icon: const Icon(Icons.report_outlined, size: 18),
              label: const Text('Create NDIS Reportable Incident'),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------

Future<void> _showPracticeDialog(
  BuildContext context,
  RestrictivePracticesController controller,
) async {
  final refCtrl = TextEditingController();
  final practitionerCtrl = TextEditingController();
  final ndisIdCtrl = TextEditingController();
  String? clientId = controller.clientFilter.value;
  var type = RestrictivePracticeType.physical;
  DateTime? from;
  DateTime? to;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Add authorised practice'),
                  content: SizedBox(
                    width: 460,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<String>(
                            key: const Key('rp-form-client'),
                            initialValue: clientId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Participant',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final cl in controller.clients)
                                DropdownMenuItem(
                                  value: cl.id,
                                  child: Text(
                                    cl.fullName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() => clientId = v),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<RestrictivePracticeType>(
                            initialValue: type,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Practice type',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final t in RestrictivePracticeType.values)
                                DropdownMenuItem(
                                  value: t,
                                  child: Text(t.label),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => type = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: refCtrl,
                            decoration: const InputDecoration(
                              labelText: 'State / territory authorisation ref',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Authorised from',
                            valueText:
                                from == null ? '' : formatVisitDate(from!),
                            onTap: () async {
                              final d = await pickQualityDate(
                                ctx,
                                initial: from,
                              );
                              if (d != null) setState(() => from = d);
                            },
                            onClear: () => setState(() => from = null),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Authorised to (expiry)',
                            valueText: to == null ? '' : formatVisitDate(to!),
                            onTap: () async {
                              final d = await pickQualityDate(ctx, initial: to);
                              if (d != null) setState(() => to = d);
                            },
                            onClear: () => setState(() => to = null),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: practitionerCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Practitioner name',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: ndisIdCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Practitioner NDIS ID (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Attach the Behaviour Support Plan document from the '
                            'practice page after saving.',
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
                        if (clientId == null || clientId!.isEmpty) {
                          AppToast.error('Practice', 'Select a participant');
                          return;
                        }
                        if (from != null && to != null && to!.isBefore(from!)) {
                          AppToast.error(
                            'Practice',
                            'Authorised to must be on or after authorised from',
                          );
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true || clientId == null) return;
    await controller.createPractice(
      clientId: clientId!,
      type: type,
      stateAuthorisationRef: refCtrl.text,
      authorisedFrom: from,
      authorisedTo: to,
      practitionerName: practitionerCtrl.text,
      practitionerNdisId: ndisIdCtrl.text,
    );
  } finally {
    refCtrl.dispose();
    practitionerCtrl.dispose();
    ndisIdCtrl.dispose();
  }
}

Future<void> _showLogUseDialog(
  BuildContext context,
  RestrictivePracticesController controller,
  RestrictivePracticeOut practice,
) async {
  final durationCtrl = TextEditingController();
  final circumstancesCtrl = TextEditingController();
  final deescalationCtrl = TextEditingController();
  var usedAt = DateTime.now();
  var wasAuthorised = practice.isAuthorisedAt(usedAt);
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Log restrictive practice use'),
                  content: SizedBox(
                    width: 460,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          QualityPickerField(
                            label: 'Time of use',
                            valueText: formatVisitDateTime(usedAt),
                            onTap: () async {
                              final d = await pickQualityDateTime(
                                ctx,
                                initial: usedAt,
                              );
                              if (d != null) {
                                setState(() {
                                  usedAt = d;
                                  wasAuthorised = practice.isAuthorisedAt(d);
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('rp-form-duration'),
                            controller: durationCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Duration (minutes)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            key: const Key('rp-form-authorised'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              wasAuthorised
                                  ? 'Authorised use'
                                  : 'Unauthorised use',
                            ),
                            subtitle: Text(
                              wasAuthorised
                                  ? 'Within the practice authorisation window.'
                                  : 'Outside the authorisation window or not '
                                      'authorised — you will be offered a reportable '
                                      'incident next.',
                            ),
                            value: wasAuthorised,
                            onChanged: (v) => setState(() => wasAuthorised = v),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: circumstancesCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Circumstances',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: deescalationCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'De-escalation tried',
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
                        final raw = durationCtrl.text.trim();
                        if (raw.isNotEmpty && int.tryParse(raw) == null) {
                          AppToast.error(
                            'Usage log',
                            'Duration must be whole minutes',
                          );
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    final created = await controller.logUse(
      usedAt: usedAt,
      durationMinutes: int.tryParse(durationCtrl.text.trim()),
      wasAuthorised: wasAuthorised,
      circumstances: circumstancesCtrl.text,
      deescalationTried: deescalationCtrl.text,
    );
    if (created != null &&
        controller.shouldPromptIncident(created) &&
        context.mounted) {
      await _showUnauthorisedPrompt(context, controller, created);
    }
  } finally {
    durationCtrl.dispose();
    circumstancesCtrl.dispose();
    deescalationCtrl.dispose();
  }
}

Future<void> _showUnauthorisedPrompt(
  BuildContext context,
  RestrictivePracticesController controller,
  RestrictivePracticeUseOut use,
) async {
  final create = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          title: const Text('Unauthorised use recorded'),
          content: const Text(
            'This use was not authorised. Unauthorised restrictive practices '
            'may be reportable to the NDIS Commission — you decide reportability '
            'and lodge in the Commission Portal. Create an NDIS incident now to '
            'start the record?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Later'),
            ),
            FilledButton.icon(
              key: const Key('rp-prompt-create-incident'),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.report_outlined, size: 18),
              label: const Text('Create NDIS Reportable Incident'),
            ),
          ],
        ),
  );
  if (create == true) controller.openCreateIncident(use);
}
