import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../controllers/audit_trail_controller.dart';
import '../data/models/domain_audit_event_models.dart';
import '../widgets/quality_read_only_banner.dart';

class AuditTrailView extends StatelessWidget {
  const AuditTrailView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AuditTrailController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Audit trail'),
        actions: [
          Obx(
            () => TextButton.icon(
              key: const Key('audit-trail-export-csv'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.onPrimary,
                disabledForegroundColor: AppColors.onPrimary.withValues(
                  alpha: 0.5,
                ),
              ),
              onPressed: c.isExporting.value ? null : c.exportCsv,
              icon:
                  c.isExporting.value
                      ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onPrimary,
                        ),
                      )
                      : const Icon(Icons.download_outlined),
              label: const Text('Export CSV'),
            ),
          ),
        ],
      ),
      body: Obx(() {
        return Column(
          children: [
            if (c.isLoading.value) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PageContent(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Append-only record of who changed which records. '
                          'Helps maintain records commonly sampled in NDIS audits.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 8),
                        const QualityReadOnlyBanner(),
                        const SizedBox(height: 16),
                        _Filters(controller: c),
                        if (c.errorMessage.value != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            c.errorMessage.value!,
                            style: const TextStyle(color: AppColors.error),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          '${c.events.length} of ${c.total.value} events',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (!c.isLoading.value && c.events.isEmpty)
                          const Text('No domain events match these filters.')
                        else
                          for (final event in c.events) ...[
                            _EventCard(event: event),
                            const SizedBox(height: 8),
                          ],
                        if (c.events.length < c.total.value) ...[
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed:
                                c.isLoading.value
                                    ? null
                                    : () => c.load(offset: c.events.length),
                            child: const Text('Load more'),
                          ),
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

class _Filters extends StatelessWidget {
  const _Filters({required this.controller});

  final AuditTrailController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final range = controller.dateRange.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'Entity type',
              hintText: 'e.g. form_submission',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => controller.entityType.value = v,
            onSubmitted: (_) => controller.applyFilters(),
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Entity ID',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => controller.entityId.value = v,
            onSubmitted: (_) => controller.applyFilters(),
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Actor user ID',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => controller.actorUserId.value = v,
            onSubmitted: (_) => controller.applyFilters(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                label: const Text('Backfilled only'),
                selected: controller.backfilledOnly.value,
                onSelected: controller.setBackfilledOnly,
              ),
              OutlinedButton.icon(
                onPressed: () => controller.pickDateRange(context),
                icon: const Icon(Icons.date_range, size: 18),
                label: Text(
                  range == null
                      ? 'Date range'
                      : '${_fmtDay(range.start)} – ${_fmtDay(range.end)}',
                ),
              ),
              if (range != null)
                TextButton(
                  onPressed: controller.clearDateRange,
                  child: const Text('Clear dates'),
                ),
              FilledButton(
                onPressed: controller.applyFilters,
                child: const Text('Apply'),
              ),
            ],
          ),
        ],
      );
    });
  }

  static String _fmtDay(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});

  final DomainAuditEventOut event;

  @override
  Widget build(BuildContext context) {
    final oldMap = _asMap(event.payload['old'] ?? event.payload['before']);
    final newMap = _asMap(event.payload['new'] ?? event.payload['after']);
    final changed = event.payload['changed_fields'];

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        title: Text(
          humanizeLabel(event.action.isEmpty ? event.entityType : event.action),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${event.entityType} · ${event.entityId}\n'
          '${formatVisitDateTime(event.createdAt)}'
          '${event.actorEmail != null ? ' · ${event.actorEmail}' : ''}',
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        trailing:
            event.isBackfilled
                ? Chip(
                  label: const Text('Backfilled'),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: AppColors.openSlotBackground,
                  labelStyle: const TextStyle(fontSize: 11),
                )
                : null,
        children: [
          if (event.backfillReason?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Backfill reason: ${event.backfillReason}'),
            ),
          if (changed is List && changed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Changed: ${changed.map((e) => e.toString()).join(', ')}',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          if (oldMap != null || newMap != null) ...[
            const Text(
              'Diff (old → new)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            _JsonBlock(label: 'Old', value: oldMap),
            const SizedBox(height: 4),
            _JsonBlock(label: 'New', value: newMap),
          ] else
            _JsonBlock(label: 'Payload', value: event.payload),
        ],
      ),
    );
  }

  Map<String, dynamic>? _asMap(Object? raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }
}

class _JsonBlock extends StatelessWidget {
  const _JsonBlock({required this.label, required this.value});

  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final text =
        value == null ? '—' : const JsonEncoder.withIndent('  ').convert(value);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.textMuted.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          SelectableText(
            text,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ],
      ),
    );
  }
}
