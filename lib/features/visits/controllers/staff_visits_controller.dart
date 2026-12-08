import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/routes/middlewares/auth_route_utils.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../core/time/tenant_civil_time.dart';
import '../../../shared/utils/name_sort.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/eligibility_incomplete_panel.dart';
import '../../quality/utils/sa_roster_warning.dart';
import '../../quality/widgets/sa_roster_warning_banner.dart';
import '../../payroll/controllers/staff_tenant_settings_controller.dart';
import '../../payroll/data/repositories/payroll_repository.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../clients/utils/client_quick_facts.dart';
import '../../engagements/data/models/engagement_models.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../../jobs/data/models/job_models.dart';
import '../../jobs/data/repositories/jobs_repository.dart';
import '../../billing/data/models/billing_models.dart';
import '../../rostering/data/composer_models.dart';
import '../../rostering/domain/occurrence_draft.dart';
import '../../rostering/domain/roster_composer_args.dart';
import '../../shifts/data/models/shift_models.dart';
import '../../shifts/data/models/shift_travel_models.dart';
import '../../shifts/data/repositories/shifts_repository.dart';
import '../../shifts/group_travel/group_shift_travel_args.dart';
import '../utils/assign_availability.dart';
import '../utils/visit_billing_utils.dart';
import '../data/models/roster_overlay_models.dart';
import '../data/models/visit_models.dart';
import '../data/repositories/visits_repository.dart';
import '../roster/roster_grid_model.dart';
import '../roster/support_filter.dart';

class StaffVisitsController extends GetxController {
  StaffVisitsController({
    required VisitsRepository repository,
    required ShiftsRepository shiftsRepository,
    required JobsRepository jobsRepository,
    required EngagementsRepository engagementsRepository,
    required ClientsRepository clientsRepository,
    required SessionService session,
    PayrollRepository? payroll,
    Future<String?> Function({required List<String> reasons})?
    promptBurnOverride,
  }) : _repository = repository,
       _shiftsRepository = shiftsRepository,
       _jobsRepository = jobsRepository,
       _engagementsRepository = engagementsRepository,
       _clientsRepository = clientsRepository,
       _session = session,
       _payroll = payroll,
       _promptBurnOverride = promptBurnOverride;

  final VisitsRepository _repository;
  final ShiftsRepository _shiftsRepository;
  final JobsRepository _jobsRepository;
  final EngagementsRepository _engagementsRepository;
  final ClientsRepository _clientsRepository;
  final SessionService _session;
  final PayrollRepository? _payroll;
  final Future<String?> Function({required List<String> reasons})?
  _promptBurnOverride;

  final shifts = <ShiftOut>[].obs;
  final jobs = <JobOut>[].obs;
  final engagements = <EngagementOut>[].obs;
  final selected = Rxn<VisitOut>();
  final selectedShift = Rxn<ShiftOut>();
  final isLoading = false.obs;
  final isSaving = false.obs;
  final isRefreshing = false.obs;
  final travelLoading = false.obs;
  final isFillingHorizon = false.obs;
  final errorMessage = RxnString();

  /// Structured reasons from ``credential_gate_blocked`` on assign/publish.
  final credentialGateReasons = <String>[].obs;

  /// G13 soft warn: `sa_missing:{client_id}` codes from the last publish/assign.
  final saGateWarnings = <String>[].obs;

  /// G13 hard mode: `sa_missing:{client_id}` reasons from ``service_agreement_missing``.
  final saGateReasons = <String>[].obs;
  final overlay = Rxn<RosterOverlayOut>();
  final overlayWarning = RxnString();
  final boardVisits = <VisitOut>[].obs;

  final editingVisitSupportItemCode = RxnString();
  final editingVisitSupportItemName = RxnString();
  final editingTaskSupportCodes = <String, String?>{}.obs;
  final editingTaskSupportNames = <String, String?>{}.obs;
  final editingPriceTierOverride = RxnString();
  final priceTierEditBlocked = false.obs;
  final editingTaskBillableMinutes = <String, int?>{}.obs;
  final participantNdisNumber = RxnString();
  final isLoadingParticipantNdis = false.obs;

  /// Job / plan NDIS item for [selectedShift] (read-only on shift detail).
  final shiftSupportItemCode = RxnString();
  final shiftSupportItemName = RxnString();
  final isLoadingShiftSupportItem = false.obs;

  /// Board range: aligned to tenant civil week when timezone is available.
  final rangeStart = DateTime.now().obs;
  final tenantTimezone = ''.obs;
  bool _tenantTimezoneLoaded = false;
  final jobIdFilter = ''.obs;
  final clientIdFilter = ''.obs;

  /// Default Live (published) so draft/cancelled do not clutter the board.
  final statusFilter = 'published'.obs;
  bool pendingCreateShift = false;
  bool skipHorizonOnce = false;
  String? pendingClientIdFilter;

  bool _horizonInFlight = false;
  DateTime? _horizonLastAttempt;

  /// Bumped on every [load] / week change so a slower older fetch cannot overwrite.
  int _boardLoadEpoch = 0;

  /// First successful week alignment for this controller instance (survives tab remounts).
  bool _boardRangeAligned = false;

  /// True after the user moves the week with ‹ › — blocks late align from [ensureBoardLoaded].
  bool _userMovedRange = false;

  @visibleForTesting
  int horizonSnackCount = 0;

  bool get canManage => _session.hasPermission(AppPermissions.shiftsManage);
  bool get canEditVisitSupportItem {
    final visit = selected.value;
    return visit != null &&
        canManage &&
        (visit.isScheduled || visit.isCheckedIn || visit.isCompleted) &&
        visit.paymentStatus == 'unpaid' &&
        !visit.isInvoiceExported;
  }

  /// True when the support-item picker differs from the last saved visit.
  bool get hasUnsavedVisitSupportItem {
    final visit = selected.value;
    if (visit == null || !canEditVisitSupportItem) return false;
    return editingVisitSupportItemCode.value != visit.supportItemCode ||
        editingVisitSupportItemName.value != visit.supportItemName;
  }

  bool get canRecordVisit {
    final visit = selected.value;
    if (visit == null) return false;
    if (!_session.hasPermission(AppPermissions.attendanceAdjust)) return false;
    return visit.isScheduled || visit.isCheckedIn;
  }

  bool get canEditVisitPriceTier {
    final visit = selected.value;
    return visit != null &&
        canManage &&
        !visit.isCancelled &&
        !priceTierEditBlocked.value;
  }

  bool get canEditVisitTaskBilling => canEditVisitPriceTier;

  bool get taskMinutesExceedVisitWarning {
    final visit = selected.value;
    if (visit == null) return false;
    return taskMinutesExceedVisitDuration(visit);
  }

  int get visitScheduledMinutes {
    final visit = selected.value;
    if (visit == null) return 0;
    return visitScheduledDurationMinutes(visit);
  }

  int get codedTaskMinutesTotal {
    final visit = selected.value;
    if (visit == null) return 0;
    return codedTaskBillableMinutesTotal(visit);
  }

  bool get hasCodedTasks {
    final visit = selected.value;
    if (visit == null) return false;
    return visitHasCodedTasks(visit);
  }

  bool get canRead =>
      _session.hasPermission(AppPermissions.shiftsRead) ||
      _session.hasPermission(AppPermissions.shiftsManage) ||
      _session.hasPermission(AppPermissions.visitsRead) ||
      _session.hasPermission(AppPermissions.visitsManage) ||
      _session.hasPermission(AppPermissions.jobsManage);

  List<EngagementOut> get assignableEngagements => sortedByName(
    engagements.where(
      (e) =>
          e.isActive || e.isApproved || e.isPendingDocs || e.isAwaitingApproval,
    ),
    (e) => e.displayName,
  );

  /// Unique clients from jobs + loaded shifts for the board filter.
  List<({String id, String name})> get clientFilterOptions {
    final byId = <String, String>{};
    for (final job in jobs) {
      final id = job.clientId?.trim();
      if (id == null || id.isEmpty) continue;
      byId.putIfAbsent(
        id,
        () =>
            (job.clientName?.trim().isNotEmpty == true)
                ? job.clientName!.trim()
                : id,
      );
    }
    for (final shift in shifts) {
      final id = shift.clientId?.trim();
      if (id == null || id.isEmpty) continue;
      byId.putIfAbsent(
        id,
        () =>
            (shift.clientName?.trim().isNotEmpty == true)
                ? shift.clientName!.trim()
                : id,
      );
    }
    final list = byId.entries
        .map((e) => (id: e.key, name: e.value))
        .toList(growable: false)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  RosterGrid get grid {
    final start = DateTime(
      rangeStart.value.year,
      rangeStart.value.month,
      rangeStart.value.day,
    );
    final people =
        assignableEngagements
            .map(
              (e) => RosterPerson(
                contractorId: e.contractorId,
                displayName:
                    (e.contractorName?.trim().isNotEmpty == true)
                        ? e.contractorName!.trim()
                        : 'Support worker',
              ),
            )
            .toList()
          ..sort(
            (a, b) => a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            ),
          );
    return buildRosterGrid(
      rangeStart: start,
      dayCount: 7,
      shifts: shifts.toList(),
      people: people,
      overlay: overlay.value ?? const RosterOverlayOut(contractors: []),
      clientIdFilter:
          clientIdFilter.value.isEmpty ? null : clientIdFilter.value,
      tenantTimezone: _effectiveTenantTimezone,
    );
  }

  DateTime get _fromUtc =>
      tenantCivilDateStartUtc(rangeStart.value, _effectiveTenantTimezone);

  DateTime get _toUtc => tenantCivilDateStartUtc(
    rangeStart.value.add(const Duration(days: 7)),
    _effectiveTenantTimezone,
  );

  String? get _effectiveTenantTimezone {
    final sessionTz = _session.tenantTimezone.value?.trim();
    if (sessionTz != null && sessionTz.isNotEmpty) return sessionTz;
    final tz = tenantTimezone.value.trim();
    return tz.isEmpty ? null : tz;
  }

  /// Rolling 14-day fill window from tenant civil start of today (D15).
  DateTime get _horizonFromUtc =>
      tenantHorizonWindowUtc(
        DateTime.now().toUtc(),
        _effectiveTenantTimezone,
      ).from;

  DateTime get _horizonToUtc =>
      tenantHorizonWindowUtc(
        DateTime.now().toUtc(),
        _effectiveTenantTimezone,
      ).to;

  /// Tier-2 shell re-enter: soft board refresh; keep date/filters/selection.
  void onScreenReenter() {
    errorMessage.value = null;
    // Avoid stacking a refresh on top of an in-flight week-arrow load.
    if (isLoading.value) return;
    // ignore: discarded_futures
    load();
  }

  @override
  void onInit() {
    super.onInit();
    applyRouteArgs();
  }

  void applyRouteArgs() {
    final routeId = routeParam('id');
    final args = routeArguments();
    if (args is Map) {
      final v = args['visit'];
      if (v is VisitOut && (routeId == null || routeId == v.id)) {
        selected.value = v;
        _syncSupportItemEditors(v);
      }
      final shift = args['shift'];
      if (shift is ShiftOut && (routeId == null || routeId == shift.id)) {
        selectedShift.value = shift;
      }
      if (args['job_id'] != null) {
        jobIdFilter.value = args['job_id'].toString();
      }
      if (args['skipHorizonOnce'] == true) skipHorizonOnce = true;
      if (args['client_id'] != null) {
        pendingClientIdFilter = args['client_id'].toString();
      }
      pendingCreateShift = args['create'] == true;
      return;
    }
    if (args is VisitOut && (routeId == null || routeId == args.id)) {
      selected.value = args;
      _syncSupportItemEditors(args);
    }
    if (args is ShiftOut && (routeId == null || routeId == args.id)) {
      selectedShift.value = args;
    }
  }

  bool consumePendingCreateShift() {
    if (!pendingCreateShift) return false;
    pendingCreateShift = false;
    return true;
  }

  /// Loads tenant IANA timezone once (session, then settings, then payroll).
  Future<void> loadTenantTimezone() async {
    if (_tenantTimezoneLoaded) return;
    _tenantTimezoneLoaded = true;
    final sessionTz = _session.tenantTimezone.value?.trim();
    if (sessionTz != null && sessionTz.isNotEmpty) {
      tenantTimezone.value = sessionTz;
      return;
    }
    if (Get.isRegistered<StaffTenantSettingsController>()) {
      final tz =
          Get.find<StaffTenantSettingsController>().tenant.value?.timezone;
      if (tz != null && tz.trim().isNotEmpty) {
        tenantTimezone.value = tz.trim();
        return;
      }
    }
    final id = _session.tenantId.value;
    if (id == null || id.isEmpty || _payroll == null) return;
    try {
      final t = await _payroll.getTenant(id);
      tenantTimezone.value = t.timezone?.trim() ?? '';
    } catch (_) {
      // Roster still works on device-local civil days.
    }
  }

  /// Sets [rangeStart] to Monday 00:00 of the tenant civil week containing [utcNow].
  void alignRangeToTenantWeek(DateTime utcNow) {
    rangeStart.value = startOfTenantWeekMonday(
      utcNow,
      _effectiveTenantTimezone,
    );
  }

  /// Only entry point for roster board list fetch.
  Future<void> ensureBoardLoaded() async {
    // Align synchronously before any await so ‹ › during timezone/jobs fetch
    // is not wiped by a late alignRangeToTenantWeek.
    if (!_boardRangeAligned && !_userMovedRange) {
      alignRangeToTenantWeek(DateTime.now().toUtc());
      _boardRangeAligned = true;
    }
    final epochAtStart = _boardLoadEpoch;
    await loadTenantTimezone();
    // Timezone may refine Monday once; never override a user week move.
    if (!_userMovedRange) {
      alignRangeToTenantWeek(DateTime.now().toUtc());
      _boardRangeAligned = true;
    }
    await loadJobs();
    await loadEngagements();
    // Week arrows already issued a newer load — do not stomp it.
    if (_userMovedRange && _boardLoadEpoch != epochAtStart) {
      return;
    }
    await load();
    if (skipHorizonOnce) {
      skipHorizonOnce = false;
      return;
    }
    if (_userMovedRange && _boardLoadEpoch != epochAtStart) {
      return;
    }
    unawaited(_fillHorizon());
  }

  Future<void> _fillHorizon() async {
    if (_horizonInFlight) return;
    if (!_session.hasPermission(AppPermissions.jobsManage)) return;
    final last = _horizonLastAttempt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 60)) {
      return;
    }
    _horizonInFlight = true;
    isFillingHorizon.value = true;
    _horizonLastAttempt = DateTime.now();
    try {
      final result = await _jobsRepository.ensureHorizon(
        HorizonRequest(from: _horizonFromUtc, to: _horizonToUtc),
      );
      final created = result.createdShiftIds.length;
      if (created > 0) {
        await load();
        notifyRosterUpdated(created);
      }
    } on AppFailure catch (e) {
      // D17: list already painted — do not set errorMessage.
      if (e.code == 'rate_limited' || e.statusCode == 429) {
        if (!Get.testMode) {
          AppToast.error('Too many requests', e.message);
        }
      }
    } finally {
      _horizonInFlight = false;
      isFillingHorizon.value = false;
    }
  }

  void notifyRosterUpdated(int created) {
    if (created <= 0) return;
    horizonSnackCount++;
    if (Get.testMode) return;
    AppToast.success(
      'Roster updated',
      '$created new time${created == 1 ? '' : 's'} added.',
    );
  }

  Future<void> load() async {
    if (!canRead) {
      errorMessage.value = 'Missing shifts.read permission.';
      return;
    }
    final epoch = ++_boardLoadEpoch;
    final from = _fromUtc;
    final to = _toUtc;
    final clientFilter = clientIdFilter.value.trim();
    final status = statusFilter.value.trim();
    final jobId =
        jobIdFilter.value.trim().isEmpty ? null : jobIdFilter.value.trim();
    // Backend omits cancelled unless include_cancelled=true.
    final includeCancelled = status.isEmpty || status == 'cancelled';

    isLoading.value = true;
    errorMessage.value = null;
    overlayWarning.value = null;
    Future<RosterOverlayOut?>? overlayFuture;
    Future<List<VisitOut>>? visitsFuture;
    try {
      // D20: isolate overlay failure from shifts — soft banner only.
      final shiftsFuture = _shiftsRepository.listShifts(
        from: from,
        to: to,
        jobId: jobId,
        participantId: clientFilter.isEmpty ? null : clientFilter,
        includeCancelled: includeCancelled,
      );
      overlayFuture = () async {
        try {
          return await _repository.fetchRosterOverlay(from: from, to: to);
        } catch (_) {
          if (epoch == _boardLoadEpoch) {
            overlayWarning.value = 'Leave/availability unavailable';
          }
          return null;
        }
      }();
      visitsFuture = () async {
        try {
          return await _repository.listVisits(
            from: from,
            to: to,
            includeNested: false,
          );
        } catch (_) {
          return const <VisitOut>[];
        }
      }();
      final listRaw = await shiftsFuture;
      if (epoch != _boardLoadEpoch) return;
      final list =
          status.isEmpty
              ? listRaw
              : listRaw
                  .where((s) => s.status == status)
                  .toList(growable: false);
      list.sort((a, b) => a.scheduledStart.compareTo(b.scheduledStart));
      shifts.assignAll(list);
    } on AppFailure catch (e) {
      if (epoch != _boardLoadEpoch) return;
      errorMessage.value = e.message;
      boardVisits.clear();
    } catch (e) {
      if (epoch != _boardLoadEpoch) return;
      errorMessage.value = e.toString();
      boardVisits.clear();
    } finally {
      // Paint shifts before waiting on overlay (D20 / paint-first).
      if (epoch == _boardLoadEpoch) {
        isLoading.value = false;
      }
    }
    if (overlayFuture != null) {
      final nextOverlay =
          await overlayFuture ?? const RosterOverlayOut(contractors: []);
      if (epoch != _boardLoadEpoch) return;
      overlay.value = nextOverlay;
    }
    if (visitsFuture != null) {
      final nextVisits = await visitsFuture;
      if (epoch != _boardLoadEpoch) return;
      boardVisits.assignAll(nextVisits);
    }
  }

  Future<void> loadJobs() async {
    try {
      jobs.assignAll(await _jobsRepository.listJobs());
      _applyPendingClientFilter();
    } catch (_) {
      // Optional filter list.
    }
  }

  void _applyPendingClientFilter() {
    final clientId = pendingClientIdFilter;
    if (clientId == null || clientId.isEmpty) return;
    clientIdFilter.value = clientId;
    pendingClientIdFilter = null;
  }

  Future<void> loadEngagements() async {
    try {
      engagements.assignAll(
        await _engagementsRepository.listTenantEngagements(),
      );
    } catch (_) {
      // Assign picker may be empty without engagements.read.
    }
  }

  void setJobFilter(String? jobId) {
    jobIdFilter.value = jobId ?? '';
    load();
  }

  void setClientFilter(String? clientId) {
    clientIdFilter.value = clientId ?? '';
    // Drop support selection on client change — a previous client's jobId must
    // not pin the shift query when switching between clients (D3).
    if (jobIdFilter.value.isNotEmpty) {
      jobIdFilter.value = '';
    }
    load();
  }

  /// Whether the Support/job filter should show for the current selection.
  bool get showSupportFilter => shouldShowSupportFilter(
    jobs,
    clientId: clientIdFilter.value.isEmpty ? null : clientIdFilter.value,
  );

  /// Open supports for the Support filter (scoped to client when selected).
  List<JobOut> get supportsForSelectedClient => jobsForSupportFilter(
    jobs,
    clientId: clientIdFilter.value.isEmpty ? null : clientIdFilter.value,
  );

  void shiftRange(int days) {
    _userMovedRange = true;
    // Invalidate in-flight fetches immediately so they cannot paint the wrong week.
    _boardLoadEpoch++;
    shifts.clear();
    rangeStart.value = rangeStart.value.add(Duration(days: days));
    unawaited(load());
  }

  /// Show unpublished drafts and jump the board to the week of [scheduledStartUtc].
  ///
  /// Draft SIL fills are status=draft; the board defaults to Live (published).
  void revealDraftOnBoard(DateTime scheduledStartUtc) {
    statusFilter.value = 'draft';
    _userMovedRange = true;
    alignRangeToTenantWeek(scheduledStartUtc.toUtc());
    _boardRangeAligned = true;
    _boardLoadEpoch++;
    shifts.clear();
    unawaited(load());
  }

  void setStatusFilter(String? status) {
    statusFilter.value = status ?? '';
    load();
  }

  Future<void> openShiftDetail(ShiftOut shift) async {
    selectedShift.value = shift;
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffShiftDetail,
        query: {'id': shift.id},
      ),
      extra: shift,
    );
  }

  Future<void> openShiftFromTile(RosterTile tile) async {
    ShiftOut? match;
    for (final shift in shifts) {
      if (shift.id == tile.shiftId) {
        match = shift;
        break;
      }
    }
    if (match == null) return;
    await openShiftDetail(match);
  }

  Future<void> refreshSelectedShift({bool includeTravel = false}) async {
    // URL id wins over a stale in-memory selection (SPA reuse / deep link).
    final id =
        routeParam('id') ??
        selectedShift.value?.id ??
        (routeArguments() is ShiftOut
            ? (routeArguments() as ShiftOut).id
            : null);
    if (id == null) return;
    isRefreshing.value = true;
    if (includeTravel) travelLoading.value = true;
    errorMessage.value = null;
    try {
      selectedShift.value =
          includeTravel
              ? await _shiftsRepository.getShift(id, includeTravel: true)
              : await _shiftsRepository.getShift(id);
      if (!includeTravel) {
        final idx = shifts.indexWhere((s) => s.id == id);
        if (idx >= 0 && selectedShift.value != null) {
          shifts[idx] = selectedShift.value!;
        }
      }
      _applySaSoftWarnings(selectedShift.value);
      await resolveSelectedShiftSupportItem();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isRefreshing.value = false;
      if (includeTravel) travelLoading.value = false;
    }
  }

  JobOut? jobForId(String jobId) {
    for (final job in jobs) {
      if (job.id == jobId) return job;
    }
    return null;
  }

  /// Resolves the standing / planned NDIS support item for [selectedShift].
  ///
  /// Prefer job code+name; then board visit rows for this shift; then unique
  /// segment-template / suggested codes (code only).
  Future<void> resolveSelectedShiftSupportItem() async {
    final shift = selectedShift.value;
    if (shift == null) {
      shiftSupportItemCode.value = null;
      shiftSupportItemName.value = null;
      return;
    }

    isLoadingShiftSupportItem.value = true;
    try {
      JobOut? job = jobForId(shift.jobId);
      if (job == null) {
        try {
          job = await _jobsRepository.getJob(shift.jobId);
          final existing = jobs.indexWhere((j) => j.id == job!.id);
          if (existing >= 0) {
            jobs[existing] = job;
          } else {
            jobs.add(job);
          }
        } on AppFailure {
          // Fall through to shift-local codes.
        }
      }

      final jobCode = job?.supportItemCode?.trim();
      if (jobCode != null && jobCode.isNotEmpty) {
        shiftSupportItemCode.value = jobCode;
        shiftSupportItemName.value = job?.supportItemName?.trim();
        return;
      }

      for (final visit in boardVisits) {
        if (visit.shiftId != shift.id) continue;
        final code = visit.supportItemCode?.trim();
        if (code == null || code.isEmpty) continue;
        shiftSupportItemCode.value = code;
        shiftSupportItemName.value = visit.supportItemName?.trim();
        return;
      }

      final templateCodes = <String>{
        for (final row in shift.segmentTemplate)
          if (row.anchorSupportItemCode.trim().isNotEmpty)
            row.anchorSupportItemCode.trim(),
      };
      if (templateCodes.length == 1) {
        shiftSupportItemCode.value = templateCodes.first;
        shiftSupportItemName.value = null;
        return;
      }

      for (final code in shift.suggestedSupportItemCodes) {
        final trimmed = code.trim();
        if (trimmed.isEmpty) continue;
        shiftSupportItemCode.value = trimmed;
        shiftSupportItemName.value = null;
        return;
      }

      for (final p in shift.participants) {
        final code = p.rateSnapshot?.supportItemCode?.trim();
        if (code == null || code.isEmpty) continue;
        shiftSupportItemCode.value = code;
        shiftSupportItemName.value = null;
        return;
      }

      shiftSupportItemCode.value = null;
      shiftSupportItemName.value = null;
    } finally {
      isLoadingShiftSupportItem.value = false;
    }
  }

  void upsertSelectedShiftTravel(ShiftTravelOut travel) {
    final shift = selectedShift.value;
    if (shift == null || travel.shiftId != shift.id) return;
    final next = List<ShiftTravelOut>.from(shift.travelClaims);
    final index = next.indexWhere((existing) => existing.id == travel.id);
    if (index >= 0) {
      next[index] = travel;
    } else {
      next.add(travel);
    }
    selectedShift.value = shift.copyWith(travelClaims: next);
  }

  void removeSelectedShiftTravel(String travelId) {
    final shift = selectedShift.value;
    if (shift == null) return;
    selectedShift.value = shift.copyWith(
      travelClaims: shift.travelClaims
          .where((travel) => travel.id != travelId)
          .toList(growable: false),
    );
  }

  Future<void> openTravelWizard({ShiftTravelOut? existing}) async {
    final shift = selectedShift.value;
    if (shift == null || !canManage) return;
    final result = await AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffGroupShiftTravel,
        query: {'id': shift.id},
      ),
      extra: GroupShiftTravelArgs(shift: shift, existing: existing),
    );
    if (result is ShiftTravelOut) upsertSelectedShiftTravel(result);
    // Land on shift detail with fresh travel rows (wizard always pops here).
    final selected = selectedShift.value;
    if (selected != null &&
        locationPath(AppNavigator.currentLocation) !=
            AppRoutes.staffShiftDetail) {
      AppNavigator.replace(
        AppNavigator.location(
          AppRoutes.staffShiftDetail,
          query: {'id': selected.id},
        ),
        extra: selected,
      );
    }
    await refreshSelectedShift(includeTravel: true);
  }

  Future<bool> confirmDeleteTravel(ShiftTravelOut travel) async {
    if (Get.testMode) return true;
    return await Get.dialog<bool>(
          AlertDialog(
            title: const Text('Delete travel?'),
            content: Text(
              travel.isLabour
                  ? 'Delete worker travel time from this shift?'
                  : 'Delete ${travel.supportItemCode} from this shift?',
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Get.back(result: true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<void> deleteSelectedShiftTravel(
    ShiftTravelOut travel, {
    bool skipConfirm = false,
  }) async {
    final shift = selectedShift.value;
    if (shift == null ||
        !canManage ||
        travel.isClaimed ||
        isSaving.value ||
        (!skipConfirm && !await confirmDeleteTravel(travel))) {
      return;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      await _shiftsRepository.deleteTravel(shift.id, travel.id);
      removeSelectedShiftTravel(travel.id);
      if (!Get.testMode) {
        AppToast.success(
          'Travel deleted',
          travel.isLabour
              ? 'Provider Travel'
              : (travel.supportItemCode ?? 'Travel'),
        );
      }
    } on AppFailure catch (failure) {
      final message =
          failure.code == 'travel_already_claimed'
              ? 'This travel was already claimed. Void the claiming export first.'
              : failure.message;
      errorMessage.value = message;
      if (!Get.testMode) AppToast.error('Could not delete travel', message);
    } finally {
      isSaving.value = false;
    }
  }

  void hydrateShiftFromArgs() {
    final arg = routeArguments();
    if (arg is ShiftOut) {
      selectedShift.value = arg;
      return;
    }
    if (arg is Map && arg['shift'] is ShiftOut) {
      selectedShift.value = arg['shift'] as ShiftOut;
      return;
    }
    // Id-only refresh: [refreshSelectedShift] loads via routeParam('id').
  }

  Future<void> publishSelectedShift({
    String? overrideReason,
    String? budgetOverrideReason,
  }) async {
    final shift = selectedShift.value;
    if (shift == null) return;
    isSaving.value = true;
    errorMessage.value = null;
    credentialGateReasons.clear();
    saGateReasons.clear();
    saGateWarnings.clear();
    try {
      selectedShift.value = await _shiftsRepository.publishShift(
        shift.id,
        body: ShiftPublishRequest(
          overrideReason: overrideReason,
          budgetOverrideReason: budgetOverrideReason,
        ),
      );
      _applySaSoftWarnings(selectedShift.value);
      if (!Get.testMode) {
        AppToast.success('Published', selectedShift.value!.jobTitle);
      }
      await load();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      if (e.isCredentialGateBlocked ||
          e.isAssignGateBlocked ||
          e.isEligibilityIncomplete) {
        credentialGateReasons.assignAll(e.eligibilityReasons);
        if (overrideReason == null || overrideReason.trim().isEmpty) {
          final reason = await promptCredentialGateOverride(
            reasons: e.eligibilityReasons,
            title: e.isAssignGateBlocked
                ? 'Care / compatibility block'
                : 'Credentials block assign',
          );
          if (reason != null && reason.trim().isNotEmpty) {
            await publishSelectedShift(
              overrideReason: reason.trim(),
              budgetOverrideReason: budgetOverrideReason,
            );
          }
        }
      } else if (e.isServiceAgreementMissing) {
        saGateReasons.assignAll(e.eligibilityReasons);
        if (overrideReason == null || overrideReason.trim().isEmpty) {
          final reason = await promptSaGateOverride(
            reasons: e.eligibilityReasons,
            actionLabel: 'Publish with override',
          );
          if (reason != null && reason.trim().isNotEmpty) {
            isSaving.value = false;
            await publishSelectedShift(
              overrideReason: reason.trim(),
              budgetOverrideReason: budgetOverrideReason,
            );
            return;
          }
        }
      } else if (e.isBudgetBurnBlocked) {
        if (budgetOverrideReason == null ||
            budgetOverrideReason.trim().isEmpty) {
          if (!_session.hasPermission(AppPermissions.billingManage)) {
            if (!Get.testMode) {
              AppToast.error(
                'Could not publish',
                'Plan budget override requires billing.manage.',
              );
            }
          } else {
            final reason = await promptBudgetBurnOverride(
              reasons: e.eligibilityReasons.isEmpty
                  ? const ['Plan budget hard block']
                  : e.eligibilityReasons,
            );
            if (reason != null && reason.trim().isNotEmpty) {
              isSaving.value = false;
              await publishSelectedShift(
                overrideReason: overrideReason,
                budgetOverrideReason: reason.trim(),
              );
              return;
            }
          }
        }
      } else if (e.isBudgetOverrideForbidden) {
        if (!Get.testMode) {
          AppToast.error('Could not publish', e.message);
        }
      } else {
        if (!Get.testMode) {
          AppToast.error('Could not publish', e.message);
        }
      }
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> openPublishWizard() async {
    final shift = selectedShift.value;
    if (shift == null || shift.status != 'draft') return;
    final result = await AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffRosterCompose,
        query: {'id': shift.id},
      ),
      extra: RosterComposerArgs(
        shiftId: shift.id,
        shift: shift,
        jobId: shift.jobId,
        preset: ComposerPreset.group,
        focusSection: ComposerFocusSection.publish,
      ),
    );
    if (result is ShiftOut) {
      selectedShift.value = result;
      allocationHistory.clear();
      await load();
    } else {
      await refreshSelectedShift();
    }
  }

  final allocationHistory = <AllocationChangeLogOut>[].obs;
  final isLoadingAllocationHistory = false.obs;
  final allocationHistoryExpanded = false.obs;

  Future<void> loadAllocationHistory({bool force = false}) async {
    final shift = selectedShift.value;
    if (shift == null) return;
    if (!force && allocationHistory.isNotEmpty) return;
    isLoadingAllocationHistory.value = true;
    try {
      allocationHistory.assignAll(
        await _shiftsRepository.getAllocationChanges(shift.id),
      );
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isLoadingAllocationHistory.value = false;
    }
  }

  Future<void> patchSelectedShiftWorkerCount(int workerCount) async {
    final shift = selectedShift.value;
    if (shift == null || !canManage || shift.status != 'draft') return;
    if (workerCount < 1) {
      errorMessage.value = 'Support workers planned must be at least 1.';
      return;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      selectedShift.value = await _shiftsRepository.patchShift(
        shift.id,
        workerCount: workerCount,
      );
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      AppToast.error('Could not update', e.message);
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> openEditGroup() async {
    final shift = selectedShift.value;
    if (shift == null || shift.status != 'draft') return;
    // Board/list ShiftOut may only have participants_summary — refresh full
    // detail before Edit so time_based windows are not wiped on Save.
    await refreshSelectedShift(includeTravel: true);
    final refreshed = selectedShift.value;
    if (refreshed == null || refreshed.status != 'draft') return;
    final result = await AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffRosterCompose,
        query: {'id': refreshed.id},
      ),
      extra: RosterComposerArgs(
        shiftId: refreshed.id,
        shift: refreshed,
        jobId: refreshed.jobId,
        preset: ComposerPreset.group,
        focusSection: ComposerFocusSection.people,
      ),
    );
    if (result is ShiftOut) {
      selectedShift.value = result;
      allocationHistory.clear();
      await refreshSelectedShift(includeTravel: true);
    } else {
      await refreshSelectedShift(includeTravel: true);
    }
  }

  Future<void> openRemoveParticipant(ShiftParticipantOut participant) async {
    final shift = selectedShift.value;
    if (shift == null) return;
    // Soft cutover: people focus on composer for participant changes.
    final result = await AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffRosterCompose,
        query: {'id': shift.id, 'participantId': participant.id},
      ),
      extra: RosterComposerArgs(
        shiftId: shift.id,
        shift: shift,
        jobId: shift.jobId,
        participantId: participant.participantId,
        participantName: participant.participantName,
        preset: ComposerPreset.group,
        focusSection: ComposerFocusSection.people,
      ),
    );
    if (result is ShiftOut) {
      selectedShift.value = result;
      allocationHistory.clear();
    } else {
      await refreshSelectedShift();
    }
  }

  Future<void> openParticipantAttendance(ShiftParticipantOut participant) async {
    final shift = selectedShift.value;
    if (shift == null) return;
    final result = await AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffGroupShiftAttendance,
        query: {'id': shift.id, 'participantId': participant.id},
      ),
      extra: {'shift': shift, 'participant': participant},
    );
    if (result is ShiftOut) {
      selectedShift.value = result;
      allocationHistory.clear();
    } else {
      await refreshSelectedShift();
    }
  }

  Future<bool> confirmAssignAnyway() async {
    if (Get.testMode) return true;
    final result = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Assign anyway?'),
        content: const Text(
          'This support worker is marked Leave or Busy for this time. Assign anyway?',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Assign'),
          ),
        ],
      ),
    );
    return result == true;
  }

  String availabilityLabelForAssign({
    required String contractorId,
    required ShiftOut shift,
  }) {
    final day = DateTime(
      shift.scheduledStart.year,
      shift.scheduledStart.month,
      shift.scheduledStart.day,
    );
    return assignAvailabilityLabel(
      contractorId: contractorId,
      day: day,
      shiftStart: shift.scheduledStart,
      shiftEnd: shift.scheduledEnd,
      overlay: overlay.value ?? const RosterOverlayOut(contractors: []),
      shifts: shifts.toList(growable: false),
      visits: boardVisits.toList(growable: false),
      tenantTimezone: _effectiveTenantTimezone,
    );
  }

  Future<void> assignSelectedShift(
    String contractorId, {
    bool skipConfirm = false,
    String? overrideReason,
  }) async {
    final shift = selectedShift.value;
    if (shift == null) return;
    if (!skipConfirm) {
      final label = availabilityLabelForAssign(
        contractorId: contractorId,
        shift: shift,
      );
      if (label != 'Free' && !await confirmAssignAnyway()) return;
    }
    isSaving.value = true;
    errorMessage.value = null;
    credentialGateReasons.clear();
    saGateReasons.clear();
    saGateWarnings.clear();
    try {
      selectedShift.value = await _shiftsRepository.assignShift(
        shiftId: shift.id,
        contractorId: contractorId,
        overrideReason: overrideReason,
      );
      _applySaSoftWarnings(selectedShift.value);
      await load();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      if (e.isCredentialGateBlocked ||
          e.isAssignGateBlocked ||
          e.isEligibilityIncomplete) {
        credentialGateReasons.assignAll(e.eligibilityReasons);
        if (overrideReason == null || overrideReason.trim().isEmpty) {
          final reason = await promptCredentialGateOverride(
            reasons: e.eligibilityReasons,
            title: e.isAssignGateBlocked
                ? 'Care / compatibility block'
                : 'Credentials block assign',
          );
          if (reason != null && reason.trim().isNotEmpty) {
            await assignSelectedShift(
              contractorId,
              skipConfirm: true,
              overrideReason: reason.trim(),
            );
          }
        }
      } else if (e.isServiceAgreementMissing) {
        saGateReasons.assignAll(e.eligibilityReasons);
        if (overrideReason == null || overrideReason.trim().isEmpty) {
          final reason = await promptSaGateOverride(
            reasons: e.eligibilityReasons,
            actionLabel: 'Assign with override',
          );
          if (reason != null && reason.trim().isNotEmpty) {
            isSaving.value = false;
            await assignSelectedShift(
              contractorId,
              skipConfirm: true,
              overrideReason: reason.trim(),
            );
            return;
          }
        }
      }
    } finally {
      isSaving.value = false;
    }
  }

  /// Soft warn (G13): copy `sa_missing:*` codes from the shift response.
  void _applySaSoftWarnings(ShiftOut? shift) {
    saGateWarnings.assignAll(
      shift == null ? const <String>[] : filterSaMissingWarnings(shift.warnings),
    );
  }

  /// Client display name for [clientId] using the selected shift, if known.
  String? saParticipantName(String clientId) {
    final shift = selectedShift.value;
    if (shift == null) return null;
    if (shift.clientId == clientId) return shift.clientName;
    for (final p in shift.participants) {
      if (p.participantId == clientId) return p.participantName;
    }
    return null;
  }

  /// Hard-mode SA gate (G13) — audited override, mirrors credential gate UX.
  @visibleForTesting
  Future<String?> promptSaGateOverride({
    required List<String> reasons,
    String actionLabel = 'Continue with override',
  }) async {
    if (Get.testMode) return null;
    final controller = TextEditingController();
    final result = await Get.dialog<String>(
      AlertDialog(
        title: const Text(saGateOverrideTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (reasons.isNotEmpty)
                SaRosterWarningBanner(
                  warnings: reasons,
                  nameFor: saParticipantName,
                )
              else
                const Text(saMissingBannerBody),
              const SizedBox(height: 12),
              const Text(
                'To continue, enter an audited override reason '
                '(no silent bypass).',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Override reason',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                autofocus: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Get.back(result: text);
            },
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return result;
  }

  @visibleForTesting
  Future<String?> promptCredentialGateOverride({
    required List<String> reasons,
    String title = 'Credentials block assign',
  }) async {
    if (Get.testMode) return null;
    final controller = TextEditingController();
    final result = await Get.dialog<String>(
      AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EligibilityIncompletePanel(
                title: title,
                reasons: reasons,
              ),
              const SizedBox(height: 12),
              const Text(
                'To continue, enter an audited override reason '
                '(no silent bypass).',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Override reason',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                autofocus: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Get.back(result: text);
            },
            child: const Text('Assign with override'),
          ),
        ],
      ),
    );
    return result;
  }

  /// Budget hard-block override (C6) — distinct copy from credential gate.
  @visibleForTesting
  Future<String?> promptBudgetBurnOverride({
    required List<String> reasons,
  }) async {
    final custom = _promptBurnOverride;
    if (custom != null) return custom(reasons: reasons);
    if (Get.testMode) return null;
    final controller = TextEditingController();
    final result = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Plan budget hard block'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Publishing would exceed declared plan envelopes '
                '(ledger vs declared — not a live NDIA balance).',
              ),
              if (reasons.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final r in reasons)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $r', style: const TextStyle(fontSize: 13)),
                  ),
              ],
              const SizedBox(height: 12),
              const Text(
                'To continue, enter an audited override reason '
                '(no silent bypass).',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Override reason',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                autofocus: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Get.back(result: text);
            },
            child: const Text('Override & publish'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> cancelSelectedShift() async {
    final shift = selectedShift.value;
    if (shift == null) return;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      selectedShift.value = await _shiftsRepository.cancelShift(shift.id);
      await load();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  /// Staff release (unassign) — opens a hole and notifies eligible contractors.
  @visibleForTesting
  String? lastReleaseSnack;

  Future<bool> confirmRelease(String workerName) async {
    if (Get.testMode) return true;
    final result = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Release support worker?'),
        content: Text(
          'Release $workerName? Hole opens for claim and eligible support workers are notified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Release'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> releaseAssignment({
    required String shiftId,
    required String contractorId,
    String workerName = 'Support worker',
    bool skipConfirm = false,
  }) async {
    if (!canManage) return;
    if (!skipConfirm && !await confirmRelease(workerName)) return;
    isSaving.value = true;
    errorMessage.value = null;
    lastReleaseSnack = null;
    try {
      final updated = await _shiftsRepository.unassignShift(
        shiftId,
        contractorId,
      );
      if (selectedShift.value?.id == shiftId) {
        selectedShift.value = updated;
      }
      await load();
      lastReleaseSnack = 'Hole opened — eligible support workers notified.';
      if (!Get.testMode) {
        AppToast.success('Released', lastReleaseSnack!);
      }
    } on AppFailure catch (e) {
      final msg =
          e.code == 'invalid_visit_status'
              ? 'Already checked in — cancel the shift first.'
              : e.message;
      errorMessage.value = msg;
      lastReleaseSnack = msg;
      if (!Get.testMode) {
        AppToast.error('Could not release', msg);
      }
    } finally {
      isSaving.value = false;
    }
  }

  /// Last successful copy args (tests / callers that open composer after dialog).
  RosterComposerArgs? lastCopyComposerArgs;

  /// Copy occurrence via `POST …/copy` → [ComposerShiftOut] args for composer.
  ///
  /// Does **not** reload the board or hydrate again — callers open the composer
  /// with [lastCopyComposerArgs] / the returned value (single RTT).
  Future<RosterComposerArgs?> copyTile({
    required ShiftOut source,
    required DateTime start,
    required DateTime end,
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    errorMessage.value = null;
    lastCopyComposerArgs = null;
    try {
      final composer = await _shiftsRepository.copyShift(
        source.id,
        ShiftCopyRequest(
          scheduledStart: start.toUtc(),
          scheduledEnd: end.toUtc(),
        ),
      );
      final activeCount =
          composer.shift.participants
              .where((p) => p.status == 'active')
              .length;
      final args = RosterComposerArgs(
        shiftId: composer.shift.id,
        shift: composer.shift,
        composerSeed: composer,
        jobId: composer.shift.jobId,
        clientId: composer.shift.clientId,
        preset:
            activeCount > 1
                ? ComposerPreset.group
                : ComposerPreset.oneSession,
      );
      lastCopyComposerArgs = args;
      return args;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> cancelThisOccurrence(String shiftId) async {
    if (!canManage) return;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      await _shiftsRepository.cancelShift(shiftId);
      await load();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  /// Split recurrence from this occurrence onward (this and future).
  Future<void> editThisAndFuture({
    required ShiftOut tile,
    required List<TimeWindow> windows,
    List<String> contractorIds = const [],
  }) async {
    if (!canManage) return;
    final ruleId = tile.recurrenceRuleId;
    if (ruleId == null || ruleId.isEmpty) {
      errorMessage.value = 'This shift is not part of a pattern.';
      return;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final civil = tenantCivilFromUtc(
        tile.scheduledStart.toUtc(),
        _effectiveTenantTimezone,
      );
      final fromDate = DateTime(civil.year, civil.month, civil.day);
      final horizon = tenantHorizonWindowFromCivilDate(
        fromDate,
        _effectiveTenantTimezone,
      );
      await _jobsRepository.splitRecurrenceFrom(
        jobId: tile.jobId,
        ruleId: ruleId,
        body: SplitRecurrenceRequest(
          fromDate: fromDate,
          timeWindows: windows,
          contractorIds: contractorIds,
          requiredSlots: tile.requiredSlots,
          horizonFrom: horizon.from,
          horizonTo: horizon.to,
        ),
      );
      await load();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> createShift({
    required String jobId,
    required DateTime start,
    required DateTime end,
    required int requiredSlots,
    bool publish = false,
  }) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      await _shiftsRepository.createShift(
        ShiftCreateRequest(
          jobId: jobId,
          scheduledStart: start,
          scheduledEnd: end,
          requiredSlots: requiredSlots,
          status: publish ? 'published' : 'draft',
        ),
      );
      // Refresh roster after the dialog closes so a slow list fetch cannot block UI.
      load();
      return true;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Client-first booking: ensure the client's ongoing support exists, then
  /// create a shift against it. The user never picks a "job" (D9). Errors from
  /// ensure (e.g. `site_or_branch_required`, D10) surface via [errorMessage].
  Future<bool> bookOneForClient({
    required String clientId,
    required DateTime start,
    required DateTime end,
    int requiredSlots = 1,
    bool publish = true,
  }) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final support = await _jobsRepository.ensureOngoingSupport(clientId);
      await _shiftsRepository.createShift(
        ShiftCreateRequest(
          jobId: support.id,
          scheduledStart: start,
          scheduledEnd: end,
          requiredSlots: requiredSlots,
          status: publish ? 'published' : 'draft',
        ),
      );
      // Refresh roster after the dialog closes so a slow list fetch cannot block UI.
      load();
      return true;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> openAssignmentVisit(String visitId) async {
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final visit = await _repository.getVisit(visitId);
      await openDetail(visit);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> openDetail(VisitOut visit) async {
    selected.value = visit;
    _syncSupportItemEditors(visit);
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffVisitDetail,
        query: {'id': visit.id},
      ),
      extra: visit,
    );
    await refreshSelected();
  }

  String? _clientIdForVisit(VisitOut visit) {
    for (final job in jobs) {
      if (job.id == visit.jobId) return job.clientId;
    }
    for (final shift in shifts) {
      if (shift.jobId == visit.jobId && shift.clientId != null) {
        return shift.clientId;
      }
    }
    return null;
  }

  Future<void> _loadParticipantNdis(VisitOut visit) async {
    final clientId = _clientIdForVisit(visit);
    if (clientId == null || clientId.isEmpty) {
      participantNdisNumber.value = null;
      return;
    }
    isLoadingParticipantNdis.value = true;
    try {
      final bundle = await _clientsRepository.getClientProfile(clientId);
      participantNdisNumber.value = ndisFromFacts(bundle.facts);
    } catch (_) {
      participantNdisNumber.value = null;
    } finally {
      isLoadingParticipantNdis.value = false;
    }
  }

  Future<void> refreshSelected() async {
    // URL id wins over a stale in-memory selection (SPA reuse / deep link).
    final id =
        routeParam('id') ??
        selected.value?.id ??
        (routeArguments() is VisitOut
            ? (routeArguments() as VisitOut).id
            : null);
    if (id == null) return;
    isRefreshing.value = true;
    try {
      final visit = await _repository.getVisit(id);
      selected.value = visit;
      _syncSupportItemEditors(visit);
      await _loadParticipantNdis(visit);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isRefreshing.value = false;
    }
  }

  void hydrateFromArgs() {
    final routeId = routeParam('id');
    final arg = routeArguments();
    if (arg is VisitOut) {
      // Ignore stale extras when the URL points at a different visit.
      if (routeId != null && routeId != arg.id) return;
      selected.value = arg;
      _syncSupportItemEditors(arg);
      _loadParticipantNdis(arg);
      return;
    }
    if (arg is Map && arg['visit'] is VisitOut) {
      final visit = arg['visit'] as VisitOut;
      if (routeId != null && routeId != visit.id) return;
      selected.value = visit;
      _syncSupportItemEditors(visit);
      _loadParticipantNdis(visit);
      return;
    }
    // Id-only refresh: [refreshSelected] loads via routeParam('id').
  }

  void setVisitSupportItemDraft({
    required String? supportItemCode,
    required String? supportItemName,
  }) {
    if (!canEditVisitSupportItem) return;
    editingVisitSupportItemCode.value = supportItemCode;
    editingVisitSupportItemName.value = supportItemName;
  }

  Future<void> saveVisitSupportItem() async {
    await updateVisitSupportItem(
      supportItemCode: editingVisitSupportItemCode.value,
      supportItemName: editingVisitSupportItemName.value,
    );
  }

  Future<void> updateVisitSupportItem({
    required String? supportItemCode,
    required String? supportItemName,
  }) async {
    final visit = selected.value;
    if (visit == null || !canEditVisitSupportItem) return;
    if (supportItemCode == visit.supportItemCode &&
        supportItemName == visit.supportItemName) {
      return;
    }
    final previousCode = visit.supportItemCode;
    final previousName = visit.supportItemName;
    editingVisitSupportItemCode.value = supportItemCode;
    editingVisitSupportItemName.value = supportItemName;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final updated = await _repository.patchVisitSupportItem(
        visit.id,
        SupportItemPatch(
          supportItemCode: supportItemCode,
          supportItemName: supportItemName,
        ),
      );
      selected.value = updated;
      _syncVisitSupportItemEditor(updated);
    } on AppFailure catch (e) {
      editingVisitSupportItemCode.value = previousCode;
      editingVisitSupportItemName.value = previousName;
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> updateVisitPriceTier(String? priceTierOverride) async {
    final visit = selected.value;
    if (visit == null || !canEditVisitPriceTier) return;
    if (priceTierOverride == visit.priceTierOverride) return;

    final previous = editingPriceTierOverride.value;
    editingPriceTierOverride.value = priceTierOverride;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final updated = await _repository.patchVisitPriceTier(
        visit.id,
        VisitPriceTierPatch(priceTierOverride: priceTierOverride),
      );
      selected.value = updated;
      _syncPriceTierEditor(updated);
    } on AppFailure catch (e) {
      editingPriceTierOverride.value = previous;
      errorMessage.value = e.message;
      if (e.code == 'visit_already_exported') {
        priceTierEditBlocked.value = true;
      }
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> updateVisitTaskBillableMinutes({
    required VisitTaskOut task,
    required String rawMinutes,
  }) async {
    final visit = selected.value;
    if (visit == null || !canEditVisitTaskBilling) return;

    final code = taskSupportPickerCode(task) ?? task.supportItemCode;
    if (code == null || code.trim().isEmpty) return;

    final trimmed = rawMinutes.trim();
    if (trimmed.isEmpty) {
      errorMessage.value = 'Enter billable minutes (0–1440).';
      return;
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 0 || parsed > maxTaskBillableMinutes) {
      errorMessage.value =
          'Billable minutes must be a whole number from 0 to 1440.';
      return;
    }
    if (parsed == task.billableMinutes) return;

    final previous = editingTaskBillableMinutes[task.id];
    editingTaskBillableMinutes[task.id] = parsed;
    editingTaskBillableMinutes.refresh();
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final updatedTask = await _repository.patchVisitTaskBilling(
        visitId: visit.id,
        taskId: task.id,
        body: VisitTaskBillingPatch(billableMinutes: parsed),
      );
      selected.value = _replaceTaskInVisit(visit, updatedTask);
      editingTaskBillableMinutes[task.id] = updatedTask.billableMinutes;
      editingTaskBillableMinutes.refresh();
    } on AppFailure catch (e) {
      editingTaskBillableMinutes[task.id] = previous;
      editingTaskBillableMinutes.refresh();
      errorMessage.value = e.message;
      if (e.code == 'visit_already_exported') {
        priceTierEditBlocked.value = true;
      }
    } finally {
      isSaving.value = false;
    }
  }

  int? taskBillableMinutesDisplay(VisitTaskOut task) =>
      editingTaskBillableMinutes[task.id] ?? task.billableMinutes;

  Future<void> updateVisitTaskSupportItem({
    required VisitTaskOut task,
    required String? supportItemCode,
    required String? supportItemName,
  }) async {
    final visit = selected.value;
    if (visit == null || !canEditVisitSupportItem) return;

    final clearing = supportItemCode == null && supportItemName == null;
    final code =
        clearing
            ? null
            : _pairedSupportItemCode(supportItemCode, supportItemName);

    // Incomplete pair (code without name) — ignore until catalogue row is picked.
    if (!clearing && code == null) return;

    // Code already on the task: still bind the catalogue name so the picker can
    // show the selected tile (VisitTaskOut only stores the code).
    if (!clearing && code == task.supportItemCode) {
      editingTaskSupportCodes[task.id] = code;
      editingTaskSupportNames[task.id] = supportItemName?.trim();
      editingTaskSupportCodes.refresh();
      editingTaskSupportNames.refresh();
      return;
    }

    final previousCode = editingTaskSupportCodes[task.id];
    final previousName = editingTaskSupportNames[task.id];
    editingTaskSupportCodes[task.id] = code;
    if (clearing) {
      editingTaskSupportNames.remove(task.id);
    } else {
      editingTaskSupportNames[task.id] = supportItemName?.trim();
    }
    editingTaskSupportCodes.refresh();
    editingTaskSupportNames.refresh();
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final updatedTask = await _repository.patchVisitTaskSupportItem(
        visitId: visit.id,
        taskId: task.id,
        body: VisitTaskSupportItemPatch(supportItemCode: code),
      );
      selected.value = _replaceTaskInVisit(visit, updatedTask);
      editingTaskSupportCodes[task.id] = updatedTask.supportItemCode;
      editingTaskBillableMinutes[task.id] = updatedTask.billableMinutes;
      if (updatedTask.supportItemCode == null) {
        editingTaskSupportNames.remove(task.id);
        editingTaskBillableMinutes.remove(task.id);
      } else if (supportItemName != null && supportItemName.trim().isNotEmpty) {
        editingTaskSupportNames[task.id] = supportItemName.trim();
      }
      editingTaskSupportCodes.refresh();
      editingTaskSupportNames.refresh();
      editingTaskBillableMinutes.refresh();
    } on AppFailure catch (e) {
      editingTaskSupportCodes[task.id] = previousCode;
      if (previousName == null) {
        editingTaskSupportNames.remove(task.id);
      } else {
        editingTaskSupportNames[task.id] = previousName;
      }
      editingTaskSupportCodes.refresh();
      editingTaskSupportNames.refresh();
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  String? taskSupportPickerCode(VisitTaskOut task) =>
      editingTaskSupportCodes[task.id] ?? task.supportItemCode;

  String? taskSupportPickerName(VisitTaskOut task) =>
      editingTaskSupportNames[task.id];

  void _syncSupportItemEditors(VisitOut visit) {
    _syncVisitSupportItemEditor(visit);
    _syncTaskSupportEditors(visit);
    _syncPriceTierEditor(visit);
    _syncTaskBillableEditors(visit);
  }

  void _syncTaskBillableEditors(VisitOut visit) {
    editingTaskBillableMinutes.clear();
    for (final task in visit.tasks) {
      editingTaskBillableMinutes[task.id] = task.billableMinutes;
    }
    editingTaskBillableMinutes.refresh();
  }

  void _syncPriceTierEditor(VisitOut visit) {
    editingPriceTierOverride.value = visit.priceTierOverride;
  }

  void _syncVisitSupportItemEditor(VisitOut visit) {
    editingVisitSupportItemCode.value = visit.supportItemCode;
    editingVisitSupportItemName.value = visit.supportItemName;
  }

  void _syncTaskSupportEditors(VisitOut visit) {
    final preservedNames = Map<String, String?>.from(editingTaskSupportNames);
    editingTaskSupportCodes.clear();
    editingTaskSupportNames.clear();
    for (final task in visit.tasks) {
      editingTaskSupportCodes[task.id] = task.supportItemCode;
      final name = preservedNames[task.id];
      if (name != null && task.supportItemCode != null) {
        editingTaskSupportNames[task.id] = name;
      }
    }
    editingTaskSupportCodes.refresh();
    editingTaskSupportNames.refresh();
  }

  VisitOut _replaceTaskInVisit(VisitOut visit, VisitTaskOut task) {
    return visit.copyWith(
      tasks: [
        for (final existing in visit.tasks)
          if (existing.id == task.id) task else existing,
      ],
    );
  }

  String? _pairedSupportItemCode(String? code, String? name) {
    final c = code?.trim();
    final n = name?.trim();
    if (c == null || c.isEmpty || n == null || n.isEmpty) return null;
    return c;
  }

  Future<void> cancelSelected() async {
    final visit = selected.value;
    if (visit == null) return;

    final claimEligible = false.obs;
    final payEligible = false.obs;
    final redeploy = 'skip'.obs;
    final reason = 'other'.obs;

    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Cancel visit'),
        content: Obx(
          () => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: reason.value,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: const [
                    DropdownMenuItem(
                      value: 'participant',
                      child: Text('Participant'),
                    ),
                    DropdownMenuItem(
                      value: 'provider',
                      child: Text('Provider'),
                    ),
                    DropdownMenuItem(
                      value: 'worker_no_show',
                      child: Text('Support worker no-show'),
                    ),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                  ],
                  onChanged: (v) {
                    if (v != null) reason.value = v;
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: redeploy.value,
                  decoration: const InputDecoration(labelText: 'Redeploy'),
                  items: const [
                    DropdownMenuItem(
                      value: 'keep_open',
                      child: Text('Keep slot open'),
                    ),
                    DropdownMenuItem(
                      value: 'cancel_shift',
                      child: Text('Cancel whole shift'),
                    ),
                    DropdownMenuItem(value: 'skip', child: Text('Skip')),
                  ],
                  onChanged: (v) {
                    if (v != null) redeploy.value = v;
                  },
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Claim eligible (NDIS)'),
                  value: claimEligible.value,
                  onChanged: (v) => claimEligible.value = v ?? false,
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pay eligible (SCHADS / make-up)'),
                  subtitle: const Text(
                    'Tracks pay reminder until award engine (C2)',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: payEligible.value,
                  onChanged: (v) => payEligible.value = v ?? false,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Back'),
          ),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Cancel visit'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    isSaving.value = true;
    errorMessage.value = null;
    try {
      await _repository.cancel(
        visit.id,
        body: {
          'reason': reason.value,
          'redeploy': redeploy.value,
          'claim_eligible': claimEligible.value,
          'pay_eligible': payEligible.value,
        },
      );
      await refreshSelected();
      if (!Get.testMode) {
        AppToast.success(
          'Visit cancelled',
          'Tracked on cancellations queue for redeploy / pay / claim.',
        );
      }
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> recordVisit({
    required DateTime clockInAt,
    required DateTime clockOutAt,
    required String reason,
  }) async {
    final visit = selected.value;
    if (visit == null || !canRecordVisit) return false;
    // Dialog owns its own loading state; leave detail isSaving alone so
    // Reschedule/Cancel behind the sheet stay idle.
    errorMessage.value = null;
    try {
      await _repository.recordVisit(
        AdminRecordVisitRequest(
          visitId: visit.id,
          clockInAt: clockInAt,
          clockOutAt: clockOutAt,
          reason: reason,
        ),
      );
      await refreshSelected();
      return true;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return false;
    }
  }

  Future<void> rescheduleSelected({
    required DateTime start,
    required DateTime end,
  }) async {
    final visit = selected.value;
    if (visit == null) return;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      selected.value = await _repository.reschedule(
        id: visit.id,
        scheduledStart: start,
        scheduledEnd: end,
      );
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }
}
