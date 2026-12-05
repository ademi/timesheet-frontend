import 'package:dio/dio.dart';

import '../../app/data/models/auth/auth_error_model.dart';
import '../network/rate_limit.dart';

/// How the UI should surface an [AppFailure].
enum AppFailurePresentation { screen, toast, inline, reLogin, billingGate }

/// Typed API failure (Flutter restructure design §3.2 / §11).
class AppFailure implements Exception {
  const AppFailure({
    required this.code,
    required this.message,
    required this.presentation,
    this.statusCode,
    this.retryAfter,
    this.eligibilityReasons = const [],
    this.visitErrors = const [],
  });

  final String code;
  final String message;
  final AppFailurePresentation presentation;
  final int? statusCode;

  /// Server-directed wait from `Retry-After` / `retry_after` when rate limited.
  final Duration? retryAfter;

  /// Parsed from `eligibility_incomplete` / `credential_gate_blocked` payloads.
  final List<String> eligibilityReasons;

  /// Per-visit issues from batch billing/export responses (`visit_errors`).
  final List<Map<String, String>> visitErrors;

  bool get isBillingGate =>
      presentation == AppFailurePresentation.billingGate ||
      code == 'subscription_expired' ||
      code == 'require_active_subscription' ||
      code == 'billing_gate';

  bool get isProxyRequired => code == 'proxy_required';

  bool get isEligibilityIncomplete => code == 'eligibility_incomplete';

  bool get isCredentialGateBlocked => code == 'credential_gate_blocked';

  bool get isAssignGateBlocked => code == 'assign_gate_blocked';

  /// G13 hard mode: participant has no active signed Service Agreement.
  bool get isServiceAgreementMissing => code == 'service_agreement_missing';

  bool get isBudgetBurnBlocked => code == 'budget_burn_blocked';

  bool get isBudgetOverrideForbidden => code == 'budget_override_forbidden';

  bool get isSharingGrantRequired => code == 'sharing_grant_required';

  /// 403 / missing permission — use for friendly “you don’t have access” UX.
  bool get isAccessDenied =>
      statusCode == 403 ||
      code == 'forbidden' ||
      code == 'missing_permission';

  @override
  String toString() => message;

  static AppFailure fromDio(DioException e) {
    final status = e.response?.statusCode;
    if (e.response == null &&
        (e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.unknown)) {
      final raw = (e.message ?? '').toLowerCase();
      final looksLikeCors =
          raw.contains('xmlhttprequest') ||
          raw.contains('cors') ||
          raw.contains('failed to fetch') ||
          raw.contains('network error');
      return AppFailure(
        code: looksLikeCors ? 'cors_or_network' : 'network_error',
        message:
            looksLikeCors
                ? 'Could not reach the API (network/CORS). Confirm the backend is running and restart it after CORS config changes.'
                : 'Could not reach the API. Confirm it is running at ${e.requestOptions.uri.origin}.',
        presentation: AppFailurePresentation.inline,
        statusCode: status,
      );
    }
    final authErr = _tryAuthError(e);
    final detail = authErr?.detail ?? e.message ?? 'Something went wrong';
    final code = _normalizeCode(authErr?.code, detail, status);
    final reasons = _parseEligibilityReasons(e.response?.data);
    final visitErrors = _parseVisitErrors(e.response?.data);
    final retryAfter = status == 429
        ? rateLimitDelayFromResponse(e.response)
        : null;

    return AppFailure(
      code: code,
      message: _userMessage(code, detail),
      presentation: _presentationFor(code, status),
      statusCode: status,
      retryAfter: retryAfter,
      eligibilityReasons: reasons,
      visitErrors: visitErrors,
    );
  }

  static List<Map<String, String>> _parseVisitErrors(Object? data) {
    if (data is! Map) return const [];
    final map = Map<String, dynamic>.from(data);
    final detail = map['detail'];
    final results = <Map<String, String>>[];

    void addRow(String visitId, String code, {String? message}) {
      if (visitId.isEmpty) return;
      results.add({
        'visit_id': visitId,
        'code': code,
        if (message != null && message.isNotEmpty) 'message': message,
      });
    }

    if (detail is Map) {
      final detailMap = Map<String, dynamic>.from(detail);
      final raw = detailMap['visit_errors'] ?? detailMap['errors'];
      if (raw is List) {
        for (final item in raw) {
          if (item is! Map) continue;
          final row = Map<String, dynamic>.from(item);
          addRow(
            row['visit_id']?.toString() ?? row['visitId']?.toString() ?? '',
            row['code']?.toString() ?? row['detail']?.toString() ?? 'unknown',
            message: row['message']?.toString(),
          );
        }
        return results;
      }
      addRow(
        detailMap['visit_id']?.toString() ?? '',
        detailMap['code']?.toString() ?? 'unknown',
        message: detailMap['message']?.toString(),
      );
      return results;
    }

    if (detail is String) {
      addRow(map['visit_id']?.toString() ?? '', detail);
    }
    return results;
  }

  static AuthErrorModel? _tryAuthError(DioException e) {
    final data = e.response?.data;
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final detail = map['detail'];
      // FastAPI validation list → first message (include field name when present)
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map) {
          final msg = first['msg']?.toString() ?? 'Validation failed';
          final loc = first['loc'];
          String? field;
          if (loc is List && loc.isNotEmpty) {
            final last = loc.last?.toString();
            if (last != null &&
                last.isNotEmpty &&
                last != 'body' &&
                last != 'query') {
              field = last;
            }
          }
          return AuthErrorModel(
            detail: field != null ? '$field: $msg' : msg,
            code: 'validation_error',
          );
        }
        return AuthErrorModel(
          detail: first.toString(),
          code: 'validation_error',
        );
      }
      return AuthErrorModel.fromJson(map);
    }
    return null;
  }

  static List<String> _parseEligibilityReasons(Object? data) {
    if (data is! Map) return const [];
    final map = Map<String, dynamic>.from(data);
    final detail = map['detail'];
    if (detail is Map) {
      final detailMap = Map<String, dynamic>.from(detail);
      final gate = detailMap['gate'];
      final reasons =
          detailMap['reasons'] ??
          detailMap['requirements'] ??
          (gate is Map ? gate['reasons'] : null);
      if (reasons is List) {
        return reasons
            .map((e) {
              if (e is Map) {
                final req = e['requirement'] ?? e['category'] ?? e['code'];
                final reason = e['reason'] ?? e['detail'] ?? e['code'];
                return '${req ?? 'requirement'}: ${reason ?? e}';
              }
              return e.toString();
            })
            .toList(growable: false);
      }
      // G13: `service_agreement_missing` may list client ids instead of reasons.
      if (detailMap['code']?.toString() == 'service_agreement_missing') {
        final ids = <String>[];
        void addId(Object? raw) {
          final s = raw?.toString().trim() ?? '';
          if (s.isNotEmpty && !ids.contains(s)) ids.add(s);
        }

        for (final key in const ['client_ids', 'clients', 'missing_client_ids']) {
          final raw = detailMap[key];
          if (raw is! List) continue;
          for (final item in raw) {
            addId(item is Map ? (item['client_id'] ?? item['id']) : item);
          }
        }
        addId(detailMap['client_id']);
        if (ids.isNotEmpty) {
          return ids.map((id) => 'sa_missing:$id').toList(growable: false);
        }
      }
      final burn = detailMap['burn'];
      if (burn is Map) {
        final burnMap = Map<String, dynamic>.from(burn);
        final lines = <String>[];
        void addLines(Object? raw, String label) {
          if (raw is! List) return;
          for (final item in raw) {
            if (item is! Map) continue;
            final row = Map<String, dynamic>.from(item);
            final name =
                row['client_name']?.toString() ??
                row['client_id']?.toString() ??
                'participant';
            final envelope = row['envelope']?.toString() ?? 'envelope';
            lines.add('$label: $name / $envelope');
          }
        }

        addLines(burnMap['hard_blocks'], 'hard_block');
        addLines(burnMap['soft_warns'], 'soft_warn');
        if (burnMap['pace_outside_release'] == true) {
          final msg = burnMap['pace_message']?.toString();
          lines.add(
            msg != null && msg.isNotEmpty
                ? 'pace_outside_release: $msg'
                : 'pace_outside_release',
          );
        }
        if (lines.isNotEmpty) return lines;
      }
    }
    return const [];
  }

  static String _normalizeCode(String? explicit, String detail, int? status) {
    if (status == 429) return 'rate_limited';
    if (explicit == 'rate_limit_exceeded' || explicit == 'rate_limited') {
      return 'rate_limited';
    }
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final d = detail.trim();
    const known = [
      'wrong_actor_type',
      'must_change_password',
      'missing_permission',
      'forbidden',
      'subscription_expired',
      'require_active_subscription',
      'geofence_rejected',
      'forms_incomplete',
      'required_forms_incomplete',
      'docs_incomplete',
      'scan_blocked',
      'proxy_required',
      'eligibility_incomplete',
      'credential_gate_blocked',
      'assign_gate_blocked',
      'service_agreement_missing',
      'budget_burn_blocked',
      'budget_override_forbidden',
      'counsel_pending',
      'counsel_pending_policy',
      'legal_document_unavailable',
      'engagement_not_active',
      'invalid_visit_status',
      'visit_cancelled',
      'visit_already_completed',
      'clock_times_in_future',
      'visit_overlap',
      'clock_overlap',
      'shift_overlap',
      'site_or_branch_required',
      'standing_job_exists',
      'horizon_window_too_large',
      'horizon_truncated',
      'split_blocked_by_active_visit',
      'contractor_not_found',
      'hard_split_violation',
      'email_required_for_registration_invite',
      'email_already_registered',
      'primary_site_already_exists',
      'invite_token_invalid',
      'invite_email_mismatch',
      'engagement_already_exists',
      'payment_already_paid',
      'visit_already_in_batch',
      'visit_not_found',
      'mfa_required',
      'notice_not_presented',
      'consent_required',
      'invalid_category',
      'sharing_authorisation_required',
      'sharing_authorisation_forbidden',
      'sharing_grant_required',
      'invalid_transition',
      'invalid_engagement_state',
      'visit_not_completed',
      'hard_split_violation',
      'leave_in_past',
      'availability_windows_overlap',
      'credential_id_required',
      'evidence_required',
      'shift_full',
      'invalid_shift_status',
      'shift_not_published',
      'contractor_on_leave',
      'shift_not_found',
      'shift_overlap',
      'support_item_pair',
      'support_item_not_in_catalogue',
      'support_item_name_mismatch',
      'support_item_code',
      'support_item_not_hourly',
      'visit_support_item_is_travel',
      'visit_support_item_is_day_unit',
      'visit_has_only_travel_claims',
      'support_item_required',
      'legacy_sta_ratio_item_forbidden',
      'contractor_already_assigned',
      'quote_required_not_exportable',
      'visit_already_exported',
      'time_entry_not_closed',
      'task_billable_minutes_required',
      'hours_exceed_24_per_day',
      'group_allocation_invalid',
      'provider_abn_required',
      'attendance_locked_exported',
      'visit_locked_after_billing',
      'amendment_reason_required',
      'open_followups_remaining',
      'module_2a_disabled',
      'legal_hold_already_active',
      'legal_hold_already_released',
      'legal_hold_scope_not_found',
      'engagement_not_found',
      'device_recorded_at_in_future',
      'membership_locked_exported',
      'destination_profile_not_found',
      'invalid_rejection_reason',
      'task_minutes_exceed_visit_hours',
      'delivery_postcode_required',
      'price_limit_missing_for_tier',
      'export_already_void',
      'export_not_voidable',
      'travel_item_not_claimable',
      'travel_item_unit_not_exportable',
      'travel_equal_mixed_registration_groups',
      'travel_registration_group_mismatch',
      'trip_kms_requires_rate_snapshots',
      'trip_kms_travel_unresolvable',
      'labour_requires_rate_snapshots',
      'labour_travel_not_permitted',
      'labour_travel_unclaimed_exists',
      'labour_snapshot_item_not_hourly',
      'labour_snapshot_item_not_in_catalogue',
      'ndis_number_in_use',
      'ndis_required',
      'segments_required',
      'participant_segments_missing',
      'shift_participant_not_on_shift',
      'segment_outside_visit_window',
      'segment_overlap',
      'segment_end_before_start',
      'segment_sleepover_too_short',
      'segment_sleepover_must_cross_midnight',
    ];
    for (final k in known) {
      if (d == k || d.contains(k)) return k;
    }
    if (d.toLowerCase().contains('permission')) return 'missing_permission';
    if (status == 403) return 'forbidden';
    if (status == 402) return 'billing_gate';
    if (status == 429) return 'rate_limited';
    if (d.toLowerCase().contains('subscription')) {
      return 'require_active_subscription';
    }
    return 'unknown';
  }

  static AppFailurePresentation _presentationFor(String code, int? status) {
    switch (code) {
      case 'wrong_actor_type':
      case 'hard_split_violation':
      case 'must_change_password':
      case 'counsel_pending':
      case 'counsel_pending_policy':
        return AppFailurePresentation.screen;
      case 'subscription_expired':
      case 'require_active_subscription':
      case 'billing_gate':
        return AppFailurePresentation.billingGate;
      case 'eligibility_incomplete':
      case 'credential_gate_blocked':
      case 'assign_gate_blocked':
      case 'service_agreement_missing':
      case 'budget_burn_blocked':
      case 'budget_override_forbidden':
      case 'geofence_rejected':
      case 'forms_incomplete':
      case 'required_forms_incomplete':
      case 'docs_incomplete':
      case 'scan_blocked':
      case 'standing_job_exists':
      case 'horizon_window_too_large':
      case 'horizon_truncated':
      case 'split_blocked_by_active_visit':
      case 'contractor_not_found':
      case 'visit_overlap':
      case 'clock_overlap':
      case 'shift_overlap':
      case 'site_or_branch_required':
      case 'leave_in_past':
      case 'availability_windows_overlap':
      case 'evidence_required':
      case 'shift_full':
      case 'invalid_shift_status':
      case 'shift_not_published':
      case 'attendance_locked_exported':
      case 'visit_locked_after_billing':
      case 'amendment_reason_required':
      case 'open_followups_remaining':
      case 'module_2a_disabled':
      case 'legal_hold_already_active':
      case 'legal_hold_already_released':
      case 'legal_hold_scope_not_found':
      case 'engagement_not_found':
      case 'device_recorded_at_in_future':
      case 'membership_locked_exported':
      case 'contractor_on_leave':
      case 'shift_not_found':
      case 'support_item_pair':
      case 'support_item_code':
      case 'support_item_not_in_catalogue':
      case 'support_item_name_mismatch':
      case 'support_item_required':
      case 'legacy_sta_ratio_item_forbidden':
      case 'contractor_already_assigned':
      case 'support_item_not_hourly':
      case 'visit_support_item_is_travel':
      case 'visit_support_item_is_day_unit':
      case 'visit_has_only_travel_claims':
      case 'quote_required_not_exportable':
      case 'visit_already_exported':
      case 'time_entry_not_closed':
      case 'task_billable_minutes_required':
      case 'task_minutes_exceed_visit_hours':
      case 'delivery_postcode_required':
      case 'price_limit_missing_for_tier':
      case 'export_already_void':
      case 'export_not_voidable':
      case 'travel_item_not_claimable':
      case 'travel_item_unit_not_exportable':
      case 'travel_equal_mixed_registration_groups':
      case 'travel_registration_group_mismatch':
      case 'trip_kms_requires_rate_snapshots':
      case 'trip_kms_travel_unresolvable':
      case 'labour_requires_rate_snapshots':
      case 'labour_travel_not_permitted':
      case 'labour_travel_unclaimed_exists':
      case 'labour_snapshot_item_not_hourly':
      case 'labour_snapshot_item_not_in_catalogue':
      case 'segments_required':
      case 'participant_segments_missing':
      case 'shift_participant_not_on_shift':
      case 'segment_outside_visit_window':
      case 'segment_overlap':
      case 'segment_end_before_start':
      case 'segment_sleepover_too_short':
      case 'segment_sleepover_must_cross_midnight':
      case 'visit_cancelled':
      case 'visit_already_completed':
      case 'clock_times_in_future':
        return AppFailurePresentation.inline;
      case 'proxy_required':
        return AppFailurePresentation.inline;
      case 'sharing_grant_required':
        return AppFailurePresentation.inline;
      case 'rate_limited':
        return AppFailurePresentation.toast;
      case 'mfa_required':
        return AppFailurePresentation.screen;
      default:
        if (status == 401) return AppFailurePresentation.reLogin;
        if (status == 402) return AppFailurePresentation.billingGate;
        if (status == 429) return AppFailurePresentation.toast;
        return AppFailurePresentation.toast;
    }
  }

  static String _userMessage(String code, String fallback) {
    switch (code) {
      case 'wrong_actor_type':
        return 'This account can’t use this area. Sign in with the correct account type.';
      case 'must_change_password':
        return 'You must set a new password before continuing.';
      case 'missing_permission':
        return 'You don’t have permission for this action.';
      case 'forbidden':
        return 'You don’t have access to this action.';
      case 'subscription_expired':
      case 'require_active_subscription':
      case 'billing_gate':
        return 'Subscription inactive — renew on the billing page.';
      case 'geofence_rejected':
        return 'You’re outside the allowed area. Move closer and try again.';
      case 'forms_incomplete':
      case 'required_forms_incomplete':
        return 'Complete required forms before finishing the visit.';
      case 'docs_incomplete':
        return 'Upload required documents before approval.';
      case 'scan_blocked':
        return 'File failed security scan. Re-upload a clean file.';
      case 'proxy_required':
        return 'This file must be opened through a secure download.';
      case 'eligibility_incomplete':
        return 'Requirements incomplete — review the listed items.';
      case 'credential_gate_blocked':
        return 'Screening or credentials block this roster action — review the listed items or provide an audited override reason.';
      case 'assign_gate_blocked':
        return 'Care competency or housemate compatibility blocks this assign — review the listed items or provide an audited override reason.';
      case 'service_agreement_missing':
        return 'No active signed Service Agreement for a participant on this '
            'shift — records commonly sampled during NDIS audits. Review the '
            'listed participants or provide an audited override reason.';
      case 'compat_subject_required':
        return 'Compatibility rules need a housemate. Link a participant first, then choose who the rule is against.';
      case 'job_not_linked':
        return 'No support is linked to this SIL house. Retry Draft fill shift to auto-create one, or link support under Supports.';
      case 'sil_member_required':
        return 'Link at least one house participant before drafting a fill shift.';
      case 'job_location_required':
        return 'Add a participant site or branch with a map location, then retry Draft fill shift.';
      case 'budget_burn_blocked':
        return 'Publishing would exceed plan budget thresholds — review burn warnings or provide an audited override reason.';
      case 'budget_override_forbidden':
        return 'Plan budget override requires billing.manage. Ask a finance admin to publish with an audited reason.';
      case 'mfa_required':
        return 'Multi-factor authentication required. Complete MFA, then retry.';
      case 'notice_not_presented':
        return 'Collection notice must be presented before creating this credential.';
      case 'consent_required':
        return 'Consent is required for this sensitive credential type.';
      case 'invalid_category':
        return 'That credential type is not allowed.';
      case 'sharing_authorisation_required':
      case 'sharing_authorisation_forbidden':
        return 'Could not record sharing authorisation. Try again or contact support.';
      case 'sharing_grant_required':
        return 'This support worker has not shared credentials with your organisation yet.';
      case 'invalid_transition':
        return 'This action isn’t available for the engagement’s current '
            'status. If documents are still pending, review credentials '
            'first, then try again.';
      case 'invalid_engagement_state':
        return 'This support worker is no longer in your directory.';
      case 'visit_not_completed':
        return 'Complete the visit before exporting or adding to a payment batch.';
      case 'counsel_pending':
      case 'counsel_pending_policy':
      case 'legal_document_unavailable':
        return 'This legal document is not available yet.';
      case 'ndis_number_in_use':
        return 'This NDIS number is already used by another participant.';
      case 'ndis_required':
        return 'NDIS number is required.';
      case 'engagement_not_active':
        return 'Engagement isn’t active. Contact your admin.';
      case 'invalid_visit_status':
        return 'Cannot change this visit in its current status. Refresh and try again.';
      case 'visit_cancelled':
        return 'This visit was cancelled. Refresh and pick another visit.';
      case 'visit_already_completed':
        return 'This visit is already completed.';
      case 'clock_times_in_future':
        return 'Arrival and departure can’t be in the future.';
      case 'visit_overlap':
        return 'Overlapping visit — adjust the window or use partial generate.';
      case 'clock_overlap':
        return 'This clock time overlaps another shift for this support worker.';
      case 'shift_overlap':
        return 'A shift for this support already exists in that time window.';
      case 'leave_in_past':
        return 'Leave cannot end before today. Choose dates that are still current or in the future.';
      case 'availability_windows_overlap':
        return 'Availability windows on the same day cannot overlap.';
      case 'credential_id_required':
        return 'Select a credential to view access history.';
      case 'evidence_required':
        return 'Upload at least one evidence file before saving this credential.';
      case 'site_or_branch_required':
        return 'Add a site or branch for this participant before booking support.';
      case 'standing_job_exists':
        return 'This participant already has ongoing support. Open it, or book one extra session.';
      case 'horizon_window_too_large':
        return 'Choose a window of 14 days or less.';
      case 'horizon_truncated':
        return 'Filled as many upcoming shifts as allowed. Open roster again to continue.';
      case 'split_blocked_by_active_visit':
        return 'Can’t change this pattern — a future visit is already in progress or completed.';
      case 'contractor_not_found':
        return 'No support worker registered with that email/phone.';
      case 'hard_split_violation':
        return 'This user can’t be invited as a support worker.';
      case 'email_required_for_registration_invite':
        return 'An email address is required to send a registration invite.';
      case 'email_already_registered':
        return 'This email is already registered on another invite path.';
      case 'primary_site_already_exists':
        return 'This participant already has a primary site. Refresh and try again.';
      case 'invite_token_invalid':
        return 'This registration invite is invalid or has expired.';
      case 'invite_email_mismatch':
        return 'Register using the email address that received this invite.';
      case 'payment_already_paid':
        return 'Visit is already paid.';
      case 'visit_already_in_batch':
        return 'Visit is already in a payment batch.';
      case 'visit_not_found':
        return 'Visit not found.';
      case 'rate_limited':
        return 'Too many attempts — try again shortly.';
      case 'shift_full':
        return 'This shift is already filled.';
      case 'invalid_shift_status':
        return 'This shift can’t be changed in its current state.';
      case 'shift_not_published':
        return 'This shift is not live yet — ask your coordinator to publish.';
      case 'contractor_on_leave':
        return 'You’re on leave for this day.';
      case 'shift_not_found':
        return 'Shift not found.';
      case 'support_item_pair':
        return 'Enter both NDIS code and name, or clear both.';
      case 'support_item_code':
        return 'Invalid NDIS item number format.';
      case 'support_item_not_in_catalogue':
        return 'Item not in the current NDIS catalogue.';
      case 'support_item_name_mismatch':
        return 'Name does not match the catalogue — pick from search.';
      case 'support_item_required':
        return 'Choose a support item before publishing or generating shifts.';
      case 'contractor_already_assigned':
        return 'That support worker is already assigned to this shift.';
      case 'visit_has_only_travel_claims':
        return 'This visit has travel claims but no hourly support item. Set an hourly item on the visit, then export — travel will be included automatically.';
      case 'visit_support_item_is_travel':
        return 'This visit’s support item is a travel (Each) item, not hourly. Set an hourly support item on the visit, and keep travel under Travel claims.';
      case 'visit_support_item_is_day_unit':
        return 'This visit’s support item is a day-rate item, not hourly. Set an hourly support item on the visit; add accommodation separately if needed.';
      case 'legacy_sta_ratio_item_forbidden':
        return 'Legacy STA ratio packages cannot be claimed. '
            'Pick an unbundled support item.';
      case 'support_item_not_hourly':
        return 'Use an hourly (H) support item for visits. Travel and other non-hour items can’t be the visit support item.';
      case 'quote_required_not_exportable':
        return 'Quote-required items cannot be auto-exported.';
      case 'visit_already_exported':
        return 'Already included in an export — void that export to rebill.';
      case 'time_entry_not_closed':
        return 'Close the time entry before exporting this visit.';
      case 'task_billable_minutes_required':
        return 'Set billable minutes on each billed task.';
      case 'task_minutes_exceed_visit_hours':
        return 'Task minutes exceed the visit duration.';
      case 'hours_exceed_24_per_day':
        return 'Closed clocks for a participant exceed 24 hours on one day.';
      case 'group_allocation_invalid':
        return 'Group participant allocations must sum to 100%. Fix the shift first.';
      case 'provider_abn_required':
        return 'Add the provider ABN in Settings before exporting plan-managed claims.';
      case 'attendance_locked_exported':
        return 'Attendance is locked after invoice export. Void the export first.';
      case 'visit_locked_after_billing':
        return 'This visit has been billed and can no longer be edited. '
            'Users with amendment permission can amend with a required reason.';
      case 'amendment_reason_required':
        return 'An amendment reason is required when changing a billed visit.';
      case 'open_followups_remaining':
        return 'Cannot close this incident until all corrective actions are '
            'completed and (for reportable incidents) commission reference, '
            'notified date, and root cause are recorded.';
      case 'module_2a_disabled':
        return 'Restrictive practices (Module 2A) is not enabled for this '
            'organisation.';
      case 'legal_hold_already_active':
        return 'A legal hold is already active for this record.';
      case 'legal_hold_already_released':
        return 'This legal hold was already released.';
      case 'legal_hold_scope_not_found':
        return 'That client, engagement, or worker was not found in this tenant.';
      case 'engagement_not_found':
        return 'No engagement found for this worker with your organisation.';
      case 'device_recorded_at_in_future':
        return 'Device recorded time cannot be in the future.';
      case 'membership_locked_exported':
        return 'Group membership is locked after invoice export. '
            'Void the export, then change participants and rebill.';
      case 'destination_profile_not_found':
        return 'Choose an active plan-manager destination profile.';
      case 'invalid_rejection_reason':
        return 'Pick a valid rejection reason.';
      case 'delivery_postcode_required':
        return 'Support location needs a postcode for pricing, or set a price tier override.';
      case 'price_limit_missing_for_tier':
        return 'That support item has no catalogue price for one of the '
            'pricing tiers (national / remote / very remote). '
            'Pick a different hourly support item on the Support step, '
            'or update the NDIS catalogue prices for this item.';
      case 'export_already_void':
        return 'This export was already voided.';
      case 'export_not_voidable':
        return 'Only finalized exports can be voided.';
      case 'travel_item_not_claimable':
        return "That support item isn’t a travel claim item. Pick Provider travel – non-labour or Activity Based Transport from the list.";
      case 'travel_item_unit_not_exportable':
        return 'Travel claims must use a per-kilometre (Each) item, not an hourly one. Choose a travel item from the list.';
      case 'travel_equal_mixed_registration_groups':
        return "These participants have different NDIS support types, so one shared travel item can’t be split equally. Switch to Nominated, or add a separate travel claim per support type.";
      case 'travel_registration_group_mismatch':
        return 'This travel item doesn’t match the participant’s support type (registration group). Pick the travel item that sits under the same support group as their visit support item — or change who the claim is nominated to.';
      case 'trip_kms_requires_rate_snapshots':
        return 'Publish the shift first so each participant has a support item. Trip kilometres need that to pick the matching travel claim item.';
      case 'trip_kms_travel_unresolvable':
        return 'No Provider travel / Activity Based Transport kilometre item exists in the catalogue for this support type. Import the current NDIS catalogue, or ask staff to add the travel claim with the correct item.';
      case 'labour_requires_rate_snapshots':
        return 'Publish the shift first so each participant has a rate snapshot. Support worker travel time uses that hourly support item.';
      case 'labour_travel_not_permitted':
        return 'Provider Travel isn’t allowed for this support item in the catalogue. Choose a different support item on the visit, or use vehicle kilometres instead.';
      case 'labour_travel_unclaimed_exists':
        return 'This shift already has an unclaimed support worker travel-time claim. Edit or claim that one first, or wait until it’s exported.';
      case 'labour_snapshot_item_not_hourly':
        return 'Support worker travel time needs an hourly (H) support item on the participant’s rate snapshot. Update the published support item and try again.';
      case 'labour_snapshot_item_not_in_catalogue':
        return 'The participant’s published support item isn’t in the active catalogue. Re-publish the shift with a current catalogue item.';
      case 'segments_required':
        return 'Add at least one segment before saving.';
      case 'participant_segments_missing':
        return 'Every active participant needs at least one segment.';
      case 'shift_participant_not_on_shift':
        return 'A segment references a participant who is not on this shift.';
      case 'segment_outside_visit_window':
        return 'Each segment must sit inside the visit start and end times.';
      case 'segment_overlap':
        return 'Segments overlap for the same participant. Adjust times or kinds.';
      case 'segment_end_before_start':
        return 'Segment end must be after start.';
      case 'segment_sleepover_too_short':
        return 'A sleepover must be at least 8 hours.';
      case 'segment_sleepover_must_cross_midnight':
        return 'A sleepover should cross midnight.';
      default:
        return fallback;
    }
  }
}

/// Deprecated name — use [AppFailure].
typedef ApiFailure = AppFailure;
typedef ApiFailurePresentation = AppFailurePresentation;
