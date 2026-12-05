import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/complaints_controller.dart';
import '../data/models/complaint_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

const _statusOptions = <String>[
  'received',
  'acknowledged',
  'investigating',
  'resolved',
  'closed',
  'withdrawn',
];

const _categoryOptions = <String>[
  'other',
  'service_quality',
  'safety',
  'staff_conduct',
  'communication',
  'billing',
  'privacy',
];

class ComplaintsView extends StatelessWidget {
  const ComplaintsView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<ComplaintsController>();
    return Obx(() {
      final detail = c.selected.value;
      return PopScope(
        canPop: detail == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && detail != null) c.clearSelection();
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            leading:
                detail != null
                    ? IconButton(
                      tooltip: 'Back to list',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: c.clearSelection,
                    )
                    : null,
            title: const Text('NDIS complaints'),
            actions: [
              if (detail == null && c.canManage)
                IconButton(
                  tooltip: 'Log complaint',
                  onPressed:
                      c.isSaving.value
                          ? null
                          : () => _showCreateDialog(context, c),
                  icon: const Icon(Icons.add),
                ),
              IconButton(
                tooltip: 'Export CSV',
                onPressed: () => c.exportRegister(format: 'csv'),
                icon: const Icon(Icons.table_view_outlined),
              ),
              IconButton(
                tooltip: 'Export PDF',
                onPressed: () => c.exportRegister(format: 'pdf'),
                icon: const Icon(Icons.picture_as_pdf_outlined),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: c.loadComplaints,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Column(
            children: [
              if (c.isLoading.value || c.isSaving.value)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child:
                    detail != null
                        ? _ComplaintDetail(
                          key: ValueKey('${detail.id}-${detail.updatedAt}'),
                          controller: c,
                          complaint: detail,
                        )
                        : _ComplaintList(controller: c),
              ),
            ],
          ),
        ),
      );
    });
  }
}

// ---------------------------------------------------------------------------
// List
// ---------------------------------------------------------------------------

class _ComplaintList extends StatelessWidget {
  const _ComplaintList({required this.controller});

  final ComplaintsController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'NDIS complaints register for your organisation. This is '
                  'separate from in-app product feedback.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
                ),
                if (c.isReadOnly) ...[
                  const SizedBox(height: 8),
                  const QualityReadOnlyBanner(),
                ],
                if (c.errorMessage.value != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    c.errorMessage.value!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 260,
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('status-${c.statusFilter.value}'),
                      initialValue: c.statusFilter.value,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All statuses'),
                        ),
                        for (final s in _statusOptions)
                          DropdownMenuItem<String?>(
                            value: s,
                            child: Text(humanizeLabel(s)),
                          ),
                      ],
                      onChanged: c.setStatusFilter,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (c.complaints.isEmpty && !c.isLoading.value)
                  _EmptyState(canManage: c.canManage)
                else
                  for (final item in c.complaints) ...[
                    _ComplaintTile(
                      complaint: item,
                      onTap: () => c.openComplaint(item.id),
                    ),
                    const SizedBox(height: 6),
                  ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context) {
    return QualityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'No complaints logged',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text(
            'Auditors treat an empty complaints register as under-reporting.',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          if (canManage) ...[
            const SizedBox(height: 4),
            const Text(
              'Log every complaint received, including verbal and informal ones.',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.complaint});

  final ComplaintOut complaint;

  @override
  Widget build(BuildContext context) {
    switch (complaint.status) {
      case 'resolved':
      case 'closed':
        return QualityPill(
          label: complaint.statusLabel,
          fg: AppColors.success,
          bg: AppColors.successBackground,
        );
      case 'investigating':
        return QualityPill(
          label: complaint.statusLabel,
          fg: AppColors.brandDark,
          bg: AppColors.brandSoft,
        );
      case 'received':
        return QualityPill(
          label: complaint.statusLabel,
          fg: QualityPill.amberFg,
          bg: QualityPill.amberBg,
        );
      default:
        return QualityPill(label: complaint.statusLabel);
    }
  }
}

String _shortDate(DateTime? d) => d == null ? '—' : formatVisitDate(d);

class _ComplaintTile extends StatelessWidget {
  const _ComplaintTile({required this.complaint, required this.onTap});

  final ComplaintOut complaint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cp = complaint;
    return QualityCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  cp.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              _StatusPill(complaint: cp),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            humanizeLabel(cp.category),
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (cp.isAnonymous)
                const QualityPill(
                  label: 'Anonymous',
                  icon: Icons.visibility_off,
                ),
              if (cp.isThirdParty)
                const QualityPill(label: 'Third party', icon: Icons.group),
              if (cp.escalatedToCommission)
                const QualityPill(
                  label: 'Escalated to Commission',
                  fg: AppColors.error,
                  bg: AppColors.errorBackground,
                ),
              if (cp.commissionRef?.isNotEmpty == true)
                QualityPill(label: 'Ref ${cp.commissionRef}'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Received ${_shortDate(cp.receivedAt)} · '
            'Acknowledged ${_shortDate(cp.acknowledgedAt)} · '
            'Resolved ${_shortDate(cp.resolvedAt)} · '
            'Feedback ${_shortDate(cp.feedbackToComplainantAt)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Create dialog
// ---------------------------------------------------------------------------

Future<void> _showCreateDialog(
  BuildContext context,
  ComplaintsController controller,
) async {
  final descCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final contactCtrl = TextEditingController();
  var category = 'other';
  var anonymous = false;
  var thirdParty = false;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: const Text('Log complaint'),
                  content: SizedBox(
                    width: 460,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: descCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Description',
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: category,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final cat in _categoryOptions)
                                DropdownMenuItem(
                                  value: cat,
                                  child: Text(humanizeLabel(cat)),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => category = v);
                            },
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Anonymous'),
                            value: anonymous,
                            onChanged: (v) => setState(() => anonymous = v),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Raised by a third party'),
                            value: thirdParty,
                            onChanged: (v) => setState(() => thirdParty = v),
                          ),
                          if (!anonymous) ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Complainant name',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: contactCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Complainant contact',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (descCtrl.text.trim().isEmpty) {
                          AppToast.error(
                            'Complaint',
                            'Description is required',
                          );
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Log complaint'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;
    await controller.createComplaint(
      description: descCtrl.text,
      category: category,
      isAnonymous: anonymous,
      isThirdParty: thirdParty,
      complainantName: anonymous ? null : nameCtrl.text,
      complainantContact: anonymous ? null : contactCtrl.text,
    );
  } finally {
    descCtrl.dispose();
    nameCtrl.dispose();
    contactCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// Detail
// ---------------------------------------------------------------------------

class _ComplaintDetail extends StatefulWidget {
  const _ComplaintDetail({
    super.key,
    required this.controller,
    required this.complaint,
  });

  final ComplaintsController controller;
  final ComplaintOut complaint;

  @override
  State<_ComplaintDetail> createState() => _ComplaintDetailState();
}

class _ComplaintDetailState extends State<_ComplaintDetail> {
  late String _status;
  late bool _escalated;
  DateTime? _acknowledgedAt;
  DateTime? _resolvedAt;
  DateTime? _feedbackAt;
  late final TextEditingController _outcomeCtrl;
  late final TextEditingController _refCtrl;

  ComplaintsController get c => widget.controller;
  ComplaintOut get cp => widget.complaint;

  @override
  void initState() {
    super.initState();
    _status = cp.status;
    _escalated = cp.escalatedToCommission;
    _acknowledgedAt = cp.acknowledgedAt?.toLocal();
    _resolvedAt = cp.resolvedAt?.toLocal();
    _feedbackAt = cp.feedbackToComplainantAt?.toLocal();
    _outcomeCtrl = TextEditingController(text: cp.outcomeSummary ?? '');
    _refCtrl = TextEditingController(text: cp.commissionRef ?? '');
  }

  @override
  void dispose() {
    _outcomeCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await c.patchSelected({
      'status': _status,
      if (_acknowledgedAt != null)
        'acknowledged_at': _acknowledgedAt!.toUtc().toIso8601String(),
      if (_resolvedAt != null)
        'resolved_at': _resolvedAt!.toUtc().toIso8601String(),
      if (_feedbackAt != null)
        'feedback_to_complainant_at': _feedbackAt!.toUtc().toIso8601String(),
      'outcome_summary': _outcomeCtrl.text.trim(),
      'escalated_to_commission': _escalated,
      if (_refCtrl.text.trim().isNotEmpty)
        'commission_ref': _refCtrl.text.trim(),
    });
  }

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> onChanged,
  ) {
    return QualityPickerField(
      label: label,
      valueText: value == null ? '' : formatVisitDateTime(value),
      onTap:
          c.canManage
              ? () async {
                final picked = await pickQualityDateTime(
                  context,
                  initial: value,
                );
                if (picked != null) setState(() => onChanged(picked));
              }
              : null,
      onClear: c.canManage ? () => setState(() => onChanged(null)) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = c.canManage;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PageContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.isReadOnly) ...[
                const QualityReadOnlyBanner(),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Complaint ${cp.id.substring(0, 8)}',
                      style: Get.textTheme.titleLarge,
                    ),
                  ),
                  _StatusPill(complaint: cp),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  QualityPill(label: humanizeLabel(cp.category)),
                  if (cp.isAnonymous)
                    const QualityPill(
                      label: 'Anonymous',
                      icon: Icons.visibility_off,
                    ),
                  if (cp.isThirdParty)
                    const QualityPill(label: 'Third party', icon: Icons.group),
                ],
              ),
              const SizedBox(height: 12),
              QualityCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QualityLabeledValue(
                      label: 'Description',
                      value: cp.description,
                    ),
                    QualityLabeledValue(
                      label: 'Received',
                      value: formatVisitDateTime(cp.receivedAt),
                    ),
                    if (!cp.isAnonymous)
                      QualityLabeledValue(
                        label: 'Complainant',
                        value: [
                          if (cp.complainantName?.isNotEmpty == true)
                            cp.complainantName!,
                          if (cp.complainantContact?.isNotEmpty == true)
                            cp.complainantContact!,
                        ].join(' · '),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('Handling', style: Get.textTheme.titleMedium),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue:
                    _statusOptions.contains(_status)
                        ? _status
                        : _statusOptions.first,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: [
                  for (final s in _statusOptions)
                    DropdownMenuItem(value: s, child: Text(humanizeLabel(s))),
                ],
                onChanged:
                    canEdit
                        ? (v) {
                          if (v != null) setState(() => _status = v);
                        }
                        : null,
              ),
              const SizedBox(height: 12),
              _dateField(
                'Acknowledged at',
                _acknowledgedAt,
                (v) => _acknowledgedAt = v,
              ),
              const SizedBox(height: 12),
              _dateField('Resolved at', _resolvedAt, (v) => _resolvedAt = v),
              const SizedBox(height: 12),
              _dateField(
                'Feedback to complainant at',
                _feedbackAt,
                (v) => _feedbackAt = v,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _outcomeCtrl,
                enabled: canEdit,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Outcome summary',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Escalated to NDIS Commission'),
                value: _escalated,
                onChanged:
                    canEdit ? (v) => setState(() => _escalated = v) : null,
              ),
              if (_escalated)
                TextField(
                  controller: _refCtrl,
                  enabled: canEdit,
                  decoration: const InputDecoration(
                    labelText: 'Commission reference',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canEdit)
                    FilledButton.icon(
                      onPressed: c.isSaving.value ? null : _save,
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Save changes'),
                    ),
                  if (c.canCreateCi)
                    OutlinedButton.icon(
                      onPressed: () => c.openCreateCiAction(cp),
                      icon: const Icon(Icons.trending_up, size: 18),
                      label: const Text('Create CI Action'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
