import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/commission_notifications_controller.dart';
import '../data/models/commission_notification_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

String _shortDate(DateTime? d) => d == null ? '—' : formatVisitDate(d);

class CommissionNotificationsView extends StatelessWidget {
  const CommissionNotificationsView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<CommissionNotificationsController>();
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
            title: const Text('Commission notifications'),
            actions: [
              if (detail == null)
                PopupMenuButton<String>(
                  tooltip: 'Export register',
                  icon: const Icon(Icons.download_outlined),
                  onSelected: (f) => c.exportRegister(format: f),
                  itemBuilder:
                      (_) => const [
                        PopupMenuItem(value: 'csv', child: Text('Export CSV')),
                        PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
                      ],
                ),
              if (detail == null && c.canManage)
                IconButton(
                  key: const Key('commission-add'),
                  tooltip: 'Log notification',
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showCreateDialog(context, c),
                  icon: const Icon(Icons.add),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: c.load,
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
                        ? _Detail(controller: c, item: detail)
                        : _List(controller: c),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _List extends StatelessWidget {
  const _List({required this.controller});

  final CommissionNotificationsController controller;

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
                  'A central log of events notified (or still to be notified) '
                  'to the NDIS Commission, with the reference you were given. '
                  'Helps maintain records commonly sampled in NDIS audits.',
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
                    width: 300,
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('type-${c.typeFilter.value}'),
                      initialValue: c.typeFilter.value,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Type',
                        border: OutlineInputBorder(),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All types'),
                        ),
                        for (final t in CommissionNotificationType.all)
                          DropdownMenuItem<String?>(
                            value: t,
                            child: Text(CommissionNotificationType.label(t)),
                          ),
                      ],
                      onChanged: c.setTypeFilter,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (c.items.isEmpty && !c.isLoading.value)
                  QualityCard(
                    child: Text(
                      c.canManage
                          ? 'Nothing logged yet. Log ownership, key personnel, '
                              'reportable incident and registration changes here.'
                          : 'No Commission notifications have been logged.',
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  )
                else
                  for (final n in c.items) ...[
                    _Tile(item: n, onTap: () => c.open(n)),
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

class _Tile extends StatelessWidget {
  const _Tile({required this.item, required this.onTap});

  final CommissionNotificationOut item;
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
                  item.typeLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              QualityPill(
                label:
                    item.isPendingLodgement ? 'Not yet notified' : 'Notified',
                fg:
                    item.isPendingLodgement
                        ? QualityPill.amberFg
                        : AppColors.success,
                bg:
                    item.isPendingLodgement
                        ? QualityPill.amberBg
                        : AppColors.successBackground,
              ),
            ],
          ),
          if (item.summary != null) ...[
            const SizedBox(height: 4),
            Text(item.summary!, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: 4),
          Text(
            'Event ${_shortDate(item.eventDate)} · '
            'Notified ${_shortDate(item.notifiedAt)}'
            '${item.commissionReference != null ? ' · Ref ${item.commissionReference}' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.controller, required this.item});

  final CommissionNotificationsController controller;
  final CommissionNotificationOut item;

  @override
  Widget build(BuildContext context) {
    final c = controller;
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
              Text(item.typeLabel, style: Get.textTheme.titleLarge),
              const SizedBox(height: 8),
              QualityCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QualityLabeledValue(
                      label: 'Event date',
                      value: _shortDate(item.eventDate),
                    ),
                    QualityLabeledValue(
                      label: 'Notified to Commission',
                      value:
                          item.notifiedAt == null
                              ? 'Not yet notified'
                              : formatVisitDateTime(item.notifiedAt!),
                    ),
                    QualityLabeledValue(
                      label: 'Commission reference',
                      value: item.commissionReference ?? '',
                    ),
                    QualityLabeledValue(
                      label: 'Summary',
                      value: item.summary ?? '',
                    ),
                    if (item.linkedEntityType != null)
                      QualityLabeledValue(
                        label: 'Linked record',
                        value:
                            '${item.linkedEntityType} · ${item.linkedEntityId ?? ''}',
                      ),
                  ],
                ),
              ),
              if (c.canManage && item.isPendingLodgement) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed:
                        c.isSaving.value
                            ? null
                            : () => _showMarkLodgedDialog(context, c),
                    icon: const Icon(Icons.mark_email_read_outlined, size: 18),
                    label: const Text('Mark as notified'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _showMarkLodgedDialog(
  BuildContext context,
  CommissionNotificationsController c,
) async {
  final refCtrl = TextEditingController();
  DateTime when = DateTime.now();
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Mark as notified'),
                  content: SizedBox(
                    width: 420,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        QualityPickerField(
                          label: 'Notified on',
                          valueText: _shortDate(when),
                          onTap: () async {
                            final d = await pickQualityDate(
                              ctx,
                              initial: when,
                              last: DateTime.now(),
                            );
                            if (d != null) setState(() => when = d);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: refCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Commission reference (optional)',
                            border: OutlineInputBorder(),
                          ),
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
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Save'),
                    ),
                  ],
                ),
          ),
    );
    if (ok == true) {
      await c.markLodged(notifiedAt: when, commissionReference: refCtrl.text);
    }
  } finally {
    refCtrl.dispose();
  }
}

Future<void> _showCreateDialog(
  BuildContext context,
  CommissionNotificationsController c,
) async {
  final summaryCtrl = TextEditingController();
  final refCtrl = TextEditingController();
  var type = CommissionNotificationType.other;
  DateTime? eventDate;
  DateTime? notifiedAt;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Log Commission notification'),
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
                              labelText: 'Type',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final t in CommissionNotificationType.all)
                                DropdownMenuItem(
                                  value: t,
                                  child: Text(
                                    CommissionNotificationType.label(t),
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => type = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Event date',
                            valueText:
                                eventDate == null ? '' : _shortDate(eventDate),
                            onTap: () async {
                              final d = await pickQualityDate(
                                ctx,
                                initial: eventDate,
                              );
                              if (d != null) setState(() => eventDate = d);
                            },
                            onClear: () => setState(() => eventDate = null),
                          ),
                          const SizedBox(height: 12),
                          QualityPickerField(
                            label: 'Notified on (if already lodged)',
                            valueText:
                                notifiedAt == null
                                    ? ''
                                    : _shortDate(notifiedAt),
                            onTap: () async {
                              final d = await pickQualityDate(
                                ctx,
                                initial: notifiedAt,
                                last: DateTime.now(),
                              );
                              if (d != null) setState(() => notifiedAt = d);
                            },
                            onClear: () => setState(() => notifiedAt = null),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: refCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Commission reference (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: summaryCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Summary',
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
                        if (summaryCtrl.text.trim().isEmpty) {
                          AppToast.error(
                            'Commission notification',
                            'Add a short summary',
                          );
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Log'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    await c.create(
      notificationType: type,
      eventDate: eventDate,
      notifiedAt: notifiedAt,
      commissionReference: refCtrl.text,
      summary: summaryCtrl.text,
    );
  } finally {
    summaryCtrl.dispose();
    refCtrl.dispose();
  }
}
