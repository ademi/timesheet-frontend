import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../quality/widgets/quality_form_helpers.dart';
import '../data/models/visit_models.dart';

/// Single progress-note row on the staff visit detail (G12 audit quality):
/// explicit author + role, Late entry pill, linked goals, History action.
class VisitProgressNoteCard extends StatelessWidget {
  const VisitProgressNoteCard({
    super.key,
    required this.submission,
    required this.onHistory,
  });

  final VisitFormSubmissionOut submission;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final sub = submission;
    final name = sub.authorName?.trim() ?? '';
    final role = sub.authorRole?.trim() ?? '';
    final author = name.isEmpty ? 'Author unknown' : name;
    final roleLabel = role.isEmpty ? null : humanizeLabel(role);

    final meta = <String>[
      if (sub.isBackfilled) 'Backfilled',
      if (sub.updatedAt != null) formatVisitDateTime(sub.updatedAt!),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.slate200),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Form ${sub.formTemplateId}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Author: $author',
                        key: const Key('note-author-name'),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textDark,
                        ),
                      ),
                      if (roleLabel != null)
                        QualityPill(
                          key: const Key('note-author-role'),
                          label: roleLabel,
                        ),
                      if (sub.isLateEntry)
                        QualityPill(
                          key: const Key('note-late-entry-pill'),
                          label: sub.lateEntryMinutes != null
                              ? 'Late entry · ${sub.lateEntryMinutes} min'
                              : 'Late entry',
                          fg: QualityPill.amberFg,
                          bg: QualityPill.amberBg,
                          icon: Icons.schedule,
                        ),
                    ],
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      meta.join(' · '),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                  if (sub.linkedGoalIds.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      sub.linkedGoalIds.length == 1
                          ? '1 linked goal: ${sub.linkedGoalIds.first}'
                          : '${sub.linkedGoalIds.length} linked goals: '
                              '${sub.linkedGoalIds.join(', ')}',
                      key: const Key('note-linked-goals'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            TextButton(onPressed: onHistory, child: const Text('History')),
          ],
        ),
      ),
    );
  }
}
