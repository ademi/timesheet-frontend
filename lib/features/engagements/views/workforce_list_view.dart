import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/widgets/profile_photo_editor.dart';
import '../../compliance_ops/widgets/notification_bell_button.dart';
import '../controllers/workforce_controller.dart';
import '../data/models/engagement_models.dart';

String _statusChipLabel(String status) => engagementStatusLabel(status);

class WorkforceListView extends GetView<WorkforceController> {
  const WorkforceListView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Support workers'),
        actions: [
          if (controller.canReadCredentials)
            IconButton(
              tooltip: 'Screening register',
              onPressed: () =>
                  AppNavigator.push(AppRoutes.staffWorkforceScreeningRegister),
              icon: const Icon(Icons.badge_outlined),
            ),
          if (controller.canReadCredentials)
            IconButton(
              tooltip: 'Risk-assessed roles',
              onPressed: () =>
                  AppNavigator.push(AppRoutes.staffWorkforceRiskAssessedRoles),
              icon: const Icon(Icons.work_outline),
            ),
          if (controller.canReadTraining)
            IconButton(
              tooltip: 'Training & supervision',
              onPressed: () =>
                  AppNavigator.push(AppRoutes.staffWorkforceTraining),
              icon: const Icon(Icons.school_outlined),
            ),
          if (controller.canInvite)
            IconButton(
              tooltip: 'Import CSV',
              onPressed:
                  () => AppNavigator.push(AppRoutes.staffWorkforceImport),
              icon: const Icon(Icons.upload_file_outlined),
            ),
          ...shellAppBarActions(),
        ],
      ),
      floatingActionButton:
          controller.canInvite
              ? FloatingActionButton.extended(
                heroTag: 'workforce-invite',
                onPressed: () => AppNavigator.push(AppRoutes.staffWorkforceInvite),
                backgroundColor: AppColors.cta,
                foregroundColor: AppColors.onCta,
                icon: const Icon(Icons.mail_outline),
                label: const Text('Invite'),
              )
              : null,
      body: Obx(() {
        final err = controller.errorMessage.value;
        if (controller.isLoading.value &&
            controller.items.isEmpty &&
            controller.pendingInvites.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final pending = controller.filteredPendingInvites;
        final engagements = controller.filtered;
        return RefreshIndicator(
          onRefresh: controller.load,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: PageContent(
                  child: _WorkforceStatusFilters(controller: controller),
                ),
              ),
              Expanded(
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    PageContent(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (err != null) ...[
                            Material(
                              color: AppColors.errorBackground,
                              borderRadius: BorderRadius.circular(8),
                              child: ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                title: Text(
                                  err,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                  ),
                                ),
                                trailing: IconButton(
                                  tooltip: 'Dismiss',
                                  onPressed: controller.clearError,
                                  icon: const Icon(
                                    Icons.close,
                                    color: AppColors.error,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          for (final invite in pending)
                            Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.slate600
                                      .withValues(alpha: 0.12),
                                  child: const Icon(
                                    Icons.mail_outline,
                                    color: AppColors.slate600,
                                  ),
                                ),
                                title: Text(invite.email),
                                subtitle: Text(
                                  [
                                    'Status: Invited',
                                    if (invite.phone != null &&
                                        invite.phone!.trim().isNotEmpty)
                                      invite.phone!,
                                    'Expires ${invite.expiresAt.toLocal()}',
                                  ].join(' · '),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (controller.canInvite) ...[
                                      _EditContactButton(
                                        busy:
                                            controller.updatingInviteId.value ==
                                            invite.id,
                                        onPressed:
                                            () => controller
                                                .updatePendingInviteContact(
                                                  invite,
                                                ),
                                      ),
                                      const SizedBox(width: 4),
                                      _ReEmailButton(
                                        busy:
                                            controller
                                                .resendingInviteId
                                                .value ==
                                            invite.id,
                                        onPressed:
                                            () => controller
                                                .resendPendingInvite(invite),
                                      ),
                                    ],
                                    const SizedBox(width: 8),
                                    const _StatusChip(status: 'invited'),
                                  ],
                                ),
                              ),
                            ),
                          for (final e in engagements)
                            Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: Obx(() {
                                  final photo =
                                      controller.photosByContractor[e
                                          .contractorId];
                                  return ProfilePhotoEditor(
                                    networkUrl: photo?.downloadUrl,
                                    documentId: photo?.documentId,
                                    readOnly: true,
                                    size: 48,
                                    showLabel: false,
                                  );
                                }),
                                title: Text(e.displayName),
                                subtitle: Text(
                                  controller.isExpiringFilter
                                      ? [
                                        'Status: ${e.statusLabel}',
                                        if (controller
                                                .expiringCredentialsSubtitle(
                                                  e,
                                                ) !=
                                            null)
                                          controller
                                              .expiringCredentialsSubtitle(e)!,
                                      ].join(' · ')
                                      : 'Status: ${e.statusLabel}',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (controller.canInvite &&
                                        e.isInvited) ...[
                                      _ReEmailButton(
                                        busy:
                                            controller
                                                .resendingInviteId
                                                .value ==
                                            e.id,
                                        onPressed:
                                            () => controller
                                                .resendEngagementInviteEmail(e),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    _StatusChip(status: e.status),
                                  ],
                                ),
                                onTap:
                                    controller.isExpiringFilter
                                        ? () =>
                                            controller.openCredentialReview(e)
                                        : () => controller.openDetail(e),
                              ),
                            ),
                          if (controller.isLoadingCredentials.value &&
                              (controller.isExpiringFilter ||
                                  controller.isMissingDocsFilter) &&
                              engagements.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (pending.isEmpty && engagements.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 48),
                              child: Center(
                                child: Column(
                                  children: [
                                    Text(
                                      controller.isAllFilter
                                          ? 'No support workers yet.'
                                          : controller.isExpiringFilter
                                          ? 'No workers with screening credentials expiring within 30 days.'
                                          : 'No support workers match this filter.',
                                      style: const TextStyle(
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    if (controller.isAllFilter &&
                                        controller.canInvite) ...[
                                      const SizedBox(height: 16),
                                      TextButton.icon(
                                        onPressed:
                                            () => AppNavigator.push(
                                              AppRoutes.staffWorkforceInvite,
                                            ),
                                        icon: const Icon(Icons.mail_outline),
                                        label: const Text('Invite support worker'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _WorkforceStatusFilters extends StatefulWidget {
  const _WorkforceStatusFilters({required this.controller});

  final WorkforceController controller;

  @override
  State<_WorkforceStatusFilters> createState() =>
      _WorkforceStatusFiltersState();
}

class _WorkforceStatusFiltersState extends State<_WorkforceStatusFilters> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        },
      ),
      child: Scrollbar(
        controller: _scrollController,
        thumbVisibility: true,
        interactive: true,
        child: SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 4),
          child: Obx(() {
            final loadingCreds = controller.isLoadingCredentials.value;
            return Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('All'),
                    selected: controller.isAllFilter,
                    onSelected: (_) => controller.selectListFilter(null),
                  ),
                ),
                for (final s in engagementStatuses)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(_statusChipLabel(s)),
                      selected: controller.isStatusSelected(s),
                      onSelected:
                          (selected) => controller.selectListFilter(
                            selected ? s : null,
                          ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Missing required docs'),
                        if (loadingCreds &&
                            controller.isMissingDocsFilter) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    selected: controller.isMissingDocsFilter,
                    onSelected:
                        loadingCreds
                            ? null
                            : (selected) => controller.selectListFilter(
                              selected
                                  ? WorkforceController.filterMissingDocs
                                  : null,
                            ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Expiring credentials'),
                        if (loadingCreds && controller.isExpiringFilter) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    selected: controller.isExpiringFilter,
                    onSelected:
                        loadingCreds
                            ? null
                            : (selected) => controller.selectListFilter(
                              selected
                                  ? WorkforceController.filterExpiring
                                  : null,
                            ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _EditContactButton extends StatelessWidget {
  const _EditContactButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    return TextButton(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: onPressed,
      child: const Text('Edit'),
    );
  }
}

class _ReEmailButton extends StatelessWidget {
  const _ReEmailButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    return TextButton(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: onPressed,
      child: const Text('Re-email'),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'active' => AppColors.success,
      'suspended' || 'ended' => AppColors.error,
      'approved' => AppColors.primary,
      'awaiting_approval' => const Color(0xFFCA8A04),
      _ => AppColors.slate600,
    };
    return Chip(
      label: Text(
        engagementStatusLabel(status),
        style: TextStyle(color: color, fontSize: 11),
      ),
      visualDensity: VisualDensity.compact,
      backgroundColor: color.withValues(alpha: 0.12),
    );
  }
}
