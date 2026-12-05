import 'package:flutter/material.dart';

import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../compliance_ops/widgets/notification_bell_button.dart';

/// Stub screen for Quality & Compliance sections landing in later FE phases.
class QualitySectionPlaceholderView extends StatelessWidget {
  const QualitySectionPlaceholderView({
    super.key,
    required this.title,
    required this.blurb,
  });

  final String title;
  final String blurb;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => AppNavigator.go(AppRoutes.staffCompliance),
        ),
        actions: shellAppBarActions(),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            width: PageContentWidth.narrow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  blurb,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Helps maintain records commonly sampled in NDIS audits. '
                  'This section will be available in a later release.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 24),
                OutlinedButton(
                  onPressed: () => AppNavigator.go(AppRoutes.staffCompliance),
                  child: const Text('Back to Quality & Compliance'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
