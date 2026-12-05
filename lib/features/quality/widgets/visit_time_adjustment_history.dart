import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../attendance/data/models/time_adjustment_models.dart';
import '../../attendance/data/repositories/attendance_repository.dart';
import '../../visits/data/models/visit_models.dart';
import 'visit_billing_amend_dialog.dart';

/// Collapsible time-edit history for a visit (FE-1.2 / FE-1.3).
class VisitTimeAdjustmentHistory extends StatefulWidget {
  const VisitTimeAdjustmentHistory({
    super.key,
    required this.visit,
    this.onAmended,
  });

  final VisitOut visit;
  final VoidCallback? onAmended;

  @override
  State<VisitTimeAdjustmentHistory> createState() =>
      _VisitTimeAdjustmentHistoryState();
}

class _VisitTimeAdjustmentHistoryState
    extends State<VisitTimeAdjustmentHistory> {
  bool _loading = false;
  String? _error;
  List<TimeAdjustmentOut> _items = const [];

  SessionService? get _session =>
      Get.isRegistered<SessionService>() ? Get.find<SessionService>() : null;

  AttendanceRepository? get _repo =>
      Get.isRegistered<AttendanceRepository>()
          ? Get.find<AttendanceRepository>()
          : null;

  bool get _canView {
    final s = _session;
    if (s == null) return false;
    return s.hasAny([
      AppPermissions.attendanceAdjust,
      AppPermissions.auditDomainView,
    ]);
  }

  bool get _canAmend {
    final s = _session;
    if (s == null) return false;
    return s.hasPermission(AppPermissions.visitsAmendBilled);
  }

  @override
  void initState() {
    super.initState();
    if (_canView) {
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant VisitTimeAdjustmentHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visit.id != widget.visit.id && _canView) {
      _load();
    }
  }

  Future<void> _load() async {
    final repo = _repo;
    if (repo == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await repo.listAdjustments(visitId: widget.visit.id);
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _loading = false;
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openAmend() async {
    final repo = _repo;
    if (repo == null || _items.isEmpty) {
      AppToast.error('Amend times', 'No time entry found to amend yet.');
      return;
    }
    final latest = _items.first;
    final ok = await showVisitBillingAmendDialog(
      context: context,
      visit: widget.visit,
      timeEntryId: latest.timeEntryId,
      initialClockIn: widget.visit.clockInAt ?? latest.newClockInAt,
      initialClockOut: widget.visit.clockOutAt ?? latest.newClockOutAt,
      onSubmit: ({
        required DateTime clockInAt,
        required DateTime clockOutAt,
        required String reason,
        required String amendmentReason,
      }) async {
        await repo.adminEditEntry(
          AdminEditEntryRequest(
            timeEntryId: latest.timeEntryId,
            clockInAt: clockInAt,
            clockOutAt: clockOutAt,
            reason: reason,
            amendmentReason: amendmentReason,
          ),
        );
        return true;
      },
    );
    if (ok == true) {
      await _load();
      widget.onAmended?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canView) return const SizedBox.shrink();

    final locked = widget.visit.isBilledOrExported;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (locked) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.errorBackground,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Billing lock',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.visit.paymentStatus == 'paid'
                      ? 'This visit is paid. Notes and time adjustments are locked.'
                      : 'This visit has been exported for invoicing. Notes and time adjustments are locked.',
                ),
                if (_canAmend) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _openAmend,
                    child: const Text('Amend times (reason required)'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text(
            'Time edit history',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            _loading
                ? 'Loading…'
                : _items.isEmpty
                    ? 'No adjustments recorded'
                    : '${_items.length} adjustment(s)',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          children: [
            if (_error != null)
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            if (!_loading && _items.isEmpty && _error == null)
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('No time adjustments for this visit.'),
              ),
            for (final item in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AdjustmentRow(item: item),
              ),
          ],
        ),
      ],
    );
  }
}

class _AdjustmentRow extends StatelessWidget {
  const _AdjustmentRow({required this.item});

  final TimeAdjustmentOut item;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  humanizeLabel(item.action),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (item.amendedAfterBilling)
                const Chip(
                  label: Text('Amended after billing'),
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(fontSize: 11),
                ),
            ],
          ),
          Text(
            'Original: ${_fmt(item.oldClockInAt)} → ${_fmt(item.oldClockOutAt)}',
            style: const TextStyle(fontSize: 13),
          ),
          Text(
            'Adjusted: ${_fmt(item.newClockInAt)} → ${_fmt(item.newClockOutAt)}',
            style: const TextStyle(fontSize: 13),
          ),
          Text(
            '${formatVisitDateTime(item.createdAt)}'
            '${item.reason != null ? ' · ${item.reason}' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (item.amendmentReason?.isNotEmpty == true)
            Text(
              'Amendment reason: ${item.amendmentReason}',
              style: const TextStyle(fontSize: 12),
            ),
        ],
      ),
    );
  }

  String _fmt(DateTime? dt) {
    if (dt == null) return '—';
    return formatVisitDateTime(dt);
  }
}
