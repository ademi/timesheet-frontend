import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';

/// Date picker (date only) used across QMS registers.
Future<DateTime?> pickQualityDate(
  BuildContext context, {
  DateTime? initial,
  DateTime? first,
  DateTime? last,
}) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: first ?? DateTime(now.year - 10),
    lastDate: last ?? DateTime(now.year + 10),
  );
}

/// Date + time picker; returns local [DateTime].
Future<DateTime?> pickQualityDateTime(
  BuildContext context, {
  DateTime? initial,
}) async {
  final base = initial ?? DateTime.now();
  final date = await showDatePicker(
    context: context,
    initialDate: base,
    firstDate: DateTime(base.year - 10),
    lastDate: DateTime(base.year + 10),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(base),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

/// White rounded surface matching other quality tiles.
class QualityCard extends StatelessWidget {
  const QualityCard({
    super.key,
    required this.child,
    this.onTap,
    this.highlight = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlight ? AppColors.errorBackground : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: highlight ? Border.all(color: AppColors.error) : null,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: box,
    );
  }
}

/// Small rounded label pill.
class QualityPill extends StatelessWidget {
  const QualityPill({
    super.key,
    required this.label,
    this.fg = AppColors.slate700,
    this.bg = AppColors.slate200,
    this.icon,
  });

  final String label;
  final Color fg;
  final Color bg;
  final IconData? icon;

  /// Amber "approaching" palette.
  static const Color amberFg = Color(0xFF92400E);
  static const Color amberBg = Color(0xFFFEF3C7);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Muted label above a value (detail panes).
class QualityLabeledValue extends StatelessWidget {
  const QualityLabeledValue({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 2),
          Text(value.trim().isEmpty ? '—' : value),
        ],
      ),
    );
  }
}

/// Read-only text field that opens a picker when tapped.
class QualityPickerField extends StatelessWidget {
  const QualityPickerField({
    super.key,
    required this.label,
    required this.valueText,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String valueText;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon:
              onClear != null && valueText.isNotEmpty
                  ? IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: onClear,
                  )
                  : const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(
          valueText.isEmpty ? 'Not set' : valueText,
          style: TextStyle(
            color: valueText.isEmpty ? AppColors.textMuted : null,
          ),
        ),
      ),
    );
  }
}
