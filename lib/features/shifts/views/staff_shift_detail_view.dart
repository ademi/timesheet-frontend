import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../app/views/widgets/app_back_button.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/async_action.dart';
import '../../../shared/widgets/eligibility_incomplete_panel.dart';
import '../../quality/utils/sa_roster_warning.dart';
import '../../quality/widgets/sa_roster_warning_banner.dart';
import '../../shifts/data/models/shift_models.dart';
import '../../shifts/data/models/shift_travel_models.dart';
import '../../shifts/utils/allocation_math.dart';
import '../../shifts/utils/participant_display.dart';
import '../../shifts/utils/travel_item_rules.dart';
import '../../shifts/widgets/shift_slot_pips.dart';
import '../../sil/data/models/sil_models.dart';
import '../../visits/controllers/staff_visits_controller.dart';

String _fmt(DateTime dt) => formatVisitDateTime(dt);

String _travelPrimaryLabel(ShiftTravelOut travel) {
  if (travel.isLabour) {
    return '${formatTravelQty(hoursToMinutes(travel.quantity))} min · Provider Travel';
  }
  final code = travel.supportItemCode;
  final qty = '${formatTravelQty(travel.quantity)} km';
  if (code == null || code.isEmpty) return qty;
  return '$code · $qty';
}

class StaffShiftDetailView extends StatefulWidget {
  const StaffShiftDetailView({super.key});

  @override
  State<StaffShiftDetailView> createState() => _StaffShiftDetailViewState();
}

class _StaffShiftDetailViewState extends State<StaffShiftDetailView> {
  @override
  void initState() {
    super.initState();
    final c = Get.find<StaffVisitsController>();
    c.hydrateShiftFromArgs();
    c.refreshSelectedShift(includeTravel: true);
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<StaffVisitsController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: AppRoutes.staffVisits),
        title: const Text('Shift'),
      ),
      body: Obx(() {
        final shift = controller.selectedShift.value;
        final err = controller.errorMessage.value;
        if (shift == null) {
          if (controller.isRefreshing.value) {
            return const Center(child: CircularProgressIndicator());
          }
          return const Center(child: Text('Shift not loaded.'));
        }
        final active = activeParticipants(shift.participants);
        final n = active.length;
        final values = [for (final p in active) p.allocationValue ?? 0.0];
        final equal =
            active.isNotEmpty && sumsTo100(values) && looksEqualSplit(values);
        return Column(
          children: [
            if (controller.isRefreshing.value)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PageContent(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (err != null) ...[
                          _ErrorBox(err),
                          const SizedBox(height: 12),
                        ],
                        if (controller.credentialGateReasons.isNotEmpty) ...[
                          EligibilityIncompletePanel(
                            title: 'Screening / credentials incomplete',
                            reasons:
                                controller.credentialGateReasons.toList(),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (controller.saGateReasons.isNotEmpty) ...[
                          SaRosterWarningBanner(
                            title: saGateOverrideTitle,
                            warnings: controller.saGateReasons.toList(),
                            nameFor: controller.saParticipantName,
                          ),
                          const SizedBox(height: 12),
                        ] else if (mergeSaMissingWarnings(
                          controller.saGateWarnings,
                          shift.warnings,
                        ).isNotEmpty) ...[
                          SaRosterWarningBanner(
                            warnings: mergeSaMissingWarnings(
                              controller.saGateWarnings,
                              shift.warnings,
                            ),
                            nameFor: controller.saParticipantName,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (controller.canManage &&
                            shift.status == 'draft') ...[
                          _PublishStrip(
                            shift: shift,
                            participantCount: n,
                            equalSplit: equal,
                            isSaving: controller.isSaving.value,
                            onPublish: controller.publishSelectedShift,
                            onSetupPublish: controller.openPublishWizard,
                          ),
                          const SizedBox(height: 16),
                        ],
                        Text(shift.jobTitle, style: Get.textTheme.titleMedium),
                        Builder(
                          builder: (_) {
                            final place = shiftPlaceDisplayLabel(
                              placeLabel: shift.placeLabel,
                              locationLabel: shift.locationLabel,
                            );
                            final people = shiftParticipantsSummaryLabel(
                              active.map((p) => p.participantName),
                            );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (place != null)
                                  Text(
                                    place,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                if (people.isNotEmpty)
                                  Text(
                                    people,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        Text('Status: ${humanizeLabel(shift.status)}'),
                        Text('Start: ${_fmt(shift.scheduledStart)}'),
                        Text('End: ${_fmt(shift.scheduledEnd)}'),
                        const SizedBox(height: 16),
                        Text(
                          'NDIS support item',
                          style: Get.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        _ShiftNdisSupportItemBlock(
                          code: controller.shiftSupportItemCode.value,
                          name: controller.shiftSupportItemName.value,
                          loading: controller.isLoadingShiftSupportItem.value,
                          segmentTemplate: shift.segmentTemplate,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Staff:participant ${staffParticipantLabel(shift.workerCount, n)}',
                        ),
                        ShiftSlotPips(
                          requiredSlots: shift.requiredSlots,
                          filledSlots: shift.filledSlots,
                        ),
                        Text(
                          '${shift.filledSlots} of ${shift.requiredSlots} filled · '
                          '${shift.openSlots} open',
                        ),
                        if (shift.status == 'draft' &&
                            controller.canManage) ...[
                          const SizedBox(height: 12),
                          _WorkerCountEditor(
                            workerCount: shift.workerCount,
                            requiredSlots: shift.requiredSlots,
                            enabled: !controller.isSaving.value,
                            onSave: controller.patchSelectedShiftWorkerCount,
                          ),
                        ] else ...[
                          Text('Support workers planned: ${shift.workerCount}'),
                        ],
                        if (shift.warnings
                            .any((w) => !isSaMissingWarning(w))) ...[
                          const SizedBox(height: 8),
                          for (final w in shift.warnings.where(
                            (w) => !isSaMissingWarning(w),
                          ))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                silWarningLabel(w),
                                style: const TextStyle(
                                  color: AppColors.openSlot,
                                ),
                              ),
                            ),
                        ],
                        if (shift.accommodationSupportItemCode != null &&
                            shift.accommodationSupportItemCode!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Accommodation',
                            style: Get.textTheme.titleSmall,
                          ),
                          Text(
                            '${shift.accommodationSupportItemCode}'
                            '${shift.accommodationQuantity != null ? ' · qty ${shift.accommodationQuantity}' : ''}',
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _TravelSection(
                          shift: shift,
                          active: active,
                          controller: controller,
                        ),
                        const Divider(height: 32),
                        _ParticipantsSection(
                          shift: shift,
                          active: active,
                          canManage: controller.canManage,
                          isSaving:
                              controller.isSaving.value ||
                              controller.isRefreshing.value,
                          onEdit: controller.openEditGroup,
                          onRemove: controller.openRemoveParticipant,
                          onAttendance: controller.openParticipantAttendance,
                        ),
                        const Divider(height: 32),
                        Text('Assignments', style: Get.textTheme.titleMedium),
                        if (shift.assignments.isEmpty)
                          const Text('No workers assigned yet.'),
                        for (final a in shift.assignments)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(a.contractorName),
                            subtitle: Text(
                              '${humanizeLabel(a.source)} · ${humanizeLabel(a.status)}'
                              '${a.visitStatus != null ? ' · ${humanizeLabel(a.visitStatus!)}' : ''}',
                            ),
                            trailing:
                                controller.canManage && a.status == 'active'
                                    ? TextButton(
                                      onPressed:
                                          controller.isSaving.value
                                              ? null
                                              : () =>
                                                  controller.releaseAssignment(
                                                    shiftId: shift.id,
                                                    contractorId:
                                                        a.contractorId,
                                                    workerName:
                                                        a.contractorName,
                                                  ),
                                      child: const Text('Release'),
                                    )
                                    : const Icon(Icons.chevron_right),
                            onTap:
                                () => controller.openAssignmentVisit(a.visitId),
                          ),
                        if (controller.canManage &&
                            shift.status == 'draft' &&
                            shift.openSlots > 0) ...[
                          const Divider(height: 32),
                          Text(
                            'Assign worker',
                            style: Get.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Publish this shift first, then you can assign a worker.',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        if (controller.canManage &&
                            shift.status == 'published' &&
                            shift.openSlots > 0) ...[
                          const Divider(height: 32),
                          Text(
                            'Assign worker',
                            style: Get.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed:
                                controller.isSaving.value
                                    ? null
                                    : () => _showAssignPicker(
                                      context,
                                      controller,
                                      shift,
                                    ),
                            icon: const Icon(Icons.person_add_outlined),
                            label: const Text('Choose support worker'),
                          ),
                        ],
                        const Divider(height: 32),
                        _AllocationHistorySection(controller: controller),
                        if (controller.canManage &&
                            shift.status == 'published') ...[
                          const Divider(height: 32),
                          AsyncOutlinedButton(
                            onPressed: controller.cancelSelectedShift,
                            isLoading: controller.isSaving.value,
                            child: const Text('Cancel shift'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _showAssignPicker(
    BuildContext context,
    StaffVisitsController controller,
    ShiftOut shift,
  ) async {
    final engagements = controller.assignableEngagements;
    if (engagements.isEmpty) {
      await showDialog<void>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('Assign worker'),
              content: const Text('No assignable support workers found.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('OK'),
                ),
              ],
            ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Assign worker'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final e in engagements)
                  Builder(
                    builder: (context) {
                      final label = controller.availabilityLabelForAssign(
                        contractorId: e.contractorId,
                        shift: shift,
                      );
                      return ListTile(
                        title: Text(e.contractorName ?? e.contractorId),
                        trailing: Text(
                          label,
                          style: TextStyle(
                            color: switch (label) {
                              'Leave' => AppColors.error,
                              'Busy' => AppColors.openSlot,
                              'Outside hours' => AppColors.openSlot,
                              _ => AppColors.success,
                            },
                          ),
                        ),
                        onTap:
                            controller.isSaving.value
                                ? null
                                : () async {
                                  Navigator.pop(ctx);
                                  await controller.assignSelectedShift(
                                    e.contractorId,
                                  );
                                },
                      );
                    },
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }
}

class _TravelSection extends StatelessWidget {
  const _TravelSection({
    required this.shift,
    required this.active,
    required this.controller,
  });

  final ShiftOut shift;
  final List<ShiftParticipantOut> active;
  final StaffVisitsController controller;

  @override
  Widget build(BuildContext context) {
    final claims = shift.travelClaims;
    final canAdd =
        controller.canManage && active.isNotEmpty && claims.length < 16;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Travel', style: Get.textTheme.titleMedium)),
            if (canAdd)
              TextButton.icon(
                onPressed:
                    controller.isSaving.value
                        ? null
                        : () => controller.openTravelWizard(),
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ),
          ],
        ),
        if (controller.travelLoading.value)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          if (claims.isEmpty)
            const Text(
              'No travel claims',
              style: TextStyle(color: AppColors.textMuted),
            ),
          if (active.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Add participants first',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
          for (final travel in claims) ...[
            _TravelRow(
              travel: travel,
              splitLabel: _splitLabel(travel),
              canManage: controller.canManage,
              isSaving: controller.isSaving.value,
              onEdit: () => controller.openTravelWizard(existing: travel),
              onDelete: () => controller.deleteSelectedShiftTravel(travel),
            ),
            const Divider(height: 1),
          ],
          if (claims.length >= 16)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Maximum 16 travel rows reached.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
        ],
      ],
    );
  }

  String _splitLabel(ShiftTravelOut travel) {
    if (travel.apportionmentMode == TravelApportionmentMode.equal) {
      return 'Equal split';
    }
    for (final participant in active) {
      if (participant.id == travel.nominatedParticipantId) {
        return participant.participantName ?? participant.participantId;
      }
    }
    return 'Nominated participant';
  }
}

class _TravelRow extends StatelessWidget {
  const _TravelRow({
    required this.travel,
    required this.splitLabel,
    required this.canManage,
    required this.isSaving,
    required this.onEdit,
    required this.onDelete,
  });

  final ShiftTravelOut travel;
  final String splitLabel;
  final bool canManage;
  final bool isSaving;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(_travelPrimaryLabel(travel))),
                    if (travel.overCap == true) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.errorBackground,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Over-cap',
                          style: TextStyle(
                            color: AppColors.error,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    if (travel.isClaimed) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successBackground,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Claimed',
                          style: TextStyle(
                            color: AppColors.success,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  splitLabel,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
                if (travel.notes?.trim().isNotEmpty == true)
                  Text(
                    travel.notes!.trim(),
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                if (travel.isClaimed)
                  const Text(
                    'Void the claiming export first to make changes.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
              ],
            ),
          ),
          if (canManage && !travel.isClaimed) ...[
            TextButton(
              onPressed: isSaving ? null : onEdit,
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              child: const Text('Edit'),
            ),
            TextButton(
              onPressed: isSaving ? null : onDelete,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.error,
                minimumSize: const Size(44, 44),
              ),
              child: const Text('Delete'),
            ),
          ],
        ],
      ),
    );
  }
}

class _PublishStrip extends StatelessWidget {
  const _PublishStrip({
    required this.shift,
    required this.participantCount,
    required this.equalSplit,
    required this.isSaving,
    required this.onPublish,
    required this.onSetupPublish,
  });

  final ShiftOut shift;
  final int participantCount;
  final bool equalSplit;
  final bool isSaving;
  final Future<void> Function() onPublish;
  final Future<void> Function() onSetupPublish;

  @override
  Widget build(BuildContext context) {
    final useWizard = participantCount >= 2;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Publish', style: Get.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '$participantCount participant${participantCount == 1 ? '' : 's'} · '
            '${equalSplit ? 'equal' : 'custom'} · '
            'worker_count:${shift.workerCount}',
            style: const TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 12),
          if (useWizard)
            ElevatedButton(
              onPressed: isSaving ? null : onSetupPublish,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Set up publish'),
            )
          else
            AsyncElevatedButton(
              onPressed: onPublish,
              isLoading: isSaving,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Publish shift'),
            ),
        ],
      ),
    );
  }
}

class _WorkerCountEditor extends StatefulWidget {
  const _WorkerCountEditor({
    required this.workerCount,
    required this.requiredSlots,
    required this.enabled,
    required this.onSave,
  });

  final int workerCount;
  final int requiredSlots;
  final bool enabled;
  final Future<void> Function(int workerCount) onSave;

  @override
  State<_WorkerCountEditor> createState() => _WorkerCountEditorState();
}

class _WorkerCountEditorState extends State<_WorkerCountEditor> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.workerCount}');
  }

  @override
  void didUpdateWidget(covariant _WorkerCountEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workerCount != widget.workerCount) {
      _ctrl.text = '${widget.workerCount}';
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mismatch =
        (int.tryParse(_ctrl.text) ?? widget.workerCount) !=
        widget.requiredSlots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Support workers planned',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed:
                  widget.enabled
                      ? () {
                        final n = int.tryParse(_ctrl.text) ?? 1;
                        widget.onSave(n < 1 ? 1 : n);
                      }
                      : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                minimumSize: const Size(72, 48),
              ),
              child: const Text('Save'),
            ),
          ],
        ),
        if (mismatch)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Support workers planned differs from roster slots.',
              style: TextStyle(color: AppColors.openSlot),
            ),
          ),
      ],
    );
  }
}

class _ParticipantsSection extends StatelessWidget {
  const _ParticipantsSection({
    required this.shift,
    required this.active,
    required this.canManage,
    required this.isSaving,
    required this.onEdit,
    required this.onRemove,
    required this.onAttendance,
  });

  final ShiftOut shift;
  final List<ShiftParticipantOut> active;
  final bool canManage;
  final bool isSaving;
  final Future<void> Function() onEdit;
  final Future<void> Function(ShiftParticipantOut participant) onRemove;
  final Future<void> Function(ShiftParticipantOut participant) onAttendance;

  String _attendanceLabel(ShiftParticipantOut p) {
    switch (p.attendance) {
      case 'no_show':
        return 'No-show (not billed)';
      case 'partial':
        final m = p.attendedMinutes;
        return m == null ? 'Partial' : 'Partial · $m min';
      default:
        return 'Present';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDraft = shift.status == 'draft';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Participants', style: Get.textTheme.titleMedium),
            ),
            if (canManage && isDraft)
              TextButton(
                onPressed: isSaving ? null : onEdit,
                child: const Text('Edit'),
              ),
          ],
        ),
        if (active.length >= 2)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'One worker clocks this visit for the whole group. '
              'Attendance only changes who is billed.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ),
        if (active.isEmpty) const Text('No participants yet.'),
        for (final p in active) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            minVerticalPadding: 12,
            title: Text(p.participantName ?? p.participantId),
            subtitle: Text(
              [
                if (p.allocationValue != null)
                  '${p.allocationValue!.toStringAsFixed(2)}%'
                else
                  (p.allocationStrategy ?? 'allocation'),
                _attendanceLabel(p),
              ].join(' · '),
              style: const TextStyle(color: AppColors.textMuted),
            ),
            trailing:
                canManage
                    ? Wrap(
                      spacing: 4,
                      children: [
                        TextButton(
                          onPressed:
                              isSaving ? null : () => onAttendance(p),
                          child: const Text('Attendance'),
                        ),
                        TextButton(
                          onPressed: isSaving ? null : () => onRemove(p),
                          child: const Text('Remove'),
                        ),
                      ],
                    )
                    : null,
          ),
          const Divider(height: 1),
        ],
        for (final p in shift.participants)
          if (p.status != 'active')
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                p.participantName ?? p.participantId,
                style: const TextStyle(color: AppColors.textMuted),
              ),
              subtitle: const Text(
                'Removed',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
      ],
    );
  }
}

class _AllocationHistorySection extends StatelessWidget {
  const _AllocationHistorySection({required this.controller});
  final StaffVisitsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final expanded = controller.allocationHistoryExpanded.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Allocation history', style: Get.textTheme.titleMedium),
            trailing: Icon(expanded ? Icons.expand_less : Icons.expand_more),
            onTap: () async {
              final next = !expanded;
              controller.allocationHistoryExpanded.value = next;
              if (next) await controller.loadAllocationHistory();
            },
          ),
          if (expanded) ...[
            if (controller.isLoadingAllocationHistory.value)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (controller.allocationHistory.isEmpty)
              const Text(
                'No allocation changes yet.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else
              for (final entry in controller.allocationHistory)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(entry.changeType),
                  subtitle: Text(
                    '${entry.changeReason}\n${_fmt(entry.createdAt)}',
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ),
          ],
        ],
      );
    });
  }
}

class _ShiftNdisSupportItemBlock extends StatelessWidget {
  const _ShiftNdisSupportItemBlock({
    required this.code,
    required this.name,
    required this.loading,
    required this.segmentTemplate,
  });

  final String? code;
  final String? name;
  final bool loading;
  final List<SegmentTemplateItem> segmentTemplate;

  @override
  Widget build(BuildContext context) {
    if (loading && (code == null || code!.isEmpty)) {
      return const Text(
        'Loading NDIS item…',
        style: TextStyle(fontSize: 13, color: AppColors.textMuted),
      );
    }

    final trimmedCode = code?.trim();
    final trimmedName = name?.trim();
    final hasPrimary =
        (trimmedCode != null && trimmedCode.isNotEmpty) ||
        (trimmedName != null && trimmedName.isNotEmpty);

    final uniqueSegmentCodes = <String>{
      for (final row in segmentTemplate)
        if (row.anchorSupportItemCode.trim().isNotEmpty)
          row.anchorSupportItemCode.trim(),
    };
    final showSegments =
        uniqueSegmentCodes.length > 1 ||
        (uniqueSegmentCodes.length == 1 &&
            trimmedCode != null &&
            uniqueSegmentCodes.first != trimmedCode);

    if (!hasPrimary && !showSegments) {
      return const Text(
        'None set on this support / shift.',
        style: TextStyle(color: AppColors.textMuted),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasPrimary) ...[
          if (trimmedName != null && trimmedName.isNotEmpty)
            Text(trimmedName, style: const TextStyle(fontWeight: FontWeight.w500)),
          if (trimmedCode != null && trimmedCode.isNotEmpty)
            Text(
              trimmedCode,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
        ],
        if (showSegments) ...[
          if (hasPrimary) const SizedBox(height: 8),
          const Text(
            'Planned segments',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          for (final row in segmentTemplate)
            if (row.anchorSupportItemCode.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '${row.anchorSupportItemCode.trim()}'
                  ' · ${row.kind}'
                  ' · ${row.offsetStartMinutes}–${row.offsetEndMinutes} min',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.error)),
    );
  }
}
