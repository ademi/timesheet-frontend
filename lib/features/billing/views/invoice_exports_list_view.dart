import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/equal_fill_row.dart';
import '../../../core/responsive/page_content.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/data/recent_clients_prefs.dart';
import '../../../shared/utils/client_search.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/async_action.dart';
import '../../../shared/widgets/searchable_client_field.dart';
import '../../compliance_ops/widgets/notification_bell_button.dart';
import '../../visits/data/models/visit_models.dart';
import '../controllers/invoice_exports_controller.dart';
import '../data/models/billing_models.dart';
import '../data/models/claims_integrity_models.dart';
import '../utils/visit_export_preflight.dart';
import '../widgets/billing_tab_info_sheet.dart';
import '../widgets/billing_ui.dart';

String? _clientName(
  String? filter,
  Iterable<({String id, String name})> clients,
) {
  if (filter == null || filter.isEmpty) return null;
  for (final c in clients) {
    if (c.id == filter) return c.name;
  }
  return null;
}

List<ClientSearchCandidate> _clientCandidates(
  Iterable<({String id, String name})> clients,
) => [
  for (final c in clients)
    ClientSearchCandidate.fromIdName(id: c.id, name: c.name),
];

RecentClientsPrefs _billingRecentPrefs() {
  final session =
      Get.isRegistered<SessionService>() ? Get.find<SessionService>() : null;
  return RecentClientsPrefs(tenantId: session?.tenantId.value);
}

Widget _clientFilterSearch({
  required String label,
  required String clearLabel,
  required String filterId,
  required Iterable<({String id, String name})> clients,
  required Future<void> Function(String? id) onChanged,
  Key? key,
}) {
  final prefs = _billingRecentPrefs();
  return SearchableClientField(
    key: key,
    candidates: _clientCandidates(clients),
    recentIds: prefs.load(),
    labelText: label,
    hintText: 'Search participants',
    showPhotos: false,
    compactSelected: true,
    selectedId: filterId.isEmpty ? null : filterId,
    selectedLabel: _clientName(filterId, clients),
    allowClearSelection: true,
    clearSelectionLabel: clearLabel,
    maxResultsHeight: 200,
    browseLimit: 8,
    onClearSelection: () => onChanged(null),
    onSelected: (candidate) async {
      prefs.record(candidate.id);
      await onChanged(candidate.id);
    },
  );
}

class InvoiceExportsListView extends GetView<InvoiceExportsController> {
  const InvoiceExportsListView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Invoice exports'),
        actions: shellAppBarActions(),
      ),
      body: Obx(() {
        final tab = controller.tabIndex.value;
        final err = controller.errorMessage.value;
        final loading = controller.isLoading.value;
        final showCreate = tab == 1 && controller.canManage;
        final showAgeing = tab == 2;
        final showBurn = tab == 3;
        final showPe = tab == 4;
        final showAr = tab == 5;
        final showClaimsIntegrity = tab == 6;

        return Column(
          children: [
            PageContent(
              width: PageContentWidth.workflow,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (err != null) ...[
                      BillingErrorBox(err),
                      const SizedBox(height: 12),
                    ],
                    if (controller.canView)
                      Semantics(
                        label: 'Export mode',
                        child: _BillingTabBar(
                          selected: tab,
                          canManage: controller.canManage,
                          ageingLabel:
                              controller.hasAgeingRiskBadge
                                  ? '90d (${controller.ageingRiskCount})'
                                  : '90d',
                          burnLabel:
                              controller.hasBurnAlertBadge
                                  ? 'Burn (${controller.burnAlertCount})'
                                  : 'Burn',
                          burnAlert: controller.hasBurnAlertBadge,
                          arLabel:
                              controller.hasArRiskBadge
                                  ? 'AR (${controller.arRiskCount})'
                                  : 'AR',
                          claimsLabel:
                              controller.hasClaimsIntegrityBadge
                                  ? 'Integrity (${controller.claimsIntegrityFlagCount})'
                                  : 'Integrity',
                          onSelect: (v) {
                            if (v == 1) {
                              controller.switchToCreateTab();
                            } else if (v == 2) {
                              controller.switchToAgeingTab();
                            } else if (v == 3) {
                              controller.switchToBurnTab();
                            } else if (v == 4) {
                              controller.switchToPeTab();
                            } else if (v == 5) {
                              controller.switchToArTab();
                            } else if (v == 6) {
                              controller.switchToClaimsIntegrityTab();
                            } else {
                              controller.tabIndex.value = 0;
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: KeyedSubtree(
                  key: ValueKey('billing-tab-$tab'),
                  child:
                      showClaimsIntegrity
                          ? _ClaimsIntegrityTab(controller: controller)
                          : showAr
                          ? _ArTab(controller: controller)
                          : showBurn
                          ? _BurnTab(controller: controller)
                          : showPe
                          ? _PeTab(controller: controller)
                          : showAgeing
                          ? _AgeingTab(controller: controller)
                          : showCreate
                          ? _CreateExportTab(controller: controller)
                          : _ExportsTab(controller: controller),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _BillingTabBar extends StatelessWidget {
  const _BillingTabBar({
    required this.selected,
    required this.canManage,
    required this.ageingLabel,
    required this.burnLabel,
    required this.burnAlert,
    required this.arLabel,
    required this.claimsLabel,
    required this.onSelect,
  });

  final int selected;
  final bool canManage;
  final String ageingLabel;
  final String burnLabel;
  final bool burnAlert;
  final String arLabel;
  final String claimsLabel;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _BillingTabChip(
            selected: selected == 0,
            icon: Icons.receipt_long_outlined,
            label: 'Exports',
            infoTab: BillingTabInfo.exports,
            onSelect: () => onSelect(0),
          ),
          if (canManage)
            _BillingTabChip(
              selected: selected == 1,
              icon: Icons.add,
              label: 'Create',
              infoTab: BillingTabInfo.create,
              onSelect: () => onSelect(1),
            ),
          _BillingTabChip(
            selected: selected == 2,
            icon: Icons.schedule_outlined,
            label: ageingLabel,
            infoTab: BillingTabInfo.ageing90d,
            onSelect: () => onSelect(2),
          ),
          _BillingTabChip(
            selected: selected == 3,
            icon: Icons.local_fire_department_outlined,
            iconColor: burnAlert ? AppColors.error : null,
            label: burnLabel,
            infoTab: BillingTabInfo.burn,
            onSelect: () => onSelect(3),
          ),
          _BillingTabChip(
            selected: selected == 4,
            icon: Icons.outgoing_mail,
            label: 'PE',
            infoTab: BillingTabInfo.pe,
            onSelect: () => onSelect(4),
          ),
          _BillingTabChip(
            selected: selected == 5,
            icon: Icons.account_balance_outlined,
            label: arLabel,
            infoTab: BillingTabInfo.ar,
            onSelect: () => onSelect(5),
          ),
          _BillingTabChip(
            selected: selected == 6,
            icon: Icons.fact_check_outlined,
            label: claimsLabel,
            infoTab: BillingTabInfo.claimsIntegrity,
            onSelect: () => onSelect(6),
          ),
        ],
      ),
    );
  }
}

class _BillingTabChip extends StatelessWidget {
  const _BillingTabChip({
    required this.selected,
    required this.icon,
    required this.label,
    required this.infoTab,
    required this.onSelect,
    this.iconColor,
  });

  final bool selected;
  final IconData icon;
  final Color? iconColor;
  final String label;
  final BillingTabInfo infoTab;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onPrimary : AppColors.textDark;
    final bg = selected ? AppColors.dark : AppColors.primaryLight;
    final infoFg = selected
        ? AppColors.onPrimary.withValues(alpha: 0.85)
        : AppColors.textMuted;

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onSelect,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 2, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: iconColor ?? fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  tooltip: 'About ${infoTab.shortLabel}',
                  icon: Icon(Icons.info_outline, size: 16, color: infoFg),
                  onPressed: () =>
                      showBillingTabInfoSheet(context, tab: infoTab),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExportsTab extends StatelessWidget {
  const _ExportsTab({required this.controller});
  final InvoiceExportsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return RefreshIndicator(
        onRefresh: controller.loadExports,
        child:
            controller.exports.isEmpty && !controller.isLoading.value
                ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    PageContent(
                      width: PageContentWidth.workflow,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 48),
                        child: Column(
                          children: [
                            const Text(
                              'No invoice exports yet.',
                              style: TextStyle(color: AppColors.textMuted),
                              textAlign: TextAlign.center,
                            ),
                            if (controller.canManage) ...[
                              const SizedBox(height: 12),
                              TextButton(
                                onPressed: controller.switchToCreateTab,
                                child: const Text('Create an export'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                )
                : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: controller.exports.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final export = controller.exports[index];
                    return PageContent(
                      width: PageContentWidth.workflow,
                      child: _ExportTile(
                        export: export,
                        onTap: () => controller.openDetail(export),
                      ),
                    );
                  },
                ),
      );
    });
  }
}

class _CreateExportTab extends StatelessWidget {
  const _CreateExportTab({required this.controller});
  final InvoiceExportsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final hint = controller.createExportHint;
      final clients = controller.clientFilterOptions;
      final clientFilter = controller.clientIdFilter.value;
      final participants = controller.participantFilterOptions;
      final participantFilter = controller.participantIdFilter.value;
      final jobOptions = controller.jobFilterOptions;
      final jobFilter = controller.jobIdFilter.value;
      return Column(
        children: [
          PageContent(
            width: PageContentWidth.workflow,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EqualFillRow(
                    children: [
                      _clientFilterSearch(
                        key: const Key('invoice-host-client-search'),
                        label: 'Host participant',
                        clearLabel: 'All hosts',
                        filterId: clientFilter,
                        clients: clients,
                        onChanged: controller.setClientFilter,
                      ),
                      _clientFilterSearch(
                        key: const Key('invoice-participant-search'),
                        label: 'Participant',
                        clearLabel: 'All participants',
                        filterId: participantFilter,
                        clients: participants,
                        onChanged: controller.setParticipantFilter,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  EqualFillRow(
                    children: [
                      DropdownButtonFormField<String>(
                        value: () {
                          if (jobFilter.isEmpty) return null;
                          for (final c in jobOptions) {
                            if (c.id == jobFilter) return jobFilter;
                          }
                          return null;
                        }(),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('All jobs / shifts'),
                          ),
                          for (final c in jobOptions)
                            DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: controller.setJobFilter,
                        decoration: const InputDecoration(
                          labelText: 'Support',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      _PeriodFilterField(
                        range: controller.periodRange.value,
                        onPick: () => controller.pickPeriod(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Select completed visits to export as NDIS '
                    'plan-manager CSV lines.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.loadExportableVisits,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                children: [
                  PageContent(
                    width: PageContentWidth.workflow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (controller.lastVisitErrors.isNotEmpty) ...[
                          const Text(
                            'Export issues',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          for (final err in controller.lastVisitErrors)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                '${controller.visitLabelForError(err)}: '
                                '${err.message}',
                                style: const TextStyle(color: AppColors.error),
                              ),
                            ),
                          const SizedBox(height: 12),
                        ],
                        if (controller.exportableVisits.isEmpty &&
                            !controller.isLoading.value)
                          Text(
                            clientFilter.isEmpty
                                ? 'No completed visits in this period.'
                                : 'No completed visits for this client in '
                                    'this period.',
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        for (final visit in controller.exportableVisits)
                          _VisitExportTile(
                            controller: controller,
                            visit: visit,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Material(
            color: AppColors.surface,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.divider)),
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                12 + MediaQuery.paddingOf(context).bottom,
              ),
              child: PageContent(
                width: PageContentWidth.workflow,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      button: true,
                      enabled: controller.selectedVisitsReady,
                      label:
                          controller.selectedVisitIds.isEmpty
                              ? 'Create export'
                              : 'Create export with '
                                  '${controller.selectedVisitIds.length} visits',
                      child: AsyncElevatedButton(
                        onPressed:
                            controller.selectedVisitsReady
                                ? controller.createExport
                                : null,
                        isLoading: controller.isSaving.value,
                        child: Text(
                          controller.selectedVisitIds.isEmpty
                              ? 'Create export'
                              : 'Create export '
                                  '(${controller.selectedVisitIds.length})',
                        ),
                      ),
                    ),
                    if (hint != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        hint,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

class _PeriodFilterField extends StatelessWidget {
  const _PeriodFilterField({required this.range, required this.onPick});

  final DateTimeRange range;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Period',
        border: OutlineInputBorder(),
        isDense: true,
      ),
      child: InkWell(
        onTap: onPick,
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${billingFmtYmd(range.start)} – ${billingFmtYmd(range.end)}',
                style: const TextStyle(fontWeight: FontWeight.w500),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.expand_more, size: 20, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _VisitExportTile extends StatelessWidget {
  const _VisitExportTile({required this.controller, required this.visit});

  final InvoiceExportsController controller;
  final VisitOut visit;

  @override
  Widget build(BuildContext context) {
    final preflight = controller.preflightFor(visit);
    final serverErr = controller.visitErrorFor(visit.id);
    final selected = controller.selectedVisitIds.contains(visit.id);
    final showFix =
        !preflight.isReady ||
        (serverErr != null && serverErr.code != 'visit_already_exported');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: billingPanelDecoration(),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Semantics(
          label: 'Select visit for export',
          checked: selected,
          child: Checkbox(
            value: selected,
            onChanged:
                preflight.isReady
                    ? (_) => controller.toggleVisit(visit.id)
                    : null,
          ),
        ),
        title: Text(visit.jobTitle ?? 'Visit'),
        subtitle: Text(
          '${billingFmtDateTime(visit.scheduledStart)}'
          '${visit.contractorName != null ? ' · ${visit.contractorName}' : ''}',
        ),
        children: [
          if (serverErr != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                serverErr.message,
                style: const TextStyle(color: AppColors.error),
              ),
            ),
          for (final check in preflight.checks) _PreflightRow(check: check),
          if (showFix)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => controller.openVisitForFix(visit),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Fix on visit'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PreflightRow extends StatelessWidget {
  const _PreflightRow({required this.check});
  final VisitExportCheck check;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color color;
    switch (check.status) {
      case VisitExportCheckStatus.ok:
        icon = Icons.check_circle_outline;
        color = AppColors.success;
      case VisitExportCheckStatus.warn:
        icon = Icons.warning_amber_outlined;
        color = AppColors.openSlot;
      case VisitExportCheckStatus.block:
        icon = Icons.error_outline;
        color = AppColors.error;
    }
    return ListTile(
      dense: true,
      leading: Icon(icon, color: color, size: 20),
      title: Text(check.label),
      subtitle: check.detail != null ? Text(check.detail!) : null,
    );
  }
}

class _BurnTab extends StatelessWidget {
  const _BurnTab({required this.controller});
  final InvoiceExportsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final rows = controller.burnAlerts.toList(growable: false);
      return RefreshIndicator(
        onRefresh: controller.loadBurnAlerts,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            PageContent(
              width: PageContentWidth.workflow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Plan burn alerts from declared budgets vs exported ledger spend '
                    '(not a live NDIA balance). Soft warn and hard block use tenant thresholds.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty && !controller.isLoading.value)
                    const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: Text(
                        'No burn alerts — envelopes are within thresholds.',
                        style: TextStyle(color: AppColors.textMuted),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    for (final row in rows) ...[
                      Container(
                        decoration: billingPanelDecoration(),
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    row.clientName?.trim().isNotEmpty == true
                                        ? row.clientName!
                                        : row.clientId,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  row.isHard ? 'Hard block' : 'Soft warn',
                                  style: TextStyle(
                                    color:
                                        row.isHard
                                            ? AppColors.error
                                            : AppColors.openSlot,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${row.envelope} · remaining '
                              '${row.remaining != null ? '\$${row.remaining!.toStringAsFixed(2)}' : '—'}'
                              '${row.remainingPct != null ? ' (${row.remainingPct!.toStringAsFixed(0)}%)' : ''}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _PeTab extends StatelessWidget {
  const _PeTab({required this.controller});
  final InvoiceExportsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final rows = controller.paymentEnquiries.toList(growable: false);
      return RefreshIndicator(
        onRefresh: controller.loadPaymentEnquiries,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            PageContent(
              width: PageContentWidth.workflow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Payment Enquiries (PE) — ageing bands (14/30/60 days). '
                    'This is not the 5-day invoice or 90-day claim window.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty && !controller.isLoading.value)
                    const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: Text(
                        'No payment enquiries tracked yet.',
                        style: TextStyle(color: AppColors.textMuted),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    for (final row in rows) ...[
                      Container(
                        decoration: billingPanelDecoration(),
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.clientName?.trim().isNotEmpty == true
                                  ? row.clientName!
                                  : row.clientId,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${humanizeLabel(row.status)} · ${row.daysOpen}d open · ${humanizeLabel(row.riskBand)}'
                              '${row.amount != null ? ' · \$${row.amount!.toStringAsFixed(2)}' : ''}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                            if (row.notes != null && row.notes!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                row.notes!,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _ArTab extends StatelessWidget {
  const _ArTab({required this.controller});
  final InvoiceExportsController controller;

  static const _delayReasons = <String>[
    'pm_queue',
    'participant_hold',
    'ndia_review',
    'pe',
    'rejected',
  ];

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final rows = controller.arAgeing.toList(growable: false);
      final filter = controller.arManagementTypeFilter.value;
      return RefreshIndicator(
        onRefresh: controller.loadArAgeing,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            PageContent(
              width: PageContentWidth.workflow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Accounts receivable — finalized unpaid invoices. '
                    'SLA bands: watch ≥5d, high ≥7d, critical ≥14d. '
                    'Not the same as PE or 90-day unclaimed visits.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: filter.isEmpty ? '' : filter,
                    decoration: const InputDecoration(
                      labelText: 'Management type',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('All')),
                      DropdownMenuItem(
                        value: 'plan_managed',
                        child: Text('Plan managed'),
                      ),
                      DropdownMenuItem(
                        value: 'self_managed',
                        child: Text('Self managed'),
                      ),
                      DropdownMenuItem(value: 'ndia', child: Text('NDIA')),
                    ],
                    onChanged: (v) => controller.setArManagementTypeFilter(v),
                  ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty && !controller.isLoading.value)
                    const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: Text(
                        'No unpaid finalized invoices in AR.',
                        style: TextStyle(color: AppColors.textMuted),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    for (final row in rows) ...[
                      Container(
                        decoration: billingPanelDecoration(),
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.destinationProfileName?.trim().isNotEmpty ==
                                      true
                                  ? row.destinationProfileName!
                                  : 'Export ${row.exportId.substring(0, 8)}…',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${humanizeLabel(row.arPaymentStatus)} · ${row.daysOpen}d · ${humanizeLabel(row.riskBand)}'
                              ' · \$${row.totalAmount.toStringAsFixed(2)}'
                              '${row.managementType != null ? ' · ${humanizeLabel(row.managementType!)}' : ''}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                            if (controller.canManage) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final reason in _delayReasons)
                                    ChoiceChip(
                                      label: Text(humanizeLabel(reason)),
                                      selected: row.delayReason == reason,
                                      onSelected: (_) =>
                                          controller.setArDelayReason(
                                            row,
                                            reason,
                                          ),
                                    ),
                                  TextButton(
                                    onPressed: () =>
                                        controller.markArPaid(row),
                                    child: const Text('Mark paid'),
                                  ),
                                ],
                              ),
                            ] else if (row.delayReason != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Delay: ${row.delayReason}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _AgeingTab extends StatelessWidget {
  const _AgeingTab({required this.controller});
  final InvoiceExportsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final rows = controller.unclaimedAgeing.toList(growable: false);
      return RefreshIndicator(
        onRefresh: controller.loadUnclaimedAgeing,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            PageContent(
              width: PageContentWidth.workflow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Completed visits not yet exported. From Dec 2026, '
                    'claims generally must be lodged within 90 days of delivery.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Approaching 90 days only (≥60)'),
                    value: controller.ageingApproaching90Only.value,
                    onChanged: (v) => controller.setAgeingApproaching90Only(v),
                  ),
                  if (controller.clientFilterOptions.isNotEmpty) ...[
                    _clientFilterSearch(
                      key: const Key('invoice-ageing-client-search'),
                      label: 'Participant',
                      clearLabel: 'All participants',
                      filterId: controller.clientIdFilter.value,
                      clients: controller.clientFilterOptions,
                      onChanged: controller.setClientFilter,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (rows.isEmpty && !controller.isLoading.value)
                    const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: Text(
                        'No unclaimed visits in this filter.',
                        style: TextStyle(color: AppColors.textMuted),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    for (final row in rows) ...[
                      _AgeingTile(
                        row: row,
                        onFix: () => controller.openUnclaimedVisitForFix(row),
                        onExport: () => controller.openUnclaimedForExport(row),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

Color _riskBandColor(String band) {
  switch (band) {
    case 'critical':
      return AppColors.error;
    case 'high':
      return AppColors.openSlot;
    case 'watch':
      return AppColors.openSlot.withValues(alpha: 0.85);
    default:
      return AppColors.textMuted;
  }
}

String _riskBandLabel(String band) {
  switch (band) {
    case 'critical':
      return '≥90 days';
    case 'high':
      return '≥75 days';
    case 'watch':
      return '≥60 days';
    default:
      return 'On track';
  }
}

class _AgeingTile extends StatelessWidget {
  const _AgeingTile({
    required this.row,
    required this.onFix,
    required this.onExport,
  });

  final UnclaimedAgeingVisitOut row;
  final VoidCallback onFix;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final title = row.jobTitle?.trim().isNotEmpty == true
        ? row.jobTitle!
        : 'Visit';
    final client = row.clientName?.trim();
    return Container(
      decoration: billingPanelDecoration(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _riskBandColor(row.riskBand).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _riskBandColor(row.riskBand).withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  '${row.daysSinceCompleted}d · ${_riskBandLabel(row.riskBand)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _riskBandColor(row.riskBand),
                  ),
                ),
              ),
            ],
          ),
          if (client != null && client.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(client, style: const TextStyle(color: AppColors.textMuted)),
          ],
          const SizedBox(height: 4),
          Text(
            'Completed ${billingFmtDateTime(row.completedAt)}'
            '${row.contractorName != null ? ' · ${row.contractorName}' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          EqualFillRow(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: onFix,
                child: const Text('Fix on visit'),
              ),
              ElevatedButton(
                onPressed: onExport,
                child: const Text('Export'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExportTile extends StatelessWidget {
  const _ExportTile({required this.export, required this.onTap});

  final InvoiceExportOut export;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: billingPanelDecoration(),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${billingFmtDate(export.createdAt)} · '
                      '${billingFmtMoney(export.totalAmount, export.currencyCode)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        InvoiceExportStatusPill(status: export.status),
                        const SizedBox(width: 8),
                        Text(
                          '${export.lineCount} line'
                          '${export.lineCount == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClaimsIntegrityTab extends StatelessWidget {
  const _ClaimsIntegrityTab({required this.controller});

  final InvoiceExportsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final report = controller.claimsIntegrity.value;
      final range = controller.claimsIntegrityRange.value;
      final flags = report?.flags ?? const <ClaimsIntegrityFlagOut>[];
      return RefreshIndicator(
        onRefresh: controller.loadClaimsIntegrity,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            PageContent(
              width: PageContentWidth.workflow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    report?.disclaimer ??
                        'Integrity flags highlight records commonly sampled '
                            'during NDIS audits.',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () =>
                            controller.pickClaimsIntegrityRange(context),
                        icon: const Icon(Icons.date_range),
                        label: Text(
                          range == null
                              ? 'Date range'
                              : formatVisitDateRange(range.start, range.end),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh',
                        onPressed: controller.loadClaimsIntegrity,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  if (report != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _SummaryChip(
                          label: 'Orphan claims',
                          count: report.summaryCount('exported_without_delivery'),
                        ),
                        _SummaryChip(
                          label: 'Unbilled visits',
                          count: report.summaryCount('unclaimed_completed_visit'),
                        ),
                        _SummaryChip(
                          label: 'Qty mismatch',
                          count: report.summaryCount('quantity_mismatch'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (flags.isEmpty && !controller.isLoading.value)
                    const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: Text(
                        'No claims integrity flags for this period.',
                        style: TextStyle(color: AppColors.textMuted),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    for (final flag in flags) ...[
                      _ClaimsFlagCard(
                        flag: flag,
                        trace: controller.traceForVisit(flag.visitId),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text('$label: $count'),
      visualDensity: VisualDensity.compact,
      backgroundColor: count > 0
          ? AppColors.errorBackground
          : AppColors.primary.withValues(alpha: 0.08),
    );
  }
}

class _ClaimsFlagCard extends StatelessWidget {
  const _ClaimsFlagCard({required this.flag, this.trace});

  final ClaimsIntegrityFlagOut flag;
  final ClaimsIntegrityTraceOut? trace;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: billingPanelDecoration(),
      child: ExpansionTile(
        title: Text(humanizeLabel(flag.code)),
        subtitle: Text(flag.message),
        leading: Icon(
          Icons.warning_amber_outlined,
          color: flag.severity == 'high' ? AppColors.error : AppColors.openSlot,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          if (flag.visitId != null) _kv('Visit', flag.visitId!),
          if (flag.exportId != null) _kv('Export', flag.exportId!),
          if (flag.lineId != null) _kv('Line', flag.lineId!),
          if (flag.supportItemNumber != null)
            _kv('Support item', flag.supportItemNumber!),
          if (trace != null) ...[
            const SizedBox(height: 8),
            const Text(
              'Claim chain',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            _kv('Shift', trace!.shiftId ?? '—'),
            _kv('Visit', trace!.visitId),
            _kv('Client', trace!.clientId ?? '—'),
            _kv('Worker', trace!.contractorId ?? '—'),
            if (trace!.raw['time_entry'] is Map)
              _kv(
                'Clock',
                _formatClock(trace!.raw['time_entry'] as Map),
              ),
            if (trace!.raw['invoice_lines'] is List)
              _kv(
                'Export lines',
                '${(trace!.raw['invoice_lines'] as List).length}',
              ),
          ],
        ],
      ),
    );
  }

  String _formatClock(Map raw) {
    final inn = raw['clock_in_at']?.toString();
    final out = raw['clock_out_at']?.toString();
    if (inn == null && out == null) return '—';
    final inDt = inn == null ? null : DateTime.tryParse(inn);
    final outDt = out == null ? null : DateTime.tryParse(out);
    if (inDt != null && outDt != null) {
      return formatVisitDateTimeRange(inDt, outDt);
    }
    if (inDt != null) return formatVisitDateTime(inDt);
    return out ?? inn ?? '—';
  }

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

