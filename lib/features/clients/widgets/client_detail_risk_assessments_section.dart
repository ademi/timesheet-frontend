import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../controllers/participant_file_controller.dart';
import '../data/models/participant_file_models.dart';
import 'participant_file_widgets.dart';

/// Client Detail → Risk: versioned risk assessments with structured hazards,
/// overall rating and a review-due alert.
class ClientDetailRiskAssessmentsSection extends StatelessWidget {
  const ClientDetailRiskAssessmentsSection({
    super.key,
    required this.controller,
    this.canEdit = true,
    this.onOpenDocument,
  });

  final ParticipantFileController controller;
  final bool canEdit;
  final void Function(String documentId)? onOpenDocument;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final manage = canEdit && controller.canManage;
      final items = controller.riskAssessments.toList();
      final loading = controller.isLoadingRisks.value;
      final err = controller.errorMessage.value;
      final active = items.where((r) => r.isActive).firstOrNull;
      final alertState = active?.reviewState ?? ReviewDueState.none;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Risk assessments',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 4),
          const Text(
            'Record hazards, controls and an overall rating. Each change is a '
            'new version.',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 12),
          if (active == null && !loading && err == null)
            const _RiskAlert(
              key: ValueKey('risk-alert-missing'),
              message: 'No active risk assessment on file.',
              overdue: false,
            )
          else if (alertState == ReviewDueState.overdue)
            _RiskAlert(
              key: const ValueKey('risk-alert-overdue'),
              message:
                  'Risk assessment review was due '
                  '${fmtParticipantDate(active!.reviewDueDate)}.',
              overdue: true,
            )
          else if (alertState == ReviewDueState.dueSoon)
            _RiskAlert(
              key: const ValueKey('risk-alert-soon'),
              message:
                  'Risk assessment review due '
                  '${fmtParticipantDate(active!.reviewDueDate)}.',
              overdue: false,
            ),
          if (err != null) ...[
            Text(err, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 8),
          ],
          if (manage)
            Align(
              alignment: Alignment.centerLeft,
              child: ElevatedButton.icon(
                key: const ValueKey('risk-new'),
                onPressed:
                    controller.isSaving.value
                        ? null
                        : () => _openForm(context, prior: active),
                icon: const Icon(Icons.add_moderator_outlined),
                label: Text(items.isEmpty ? 'Add assessment' : 'New version'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.cta,
                  foregroundColor: AppColors.onPrimary,
                ),
              ),
            ),
          if (manage) const SizedBox(height: 12),
          if (loading && items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (items.isEmpty)
            const Text(
              'No risk assessments yet.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          for (final r in items)
            _RiskCard(
              risk: r,
              canManage: manage,
              busy: controller.isSaving.value,
              onActivate: () => controller.activateRisk(r),
              onOpenDocument: onOpenDocument,
            ),
        ],
      );
    });
  }

  Future<void> _openForm(
    BuildContext context, {
    RiskAssessmentOut? prior,
  }) async {
    final req = await showDialog<RiskAssessmentCreateRequest>(
      context: context,
      builder: (_) => RiskAssessmentFormDialog(prior: prior),
    );
    if (req == null) return;
    await controller.createRisk(req);
  }
}

class _RiskAlert extends StatelessWidget {
  const _RiskAlert({super.key, required this.message, required this.overdue});

  final String message;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final fg = overdue ? AppColors.error : AppColors.openSlot;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: overdue ? AppColors.errorBackground : AppColors.openSlotBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: fg, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}

class _RiskCard extends StatelessWidget {
  const _RiskCard({
    required this.risk,
    required this.canManage,
    required this.busy,
    required this.onActivate,
    this.onOpenDocument,
  });

  final RiskAssessmentOut risk;
  final bool canManage;
  final bool busy;
  final VoidCallback onActivate;
  final void Function(String documentId)? onOpenDocument;

  @override
  Widget build(BuildContext context) {
    final r = risk;
    return ParticipantFileCard(
      highlight: r.isActive,
      child: Column(
        key: ValueKey('risk-${r.id}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Version ${r.version}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              AgreementStatusPill(status: r.status),
              RiskLevelPill(level: r.overallRiskLevel, prefix: 'Overall: '),
              ReviewDueChip(due: r.reviewDueDate, state: r.reviewState),
            ],
          ),
          const SizedBox(height: 6),
          ParticipantFileKv('Assessed by', r.assessedBy ?? '—'),
          ParticipantFileKv('Assessed on', fmtParticipantDate(r.assessedAt)),
          ParticipantFileKv('Review due', fmtParticipantDate(r.reviewDueDate)),
          if (r.hazardItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Hazards',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            for (final h in r.hazardItems) _HazardRow(item: h),
          ],
          if ((r.documentId != null && onOpenDocument != null) ||
              (canManage && r.isDraft)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (r.documentId != null && onOpenDocument != null)
                  TextButton.icon(
                    onPressed: () => onOpenDocument!(r.documentId!),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text('View document'),
                  ),
                if (canManage && r.isDraft)
                  TextButton.icon(
                    key: ValueKey('risk-activate-${r.id}'),
                    onPressed: busy ? null : onActivate,
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Activate'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HazardRow extends StatelessWidget {
  const _HazardRow({required this.item});

  final HazardItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2, right: 6),
            child: Icon(Icons.circle, size: 6, color: AppColors.slate500),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.hazard.isEmpty ? '(unnamed hazard)' : item.hazard,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (item.controls != null)
                  Text(
                    'Controls: ${item.controls}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (item.riskLevel != null) RiskLevelPill(level: item.riskLevel!),
        ],
      ),
    );
  }
}

class _HazardDraft {
  _HazardDraft({String hazard = '', String controls = '', this.level}) {
    hazardCtrl.text = hazard;
    controlsCtrl.text = controls;
  }

  final hazardCtrl = TextEditingController();
  final controlsCtrl = TextEditingController();
  String? level;

  void dispose() {
    hazardCtrl.dispose();
    controlsCtrl.dispose();
  }
}

/// Create dialog; pops a [RiskAssessmentCreateRequest]. When [prior] is set the
/// hazards are copied forward so a revision starts from the current version.
class RiskAssessmentFormDialog extends StatefulWidget {
  const RiskAssessmentFormDialog({super.key, this.prior});

  final RiskAssessmentOut? prior;

  @override
  State<RiskAssessmentFormDialog> createState() =>
      _RiskAssessmentFormDialogState();
}

class _RiskAssessmentFormDialogState extends State<RiskAssessmentFormDialog> {
  final _hazards = <_HazardDraft>[];
  final _assessedBy = TextEditingController();
  String? _overall;
  DateTime? _assessedAt = DateTime.now();
  DateTime? _review;
  bool _activate = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final prior = widget.prior;
    if (prior != null) {
      _overall = prior.overallRiskLevel;
      for (final h in prior.hazardItems) {
        _hazards.add(
          _HazardDraft(
            hazard: h.hazard,
            controls: h.controls ?? '',
            level: riskLevels.contains(h.riskLevel) ? h.riskLevel : null,
          ),
        );
      }
    }
    if (_hazards.isEmpty) _hazards.add(_HazardDraft());
  }

  @override
  void dispose() {
    _assessedBy.dispose();
    for (final h in _hazards) {
      h.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (_overall == null) {
      setState(() => _error = 'Choose an overall risk rating.');
      return;
    }
    final items = <HazardItem>[
      for (final h in _hazards)
        if (h.hazardCtrl.text.trim().isNotEmpty)
          HazardItem(
            hazard: h.hazardCtrl.text.trim(),
            riskLevel: h.level,
            controls:
                h.controlsCtrl.text.trim().isEmpty
                    ? null
                    : h.controlsCtrl.text.trim(),
          ),
    ];
    final by = _assessedBy.text.trim();
    Navigator.of(context).pop(
      RiskAssessmentCreateRequest(
        overallRiskLevel: _overall!,
        hazardItems: items,
        assessedBy: by.isEmpty ? null : by,
        assessedAt: _assessedAt,
        reviewDueDate: _review,
        activate: _activate,
      ),
    );
  }

  Widget _levelDropdown({
    required String label,
    required String? value,
    required ValueChanged<String?> onChanged,
    Key? key,
  }) {
    return DropdownButtonFormField<String>(
      key: key,
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final l in riskLevels)
          DropdownMenuItem(value: l, child: Text(humanizeKey(l))),
      ],
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.prior == null
            ? 'New risk assessment'
            : 'New version of v${widget.prior!.version}',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _levelDropdown(
                key: const ValueKey('risk-overall'),
                label: 'Overall risk rating',
                value: _overall,
                onChanged: (v) => setState(() => _overall = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _assessedBy,
                decoration: const InputDecoration(
                  labelText: 'Assessed by',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ParticipantDateField(
                label: 'Assessed on',
                value: _assessedAt,
                onChanged: (d) => setState(() => _assessedAt = d),
              ),
              const SizedBox(height: 12),
              ParticipantDateField(
                label: 'Review due',
                value: _review,
                onChanged: (d) => setState(() => _review = d),
              ),
              const SizedBox(height: 16),
              const Text(
                'Hazards',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < _hazards.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.divider),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: ValueKey('hazard-name-$i'),
                              controller: _hazards[i].hazardCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Hazard',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove hazard',
                            icon: const Icon(Icons.delete_outline),
                            onPressed:
                                _hazards.length <= 1
                                    ? null
                                    : () => setState(() {
                                      _hazards.removeAt(i).dispose();
                                    }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _levelDropdown(
                        label: 'Risk level',
                        value: _hazards[i].level,
                        onChanged: (v) => setState(() => _hazards[i].level = v),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _hazards[i].controlsCtrl,
                        minLines: 1,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Control measures',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('hazard-add'),
                  onPressed:
                      () => setState(() => _hazards.add(_HazardDraft())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add hazard'),
                ),
              ),
              CheckboxListTile(
                key: const ValueKey('risk-activate-checkbox'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _activate,
                onChanged: (v) => setState(() => _activate = v ?? false),
                title: const Text('Activate now'),
                subtitle: const Text(
                  'Supersedes the current active assessment.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const ValueKey('risk-save'),
          onPressed: _submit,
          child: Text(_activate ? 'Save & activate' : 'Save draft'),
        ),
      ],
    );
  }
}
