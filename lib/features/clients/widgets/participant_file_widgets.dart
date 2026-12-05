import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';
import '../../quality/widgets/quality_form_helpers.dart' show QualityPill;
import '../data/models/participant_file_models.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `5 Dec 2026`, or an em dash for null.
String fmtParticipantDate(DateTime? d) {
  if (d == null) return '—';
  final l = d.isUtc ? d.toLocal() : d;
  return '${l.day} ${_months[l.month - 1]} ${l.year}';
}

String humanizeKey(String? key) {
  if (key == null || key.isEmpty) return '—';
  final spaced = key.replaceAll('_', ' ');
  return spaced[0].toUpperCase() + spaced.substring(1);
}

/// Review-due chip. Hidden when there is no due date.
class ReviewDueChip extends StatelessWidget {
  const ReviewDueChip({super.key, required this.due, this.state});

  final DateTime? due;

  /// Override (e.g. suppress the chip for superseded rows).
  final ReviewDueState? state;

  @override
  Widget build(BuildContext context) {
    final d = due;
    final s = state ?? reviewDueState(d);
    if (d == null || s == ReviewDueState.none) return const SizedBox.shrink();
    final days = daysUntil(d);
    switch (s) {
      case ReviewDueState.overdue:
        final n = -days;
        return QualityPill(
          key: const ValueKey('review-due-chip'),
          label: 'Review overdue · $n day${n == 1 ? '' : 's'}',
          fg: AppColors.error,
          bg: AppColors.errorBackground,
          icon: Icons.error_outline,
        );
      case ReviewDueState.dueSoon:
        return QualityPill(
          key: const ValueKey('review-due-chip'),
          label: days == 0 ? 'Review due today' : 'Review due in $days d',
          fg: QualityPill.amberFg,
          bg: QualityPill.amberBg,
          icon: Icons.schedule,
        );
      case ReviewDueState.ok:
        return QualityPill(
          key: const ValueKey('review-due-chip'),
          label: 'Review ${fmtParticipantDate(d)}',
          fg: AppColors.slate700,
          bg: AppColors.slate200,
          icon: Icons.event_available_outlined,
        );
      case ReviewDueState.none:
        return const SizedBox.shrink();
    }
  }
}

class AgreementStatusPill extends StatelessWidget {
  const AgreementStatusPill({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case 'active':
        return const QualityPill(
          label: 'Active',
          fg: AppColors.success,
          bg: AppColors.successBackground,
        );
      case 'expired':
        return const QualityPill(
          label: 'Expired',
          fg: AppColors.error,
          bg: AppColors.errorBackground,
        );
      case 'superseded':
        return const QualityPill(label: 'Superseded');
      case 'draft':
        return const QualityPill(
          label: 'Draft',
          fg: QualityPill.amberFg,
          bg: QualityPill.amberBg,
        );
      default:
        return QualityPill(label: humanizeKey(status));
    }
  }
}

class RiskLevelPill extends StatelessWidget {
  const RiskLevelPill({super.key, required this.level, this.prefix});

  final String level;
  final String? prefix;

  @override
  Widget build(BuildContext context) {
    final label = '${prefix ?? ''}${humanizeKey(level)}';
    switch (level) {
      case 'critical':
        return QualityPill(
          label: label,
          fg: AppColors.error,
          bg: AppColors.errorBackground,
          icon: Icons.warning_amber_rounded,
        );
      case 'high':
        return QualityPill(
          label: label,
          fg: AppColors.openSlot,
          bg: AppColors.openSlotBackground,
        );
      case 'medium':
        return QualityPill(
          label: label,
          fg: QualityPill.amberFg,
          bg: QualityPill.amberBg,
        );
      case 'low':
        return QualityPill(
          label: label,
          fg: AppColors.success,
          bg: AppColors.successBackground,
        );
      default:
        return QualityPill(label: label);
    }
  }
}

/// Tappable date field used by the agreement / risk dialogs.
class ParticipantDateField extends StatelessWidget {
  const ParticipantDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: firstDate ?? DateTime(2000),
          lastDate: lastDate ?? DateTime(now.year + 10),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon:
              value == null
                  ? const Icon(Icons.calendar_today_outlined, size: 18)
                  : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => onChanged(null),
                  ),
        ),
        child: Text(value == null ? 'Select date' : fmtParticipantDate(value)),
      ),
    );
  }
}

/// Client-header banner: review-overdue / expiring consent & file documents.
/// Red when any item is overdue, amber otherwise.
class DocumentExpiryBanner extends StatelessWidget {
  const DocumentExpiryBanner({
    super.key,
    required this.items,
    this.onTapItem,
    this.maxRows = 4,
  });

  final List<DocumentExpiryDigestItem> items;
  final void Function(DocumentExpiryDigestItem item)? onTapItem;
  final int maxRows;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final overdue = items.any((i) => i.isOverdue);
    final fg = overdue ? AppColors.error : AppColors.openSlot;
    final shown = items.take(maxRows).toList();
    return Container(
      key: const ValueKey('document-expiry-banner'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            overdue ? AppColors.errorBackground : AppColors.openSlotBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_busy_outlined, color: fg, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  overdue
                      ? 'File documents need attention'
                      : 'File documents expiring soon',
                  style: TextStyle(fontWeight: FontWeight.w600, color: fg),
                ),
              ),
            ],
          ),
          for (final item in shown)
            InkWell(
              onTap: onTapItem == null ? null : () => onTapItem!(item),
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.summary,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    if (onTapItem != null)
                      const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ),
          if (items.length > shown.length)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '+${items.length - shown.length} more',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Card shell shared by agreement / risk rows.
class ParticipantFileCard extends StatelessWidget {
  const ParticipantFileCard({super.key, required this.child, this.highlight});

  final Widget child;
  final bool? highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlight == true ? AppColors.success : AppColors.divider,
        ),
      ),
      child: child,
    );
  }
}

class ParticipantFileKv extends StatelessWidget {
  const ParticipantFileKv(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
