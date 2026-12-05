import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';

/// Shown when the caller has read/export permissions but not manage.
class QualityReadOnlyBanner extends StatelessWidget {
  const QualityReadOnlyBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'Read-only access. Create, edit, and delete actions are hidden for this role.',
        style: TextStyle(fontSize: 13),
      ),
    );
  }
}
