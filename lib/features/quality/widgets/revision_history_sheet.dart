import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/errors/app_failure.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../visits/data/repositories/visits_repository.dart';
import '../data/models/revision_history_models.dart';

Future<void> showFormSubmissionRevisionHistory({
  required BuildContext context,
  required String visitId,
  required String templateId,
  String? title,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (ctx) => _RevisionHistorySheet(
          title: title ?? 'Progress note revisions',
          loader: () async {
            final repo = Get.find<VisitsRepository>();
            final raw = await repo.getFormSubmissionRevisions(
              visitId: visitId,
              templateId: templateId,
            );
            final parsed = FormSubmissionRevisionsOut.fromJson(raw);
            return [
              for (final r in parsed.revisions)
                _RevisionItem(
                  revisionNo: r.revisionNo,
                  changeKind: r.changeKind,
                  when: r.validFrom ?? r.validTo,
                  actor: r.changedByUserId ?? r.submittedByUserId,
                  summary: [
                    if (r.isBackfilled) 'Backfilled',
                    if (r.amendedAfterBilling) 'Amended after billing',
                    if (r.amendmentReason?.isNotEmpty == true)
                      'Reason: ${r.amendmentReason}',
                    if (r.backfillReason?.isNotEmpty == true)
                      'Backfill: ${r.backfillReason}',
                  ].join(' · '),
                  body: r.payloadJson,
                ),
            ];
          },
        ),
  );
}

Future<void> showSupportPlanRevisionHistory({
  required BuildContext context,
  required String clientId,
  required String planId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (ctx) => _RevisionHistorySheet(
          title: 'Support plan revisions',
          loader: () async {
            final repo = Get.find<ClientsRepository>();
            final raw = await repo.getSupportPlanRevisions(clientId, planId);
            final parsed = SupportPlanRevisionsOut.fromJson(raw);
            return [
              for (final r in parsed.revisions)
                _RevisionItem(
                  revisionNo: r.revisionNo,
                  changeKind: r.changeKind,
                  when: r.validFrom ?? r.validTo,
                  actor: r.changedByUserId,
                  summary: r.status == null ? '' : 'Status: ${r.status}',
                  body: r.body ?? const {},
                ),
            ];
          },
        ),
  );
}

class _RevisionItem {
  const _RevisionItem({
    required this.revisionNo,
    required this.changeKind,
    required this.body,
    this.when,
    this.actor,
    this.summary = '',
  });

  final int revisionNo;
  final String changeKind;
  final DateTime? when;
  final String? actor;
  final String summary;
  final Map<String, dynamic> body;
}

class _RevisionHistorySheet extends StatefulWidget {
  const _RevisionHistorySheet({required this.title, required this.loader});

  final String title;
  final Future<List<_RevisionItem>> Function() loader;

  @override
  State<_RevisionHistorySheet> createState() => _RevisionHistorySheetState();
}

class _RevisionHistorySheetState extends State<_RevisionHistorySheet> {
  bool _loading = true;
  String? _error;
  List<_RevisionItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.loader();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.75;
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text(
              'Read-only timeline of prior versions (newest first).',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
              )
            else if (_items.isEmpty)
              const Expanded(child: Center(child: Text('No prior revisions.')))
            else
              Expanded(
                child: ListView.separated(
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final item = _items[i];
                    return ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        'Revision ${item.revisionNo} · '
                        '${humanizeLabel(item.changeKind)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        [
                          if (item.when != null)
                            formatVisitDateTime(item.when!),
                          if (item.actor != null) 'by ${item.actor}',
                          if (item.summary.isNotEmpty) item.summary,
                        ].join(' · '),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: SelectableText(
                            const JsonEncoder.withIndent(
                              '  ',
                            ).convert(item.body),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
