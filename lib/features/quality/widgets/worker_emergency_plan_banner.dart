import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../controllers/worker_emergency_ack_controller.dart';

/// Contractor home banner listing emergency plans awaiting acknowledgement.
///
/// Renders nothing unless a [WorkerEmergencyAckController] is registered and
/// has pending plans, so it is safe to drop into any home layout.
class WorkerEmergencyPlanBanner extends StatelessWidget {
  const WorkerEmergencyPlanBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<WorkerEmergencyAckController>()) {
      return const SizedBox.shrink();
    }
    final c = Get.find<WorkerEmergencyAckController>();
    return Obx(() {
      if (!c.showBanner) return const SizedBox.shrink();
      final n = c.pending.length;
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: MaterialBanner(
          key: const ValueKey('worker-emergency-plan-banner'),
          leading: const Icon(
            Icons.health_and_safety_outlined,
            color: AppColors.openSlot,
          ),
          backgroundColor: AppColors.openSlotBackground,
          content: Text(
            n == 1
                ? '1 emergency plan needs your acknowledgement'
                : '$n emergency plans need your acknowledgement',
          ),
          actions: [
            TextButton(
              onPressed: () => WorkerEmergencyAckSheet.show(context, c),
              child: const Text('Review'),
            ),
            TextButton(onPressed: c.dismiss, child: const Text('Dismiss')),
          ],
        ),
      );
    });
  }
}

/// Bottom sheet listing pending plans with one-tap acknowledgement.
class WorkerEmergencyAckSheet {
  WorkerEmergencyAckSheet._();

  static Future<void> show(
    BuildContext context,
    WorkerEmergencyAckController controller,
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

  final WorkerEmergencyAckController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final plans = controller.pending.toList(growable: false);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Emergency & disaster plans',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Confirm you have read and understood each plan.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            if (plans.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('All caught up — nothing to acknowledge.'),
              )
            else
              for (final p in plans) ...[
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
                              p.scopeDisplay,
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
