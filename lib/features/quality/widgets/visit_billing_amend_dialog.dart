import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/errors/app_failure.dart';
import '../../../shared/widgets/app_time_picker.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../visits/data/models/visit_models.dart';

Future<bool?> showVisitBillingAmendDialog({
  required BuildContext context,
  required VisitOut visit,
  required String timeEntryId,
  DateTime? initialClockIn,
  DateTime? initialClockOut,
  required Future<bool> Function({
    required DateTime clockInAt,
    required DateTime clockOutAt,
    required String reason,
    required String amendmentReason,
  })
  onSubmit,
}) {
  return showDialog<bool>(
    context: context,
    builder:
        (ctx) => _VisitBillingAmendDialog(
          visit: visit,
          initialClockIn: initialClockIn,
          initialClockOut: initialClockOut,
          onSubmit: onSubmit,
        ),
  );
}

class _VisitBillingAmendDialog extends StatefulWidget {
  const _VisitBillingAmendDialog({
    required this.visit,
    required this.onSubmit,
    this.initialClockIn,
    this.initialClockOut,
  });

  final VisitOut visit;
  final DateTime? initialClockIn;
  final DateTime? initialClockOut;
  final Future<bool> Function({
    required DateTime clockInAt,
    required DateTime clockOutAt,
    required String reason,
    required String amendmentReason,
  })
  onSubmit;

  @override
  State<_VisitBillingAmendDialog> createState() =>
      _VisitBillingAmendDialogState();
}

class _VisitBillingAmendDialogState extends State<_VisitBillingAmendDialog> {
  late DateTime _clockIn;
  late DateTime _clockOut;
  final _reasonCtrl = TextEditingController();
  final _amendCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final start = widget.initialClockIn ?? widget.visit.scheduledStart;
    final end = widget.initialClockOut ?? widget.visit.scheduledEnd;
    _clockIn = start.toLocal();
    _clockOut = end.toLocal();
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    _amendCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickIn() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _clockIn,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_clockIn),
      helpText: 'Clock in',
    );
    if (time == null || !mounted) return;
    setState(() {
      _clockIn = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _pickOut() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _clockOut,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_clockOut),
      helpText: 'Clock out',
    );
    if (time == null || !mounted) return;
    setState(() {
      _clockOut = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _submit() async {
    final reason = _reasonCtrl.text.trim();
    final amend = _amendCtrl.text.trim();
    if (reason.isEmpty || amend.isEmpty) {
      setState(() => _error = 'Reason and amendment reason are required.');
      return;
    }
    if (!_clockOut.isAfter(_clockIn)) {
      setState(() => _error = 'Clock out must be after clock in.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final ok = await widget.onSubmit(
        clockInAt: _clockIn,
        clockOutAt: _clockOut,
        reason: reason,
        amendmentReason: amend,
      );
      if (!mounted) return;
      if (ok) {
        AppToast.success('Amendment', 'Times updated');
        Navigator.pop(context, true);
      }
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Amend billed visit times'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'This visit has been billed. Changes require an amendment reason '
              'and are logged for audit.',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Clock in'),
              subtitle: Text(_clockIn.toString()),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _saving ? null : _pickIn,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Clock out'),
              subtitle: Text(_clockOut.toString()),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _saving ? null : _pickOut,
            ),
            TextField(
              controller: _reasonCtrl,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Adjustment reason',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amendCtrl,
              enabled: !_saving,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Amendment reason (required)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child:
              _saving
                  ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Text('Save amendment'),
        ),
      ],
    );
  }
}
