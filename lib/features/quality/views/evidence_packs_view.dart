import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/searchable_client_field.dart';
import '../controllers/evidence_pack_controller.dart';
import '../data/models/audit_pack_models.dart';
import '../widgets/quality_read_only_banner.dart';

class EvidencePacksView extends StatelessWidget {
  const EvidencePacksView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<EvidencePackController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Audit evidence packs'),
        actions: [
          IconButton(
            tooltip: 'Refresh history',
            onPressed: c.loadHistory,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Obx(() {
        return Column(
          children: [
            if (c.isLoading.value || c.isGenerating.value)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PageContent(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Helps maintain records commonly sampled in NDIS audits. '
                          'Generated packs include a PDF summary, CSVs, and a SHA-256 manifest.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        if (!c.canExport) ...[
                          const SizedBox(height: 8),
                          const QualityReadOnlyBanner(),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          'Generate evidence pack',
                          style: Get.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        _ScopeTypeSelector(controller: c),
                        const SizedBox(height: 12),
                        _ScopePicker(controller: c),
                        const SizedBox(height: 12),
                        _DatePresets(controller: c),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed:
                              (!c.canExport || c.isGenerating.value)
                                  ? null
                                  : c.generate,
                          icon:
                              c.isGenerating.value
                                  ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                  : const Icon(Icons.inventory_2_outlined),
                          label: Text(
                            c.isGenerating.value
                                ? 'Generating…'
                                : 'Generate evidence pack',
                          ),
                        ),
                        const Divider(height: 40),
                        Text(
                          'Export manifest history',
                          style: Get.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Controlled export history for auditors — who generated what, when, and the ZIP checksum.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        if (c.errorMessage.value != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            c.errorMessage.value!,
                            style: const TextStyle(color: AppColors.error),
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (!c.isLoading.value && c.packs.isEmpty)
                          const Text(
                            'No evidence packs have been generated yet.',
                          )
                        else
                          for (final pack in c.packs) ...[
                            _PackHistoryTile(pack: pack, controller: c),
                            const SizedBox(height: 8),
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
}

class _ScopeTypeSelector extends StatelessWidget {
  const _ScopeTypeSelector({required this.controller});

  final EvidencePackController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final type in AuditPackScopeType.values)
            ChoiceChip(
              label: Text(type.label),
              selected: controller.scopeType.value == type,
              onSelected: (_) => controller.setScopeType(type),
            ),
        ],
      );
    });
  }
}

class _ScopePicker extends StatelessWidget {
  const _ScopePicker({required this.controller});

  final EvidencePackController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final type = controller.scopeType.value;
      final selectedLabel = controller.selectedScopeLabel.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selectedLabel != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(selectedLabel),
              subtitle: Text(type.label),
              trailing: IconButton(
                tooltip: 'Clear',
                onPressed: controller.clearScope,
                icon: const Icon(Icons.clear),
              ),
            ),
          ],
          if (type == AuditPackScopeType.participant)
            SearchableClientField(
              candidates: controller.clientCandidates,
              loading: controller.isLoadingPickers.value,
              selectedId: controller.selectedScopeId.value,
              selectedLabel: selectedLabel,
              compactSelected: true,
              onSelected: (candidate) async {
                controller.selectScope(
                  id: candidate.id,
                  label: candidate.fullName,
                );
              },
              onClearSelection: controller.clearScope,
              allowClearSelection: true,
            )
          else if (type == AuditPackScopeType.worker)
            Autocomplete<String>(
              optionsBuilder: (text) {
                final q = text.text.trim().toLowerCase();
                final workers = controller.uniqueWorkers;
                return [
                  for (final e in workers)
                    if (q.isEmpty ||
                        e.displayName.toLowerCase().contains(q) ||
                        (e.contractorEmail ?? '').toLowerCase().contains(q))
                      '${e.contractorId}::${e.displayName}',
                ];
              },
              displayStringForOption: (v) => v.split('::').skip(1).join('::'),
              onSelected: (v) {
                final parts = v.split('::');
                final id = parts.first;
                final label = parts.skip(1).join('::');
                controller.selectScope(id: id, label: label);
              },
              fieldViewBuilder: (context, textController, focus, onSubmit) {
                return TextField(
                  controller: textController,
                  focusNode: focus,
                  onSubmitted: (_) => onSubmit(),
                  decoration: InputDecoration(
                    labelText: 'Search support workers',
                    hintText:
                        controller.isLoadingPickers.value
                            ? 'Loading…'
                            : 'Name or email',
                    border: const OutlineInputBorder(),
                  ),
                );
              },
            )
          else
            Autocomplete<String>(
              optionsBuilder: (text) {
                final q = text.text.trim().toLowerCase();
                return [
                  for (final h in controller.houses)
                    if (q.isEmpty || h.name.toLowerCase().contains(q))
                      '${h.id}::${h.name}',
                ];
              },
              displayStringForOption: (v) => v.split('::').skip(1).join('::'),
              onSelected: (v) {
                final parts = v.split('::');
                controller.selectScope(
                  id: parts.first,
                  label: parts.skip(1).join('::'),
                );
              },
              fieldViewBuilder: (context, textController, focus, onSubmit) {
                return TextField(
                  controller: textController,
                  focusNode: focus,
                  onSubmitted: (_) => onSubmit(),
                  decoration: InputDecoration(
                    labelText: 'Search SIL houses',
                    hintText:
                        controller.isLoadingPickers.value
                            ? 'Loading…'
                            : 'House name',
                    border: const OutlineInputBorder(),
                  ),
                );
              },
            ),
        ],
      );
    });
  }
}

class _DatePresets extends StatelessWidget {
  const _DatePresets({required this.controller});

  final EvidencePackController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final range = controller.dateRange.value;
      final label =
          range == null
              ? 'No dates selected'
              : formatVisitDateRange(range.start, range.end);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => controller.applyPresetMonths(3),
                child: const Text('Last 3 months'),
              ),
              OutlinedButton(
                onPressed: () => controller.applyPresetMonths(12),
                child: const Text('Last 12 months'),
              ),
              OutlinedButton(
                onPressed: () => controller.pickCustomRange(context),
                child: const Text('Custom'),
              ),
            ],
          ),
        ],
      );
    });
  }
}

class _PackHistoryTile extends StatelessWidget {
  const _PackHistoryTile({required this.pack, required this.controller});

  final AuditPackOut pack;
  final EvidencePackController controller;

  @override
  Widget build(BuildContext context) {
    final downloading = controller.isDownloadingId.value == pack.id;
    final surface = Theme.of(context).colorScheme.surface;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: ListTile(
        tileColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: Text('${pack.scopeTypeLabel} · ${humanizeLabel(pack.status)}'),
        subtitle: Text(
          [
            formatVisitDateRange(pack.dateFrom, pack.dateTo),
            'Created ${formatVisitDateTime(pack.createdAt)}',
            if (pack.requestedByUserId != null) 'By ${pack.requestedByUserId}',
            if (pack.sha256Checksum != null && pack.sha256Checksum!.isNotEmpty)
              'SHA-256 ${pack.sha256Checksum}',
            if (pack.errorDetail != null) pack.errorDetail!,
          ].join('\n'),
        ),
        isThreeLine: true,
        trailing:
            pack.isReady
                ? IconButton(
                  tooltip: 'Re-download ZIP',
                  onPressed:
                      downloading ? null : () => controller.downloadPack(pack),
                  icon:
                      downloading
                          ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Icon(Icons.download_outlined),
                )
                : null,
      ),
    );
  }
}
