import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/errors/app_failure.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/models/ndis_incident_models.dart';
import '../data/repositories/quality_repository.dart';

/// Quick incident capture for support workers from a visit.
///
/// Submits via the contractor self-service endpoint — the provider decides
/// reportability and lodges in the NDIS Commission Portal.
class WorkerQuickIncidentSheet {
  WorkerQuickIncidentSheet._();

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
              _IncidentForm(visitId: visitId, clientId: clientId, repo: repo),
    );
  }
}

class _IncidentForm extends StatefulWidget {
  const _IncidentForm({
    required this.visitId,
    required this.repo,
    this.clientId,
  });

  final String visitId;
  final String? clientId;
  final QualityRepository repo;

  @override
  State<_IncidentForm> createState() => _IncidentFormState();
}

class _IncidentFormState extends State<_IncidentForm> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _photoNoteCtrl = TextEditingController();
  NdisIncidentCategory _category = NdisIncidentCategory.otherNonReportable;
  bool _submitting = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _photoNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    if (title.isEmpty || desc.isEmpty) {
      AppToast.error('Incident', 'Title and description are required');
      return;
    }
    final photoNote = _photoNoteCtrl.text.trim();
    final fullDescription =
        photoNote.isEmpty ? desc : '$desc\n\nPhoto / evidence note: $photoNote';
    final now = DateTime.now().toUtc().toIso8601String();
    setState(() => _submitting = true);
    try {
      await widget.repo.createContractorIncident({
        'title': title,
        'description': fullDescription,
        'category': _category.apiValue,
        'visit_id': widget.visitId,
        if (widget.clientId != null && widget.clientId!.isNotEmpty)
          'participant_ids': [widget.clientId],
        'became_aware_at': now,
        'device_recorded_at': now,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
      AppToast.success('Incident', 'Incident reported');
    } on AppFailure catch (e) {
      AppToast.error('Could not report incident', e.message);
      if (mounted) setState(() => _submitting = false);
    } catch (e) {
      AppToast.error('Could not report incident', '$e');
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
              'Report incident',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Your provider reviews this and decides whether it is reportable '
              'to the NDIS Commission.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<NdisIncidentCategory>(
              key: ValueKey(_category),
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              items: [
                for (final c in NdisIncidentCategory.all)
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'What happened?',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _photoNoteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Photo / evidence note (optional)',
                helperText: 'Describe any photos or evidence you hold.',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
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
