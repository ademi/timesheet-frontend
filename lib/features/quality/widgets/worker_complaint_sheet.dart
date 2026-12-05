import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/errors/app_failure.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/repositories/quality_repository.dart';

/// Quick complaint logging for support workers from a visit.
class WorkerComplaintSheet {
  WorkerComplaintSheet._();

  static Future<bool?> show(
    BuildContext context, {
    required String visitId,
    String? clientId,
    required QualityRepository repo,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder:
          (ctx) =>
              _ComplaintForm(visitId: visitId, clientId: clientId, repo: repo),
    );
  }
}

class _ComplaintForm extends StatefulWidget {
  const _ComplaintForm({
    required this.visitId,
    required this.repo,
    this.clientId,
  });

  final String visitId;
  final String? clientId;
  final QualityRepository repo;

  @override
  State<_ComplaintForm> createState() => _ComplaintFormState();
}

class _ComplaintFormState extends State<_ComplaintForm> {
  final _descCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _anonymous = false;
  bool _thirdParty = false;
  bool _submitting = false;

  @override
  void dispose() {
    _descCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) {
      AppToast.error('Complaint', 'Description is required');
      return;
    }
    final name = _nameCtrl.text.trim();
    setState(() => _submitting = true);
    try {
      await widget.repo.createContractorComplaint({
        'description': desc,
        'category': 'other',
        'is_anonymous': _anonymous,
        'is_third_party': _thirdParty,
        if (!_anonymous && name.isNotEmpty) 'complainant_name': name,
        'visit_id': widget.visitId,
        if (widget.clientId != null && widget.clientId!.isNotEmpty)
          'client_id': widget.clientId,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
      AppToast.success('Complaint', 'Complaint logged');
    } on AppFailure catch (e) {
      AppToast.error('Could not log complaint', e.message);
      if (mounted) setState(() => _submitting = false);
    } catch (e) {
      AppToast.error('Could not log complaint', '$e');
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Log complaint',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Records a complaint raised during this visit in the provider '
              'complaints register.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _descCtrl,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Complaint details',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Anonymous'),
              value: _anonymous,
              onChanged: (v) => setState(() => _anonymous = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Raised by a third party'),
              subtitle: const Text('Family member, advocate or other person'),
              value: _thirdParty,
              onChanged: (v) => setState(() => _thirdParty = v),
            ),
            if (!_anonymous) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Complainant name (optional)',
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _submitting ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child:
                        _submitting
                            ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Text('Submit'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
