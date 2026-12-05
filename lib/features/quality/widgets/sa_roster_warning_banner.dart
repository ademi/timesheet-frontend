import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';
import '../utils/sa_roster_warning.dart';

/// Non-blocking banner for `sa_missing:{client_id}` roster/publish warnings.
class SaRosterWarningBanner extends StatelessWidget {
  const SaRosterWarningBanner({
    super.key,
    required this.warnings,
    this.nameFor,
    this.title = saMissingBannerTitle,
  });

  /// Raw warning codes (non-SA codes are ignored).
  final List<String> warnings;
  final String? Function(String clientId)? nameFor;
  final String title;

  @override
  Widget build(BuildContext context) {
    final sa = filterSaMissingWarnings(warnings);
    if (sa.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.openSlotBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.openSlot.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            saMissingBannerBody,
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          for (final w in sa)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• '),
                  Expanded(
                    child: Text(
                      saMissingParticipantLine(w, nameFor: nameFor),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
