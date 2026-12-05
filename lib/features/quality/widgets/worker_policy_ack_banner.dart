import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../controllers/worker_policy_ack_controller.dart';

/// Contractor home banner listing policies awaiting acknowledgement.
///
/// Renders nothing unless a [WorkerPolicyAckController] is registered and has
/// pending policies, so it is safe to drop into any home layout.
class WorkerPolicyAckBanner extends StatelessWidget {
  const WorkerPolicyAckBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<WorkerPolicyAckController>()) {
      return const SizedBox.shrink();
    }
    final c = Get.find<WorkerPolicyAckController>();
    return Obx(() {
      if (!c.showBanner) return const SizedBox.shrink();
      final n = c.pending.length;
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: MaterialBanner(
          key: const ValueKey('worker-policy-ack-banner'),
          leading: const Icon(
            Icons.menu_book_outlined,
            color: AppColors.openSlot,
          ),
          backgroundColor: AppColors.openSlotBackground,
          content: Text(
            n == 1
                ? '1 policy needs your acknowledgement'
                : '$n policies need your acknowledgement',
          ),
          actions: [
            TextButton(
              onPressed: () => WorkerPolicyAckSheet.show(context, c),
              child: const Text('Review'),
            ),
            TextButton(onPressed: c.dismiss, child: const Text('Dismiss')),
          ],
        ),
      );
    });
  }
}

/// Bottom sheet listing pending policies with one-tap acknowledgement.
class WorkerPolicyAckSheet {
  WorkerPolicyAckSheet._();

  static Future<void> show(
    BuildContext context,
    WorkerPolicyAckController controller,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _AckList(controller: controller),
    );
  }
}

class _AckList extends StatelessWidget {
  const _AckList({required this.controller});

  final WorkerPolicyAckController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final policies = controller.pending.toList(growable: false);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Policies', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text(
              'Confirm you have read and understood each policy.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            if (policies.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('All caught up — nothing to acknowledge.'),
              )
            else
              for (final p in policies) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              p.version == null
                                  ? p.categoryLabel
                                  : '${p.categoryLabel} · v${p.version}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed:
                            controller.isAcking.value
                                ? null
                                : () => controller.acknowledge(p.id),
                        child: const Text('Acknowledge'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    });
  }
}
