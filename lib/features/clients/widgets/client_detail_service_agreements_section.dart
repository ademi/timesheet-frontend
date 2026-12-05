import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../controllers/participant_file_controller.dart';
import '../data/models/participant_file_models.dart';
import 'participant_file_widgets.dart';

const agreementSignatureMethods = <String>[
  'wet_ink',
  'electronic',
  'verbal_witnessed',
  'other',
];

const agreementDeliveryMethods = <String>[
  'in_person',
  'email',
  'post',
  'portal',
  'other',
];

/// Client Detail → Agreements: versioned service agreements with signing +
/// participant-delivery proof, review-due chip and supersede / activate.
class ClientDetailServiceAgreementsSection extends StatelessWidget {
  const ClientDetailServiceAgreementsSection({
    super.key,
    required this.controller,
    this.canEdit = true,
    this.onOpenDocument,
  });

  final ParticipantFileController controller;

  /// False for archived participants (read-only regardless of permission).
  final bool canEdit;
  final void Function(String documentId)? onOpenDocument;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final manage = canEdit && controller.canManage;
      final items = controller.agreements.toList();
      final loading = controller.isLoadingAgreements.value;
      final err = controller.errorMessage.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Service agreements',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 4),
          const Text(
            'Each change is a new version. Record when it was signed and when '
            'the participant received their copy.',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 12),
          if (err != null) ...[
            Text(err, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 8),
          ],
          if (manage)
            Align(
              alignment: Alignment.centerLeft,
              child: ElevatedButton.icon(
                key: const ValueKey('agreement-new'),
                onPressed:
                    controller.isSaving.value
                        ? null
                        : () => _openForm(context, supersedes: null),
                icon: const Icon(Icons.note_add_outlined),
                label: Text(items.isEmpty ? 'Add agreement' : 'New version'),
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
              'No service agreements yet.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          for (final a in items)
            _AgreementCard(
              agreement: a,
              canManage: manage,
              busy: controller.isSaving.value,
              onActivate: () => controller.activateAgreement(a),
              onSupersede: () => _openForm(context, supersedes: a),
              onRecordDelivery: () => _openDeliveryDialog(context, a),
              onOpenDocument: onOpenDocument,
            ),
        ],
      );
    });
  }

  Future<void> _openForm(
    BuildContext context, {
    required ServiceAgreementOut? supersedes,
  }) async {
    final req = await showDialog<ServiceAgreementCreateRequest>(
      context: context,
      builder: (_) => ServiceAgreementFormDialog(supersedes: supersedes),
    );
    if (req == null) return;
    await controller.createAgreement(req);
  }

  Future<void> _openDeliveryDialog(
    BuildContext context,
    ServiceAgreementOut agreement,
  ) async {
    final result = await showDialog<({DateTime at, String method})>(
      context: context,
      builder: (_) => const _DeliveryDialog(),
    );
    if (result == null) return;
    await controller.recordDelivery(
      agreement,
      deliveredAt: result.at,
      method: result.method,
    );
  }
}

class _AgreementCard extends StatelessWidget {
  const _AgreementCard({
    required this.agreement,
    required this.canManage,
    required this.busy,
    required this.onActivate,
    required this.onSupersede,
    required this.onRecordDelivery,
    this.onOpenDocument,
  });

  final ServiceAgreementOut agreement;
  final bool canManage;
  final bool busy;
  final VoidCallback onActivate;
  final VoidCallback onSupersede;
  final VoidCallback onRecordDelivery;
  final void Function(String documentId)? onOpenDocument;

  @override
  Widget build(BuildContext context) {
    final a = agreement;
    final live = a.isActive || a.isDraft;
    final signed =
        a.isSigned
            ? [
              fmtParticipantDate(a.signedAt),
              if (a.signatureMethod != null) humanizeKey(a.signatureMethod),
              if (a.signedByName != null)
                a.signedByRelationship != null
                    ? '${a.signedByName} (${a.signedByRelationship})'
                    : a.signedByName!,
            ].join(' · ')
            : 'Not signed';
    final delivered =
        a.isDelivered
            ? [
              fmtParticipantDate(a.deliveredToParticipantAt),
              if (a.deliveryMethod != null) humanizeKey(a.deliveryMethod),
            ].join(' · ')
            : 'Not recorded';
    return ParticipantFileCard(
      highlight: a.isActive,
      child: Column(
        key: ValueKey('agreement-${a.id}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Version ${a.versionNumber}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              AgreementStatusPill(status: a.status),
              ReviewDueChip(due: a.reviewDueDate, state: a.reviewState),
            ],
          ),
          const SizedBox(height: 6),
          ParticipantFileKv(
            'Period',
            '${fmtParticipantDate(a.startDate)} → ${fmtParticipantDate(a.endDate)}',
          ),
          ParticipantFileKv('Review due', fmtParticipantDate(a.reviewDueDate)),
          ParticipantFileKv('Signed', signed),
          ParticipantFileKv('Delivered', delivered),
          if (live && a.isSigned && !a.isDelivered)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'No proof the participant received a copy.',
                style: TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ),
          if (a.supersedesAgreementId != null)
            const ParticipantFileKv('Replaces', 'Earlier version'),
          if (a.documentId != null || canManage) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (a.documentId != null && onOpenDocument != null)
                  TextButton.icon(
                    onPressed: () => onOpenDocument!(a.documentId!),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text('View document'),
                  ),
                if (canManage && a.isDraft)
                  TextButton.icon(
                    key: ValueKey('agreement-activate-${a.id}'),
                    onPressed: busy ? null : onActivate,
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Activate'),
                  ),
                if (canManage && live && !a.isDelivered)
                  TextButton.icon(
                    key: ValueKey('agreement-delivery-${a.id}'),
                    onPressed: busy ? null : onRecordDelivery,
                    icon: const Icon(Icons.mark_email_read_outlined, size: 18),
                    label: const Text('Record delivery'),
                  ),
                if (canManage && a.isActive)
                  TextButton.icon(
                    key: ValueKey('agreement-supersede-${a.id}'),
                    onPressed: busy ? null : onSupersede,
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const Text('Supersede'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Create (new version / supersede) dialog. Pops a
/// [ServiceAgreementCreateRequest].
class ServiceAgreementFormDialog extends StatefulWidget {
  const ServiceAgreementFormDialog({super.key, this.supersedes});

  /// When set, the new version replaces this agreement and defaults to
  /// "activate now".
  final ServiceAgreementOut? supersedes;

  @override
  State<ServiceAgreementFormDialog> createState() =>
      _ServiceAgreementFormDialogState();
}

class _ServiceAgreementFormDialogState
    extends State<ServiceAgreementFormDialog> {
  DateTime? _start;
  DateTime? _end;
  DateTime? _review;
  DateTime? _signedAt;
  DateTime? _deliveredAt;
  String? _signatureMethod;
  String? _deliveryMethod;
  final _signedByName = TextEditingController();
  final _signedByRel = TextEditingController();
  late bool _activate;
  String? _error;

  @override
  void initState() {
    super.initState();
    _activate = widget.supersedes != null;
    final prior = widget.supersedes;
    if (prior != null) {
      _end = prior.endDate;
    }
  }

  @override
  void dispose() {
    _signedByName.dispose();
    _signedByRel.dispose();
    super.dispose();
  }

  void _submit() {
    if (_signedAt != null && _signatureMethod == null) {
      setState(() => _error = 'Choose how it was signed.');
      return;
    }
    if (_deliveredAt != null && _deliveryMethod == null) {
      setState(() => _error = 'Choose how the participant received it.');
      return;
    }
    if (_start != null && _end != null && _end!.isBefore(_start!)) {
      setState(() => _error = 'End date must be on or after the start date.');
      return;
    }
    String? clean(TextEditingController c) {
      final t = c.text.trim();
      return t.isEmpty ? null : t;
    }

    Navigator.of(context).pop(
      ServiceAgreementCreateRequest(
        startDate: _start,
        endDate: _end,
        reviewDueDate: _review,
        signedAt: _signedAt,
        signatureMethod: _signedAt == null ? null : _signatureMethod,
        signedByName: clean(_signedByName),
        signedByRelationship: clean(_signedByRel),
        deliveredToParticipantAt: _deliveredAt,
        deliveryMethod: _deliveredAt == null ? null : _deliveryMethod,
        supersedesAgreementId: widget.supersedes?.id,
        activate: _activate,
      ),
    );
  }

  Widget _gap() => const SizedBox(height: 12);

  @override
  Widget build(BuildContext context) {
    final sup = widget.supersedes;
    return AlertDialog(
      title: Text(
        sup == null
            ? 'New service agreement'
            : 'Supersede version ${sup.versionNumber}',
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ParticipantDateField(
                label: 'Start date',
                value: _start,
                onChanged: (d) => setState(() => _start = d),
              ),
              _gap(),
              ParticipantDateField(
                label: 'End date',
                value: _end,
                onChanged: (d) => setState(() => _end = d),
              ),
              _gap(),
              ParticipantDateField(
                label: 'Review due',
                value: _review,
                onChanged: (d) => setState(() => _review = d),
              ),
              _gap(),
              ParticipantDateField(
                label: 'Signed on',
                value: _signedAt,
                onChanged: (d) => setState(() => _signedAt = d),
              ),
              if (_signedAt != null) ...[
                _gap(),
                DropdownButtonFormField<String>(
                  initialValue: _signatureMethod,
                  decoration: const InputDecoration(
                    labelText: 'Signature method',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final m in agreementSignatureMethods)
                      DropdownMenuItem(value: m, child: Text(humanizeKey(m))),
                  ],
                  onChanged: (v) => setState(() => _signatureMethod = v),
                ),
                _gap(),
                TextField(
                  controller: _signedByName,
                  decoration: const InputDecoration(
                    labelText: 'Signed by (name)',
                    border: OutlineInputBorder(),
                  ),
                ),
                _gap(),
                TextField(
                  controller: _signedByRel,
                  decoration: const InputDecoration(
                    labelText: 'Relationship to participant',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              _gap(),
              ParticipantDateField(
                label: 'Copy given to participant on',
                value: _deliveredAt,
                onChanged: (d) => setState(() => _deliveredAt = d),
              ),
              if (_deliveredAt != null) ...[
                _gap(),
                DropdownButtonFormField<String>(
                  initialValue: _deliveryMethod,
                  decoration: const InputDecoration(
                    labelText: 'Delivery method',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final m in agreementDeliveryMethods)
                      DropdownMenuItem(value: m, child: Text(humanizeKey(m))),
                  ],
                  onChanged: (v) => setState(() => _deliveryMethod = v),
                ),
              ],
              _gap(),
              CheckboxListTile(
                key: const ValueKey('agreement-activate-checkbox'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _activate,
                onChanged: (v) => setState(() => _activate = v ?? false),
                title: const Text('Activate now'),
                subtitle: const Text(
                  'Supersedes the current active agreement.',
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
          key: const ValueKey('agreement-save'),
          onPressed: _submit,
          child: Text(_activate ? 'Save & activate' : 'Save draft'),
        ),
      ],
    );
  }
}

class _DeliveryDialog extends StatefulWidget {
  const _DeliveryDialog();

  @override
  State<_DeliveryDialog> createState() => _DeliveryDialogState();
}

class _DeliveryDialogState extends State<_DeliveryDialog> {
  DateTime? _at = DateTime.now();
  String? _method;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Record delivery to participant'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ParticipantDateField(
              label: 'Delivered on',
              value: _at,
              onChanged: (d) => setState(() => _at = d),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(
                labelText: 'Method',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final m in agreementDeliveryMethods)
                  DropdownMenuItem(value: m, child: Text(humanizeKey(m))),
              ],
              onChanged: (v) => setState(() => _method = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed:
              (_at == null || _method == null)
                  ? null
                  : () => Navigator.of(context).pop((at: _at!, method: _method!)),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
