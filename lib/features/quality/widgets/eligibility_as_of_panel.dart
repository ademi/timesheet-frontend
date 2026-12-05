import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../credentials/data/repositories/credentials_repository.dart';
import '../data/models/eligibility_as_of_models.dart';

/// Workforce Credentials tab: "Check eligibility as of date".
class EligibilityAsOfPanel extends StatefulWidget {
  const EligibilityAsOfPanel({super.key, required this.contractorId});

  final String contractorId;

  @override
  State<EligibilityAsOfPanel> createState() => _EligibilityAsOfPanelState();
}

class _EligibilityAsOfPanelState extends State<EligibilityAsOfPanel> {
  DateTime? _asOf;
  bool _loading = false;
  String? _error;
  EligibilityAsOfOut? _result;

  SessionService? get _session =>
      Get.isRegistered<SessionService>() ? Get.find<SessionService>() : null;

  CredentialsRepository? get _repo =>
      Get.isRegistered<CredentialsRepository>()
          ? Get.find<CredentialsRepository>()
          : null;

  bool get _canCheck {
    final s = _session;
    if (s == null) return false;
    return s.hasAny([
      AppPermissions.credentialsRead,
      AppPermissions.auditDomainView,
    ]);
  }

  Future<void> _pickAndCheck() async {
    final repo = _repo;
    if (repo == null) return;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _asOf ?? now,
      firstDate: DateTime(2020),
      lastDate: now,
      helpText: 'Check eligibility as of',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _asOf = picked;
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await repo.eligibilityAsOf(
        contractorId: widget.contractorId,
        date: picked,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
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

  @override
  Widget build(BuildContext context) {
    if (!_canCheck) return const SizedBox.shrink();

    final result = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        const Text(
          'Point-in-time eligibility',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 4),
        const Text(
          'Check whether this worker’s credentials were valid on a past date.',
          style: TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _loading ? null : _pickAndCheck,
          icon:
              _loading
                  ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Icon(Icons.history_edu_outlined),
          label: Text(
            _asOf == null
                ? 'Check eligibility as of date'
                : 'As of ${formatVisitDate(_asOf!)} — check again',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: AppColors.error)),
        ],
        if (result != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color:
                  result.ok
                      ? const Color(0xFFDCFCE7)
                      : AppColors.errorBackground,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.ok
                      ? 'Eligible as of ${formatVisitDate(result.asOf)}'
                      : 'Not eligible as of ${formatVisitDate(result.asOf)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color:
                        result.ok ? const Color(0xFF15803D) : AppColors.error,
                  ),
                ),
                const SizedBox(height: 8),
                for (final r in result.requirements)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• ${humanizeLabel(r.category)}: ${humanizeLabel(r.reason)}'
                      '${r.message != null ? ' — ${r.message}' : ''}',
                    ),
                  ),
                if (result.basis.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final b in result.basis)
                    Text(
                      b,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
