import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../data/models/eligibility_as_of_models.dart';

/// Green/red chip answering "were worker credentials valid on the shift date?"
class VisitCredentialValidityChip extends StatelessWidget {
  const VisitCredentialValidityChip({super.key, required this.validity});

  final CredentialValidityOnDateOut validity;

  @override
  Widget build(BuildContext context) {
    final ok = validity.ok;
    final color = ok ? const Color(0xFF15803D) : AppColors.error;
    final bg = ok ? const Color(0xFFDCFCE7) : AppColors.errorBackground;

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      title: Align(
        alignment: Alignment.centerLeft,
        child: Chip(
          avatar: Icon(
            ok ? Icons.verified_outlined : Icons.warning_amber_outlined,
            size: 18,
            color: color,
          ),
          label: Text(
            ok
                ? 'Worker credentials valid on shift date'
                : 'Worker credentials not valid on shift date',
            style: TextStyle(color: color, fontSize: 13),
          ),
          backgroundColor: bg,
          visualDensity: VisualDensity.compact,
        ),
      ),
      subtitle: Text(
        'As of ${formatVisitDate(validity.asOf)} · '
        '${validity.requirementsChecked} requirement(s) checked',
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
      children: [
        if (validity.failingRequirements.isEmpty)
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'All checked requirements were satisfied on that date.',
            ),
          )
        else
          for (final r in validity.failingRequirements)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• ${humanizeLabel(r.category)}: ${humanizeLabel(r.reason)}'
                  '${r.message != null ? ' — ${r.message}' : ''}',
                ),
              ),
            ),
      ],
    );
  }
}
