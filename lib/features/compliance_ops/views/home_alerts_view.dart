import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/routes/middlewares/auth_route_utils.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../clients/data/models/participant_file_models.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../engagements/data/models/engagement_models.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../../jobs/data/repositories/jobs_repository.dart';
import '../../subscription/billing_gate.dart';
import '../../billing/data/models/billing_models.dart';
import '../../billing/data/repositories/billing_repository.dart';
import '../../visits/data/models/visit_models.dart';
import '../../visits/data/repositories/visits_repository.dart';
import '../../credentials/data/models/credential_models.dart';
import '../../credentials/data/repositories/credentials_repository.dart';
import '../../credentials/utils/credential_expiry.dart';
import '../../payroll/data/repositories/payroll_repository.dart';
import '../../pilot_onboarding/data/models/pilot_onboarding_models.dart';
import '../../pilot_onboarding/data/repositories/pilot_onboarding_repository.dart';
import '../../quality/data/models/audit_countdown_models.dart';
import '../../quality/widgets/worker_emergency_plan_banner.dart';
import '../../quality/widgets/worker_policy_ack_banner.dart';
import '../controllers/notifications_feed_controller.dart';
import '../data/models/compliance_ops_models.dart';
import '../data/models/contractor_home_stats.dart';
import '../data/models/staff_home_stats.dart';
import '../data/repositories/compliance_ops_repository.dart';
import '../widgets/notification_bell_button.dart';

/// Staff dashboard / contractor home (alerts live in the AppBar bell).
class HomeAlertsController extends GetxController {
  HomeAlertsController({
    required ComplianceOpsRepository repository,
    required SessionService session,
    required PayrollRepository payrollRepository,
    ClientsRepository? clientsRepository,
    EngagementsRepository? engagementsRepository,
    JobsRepository? jobsRepository,
    VisitsRepository? visitsRepository,
    CredentialsRepository? credentialsRepository,
    BillingRepository? billingRepository,
    NotificationsFeedController? notificationsFeed,
    PilotOnboardingRepository? pilotOnboarding,
    void Function(String title, String message)? showSnack,
  }) : _repository = repository,
       _session = session,
       _payrollRepository = payrollRepository,
       _clientsRepository = clientsRepository,
       _engagementsRepository = engagementsRepository,
       _jobsRepository = jobsRepository,
       _visitsRepository = visitsRepository,
       _credentialsRepository = credentialsRepository,
       _billingRepository = billingRepository,
       _notificationsFeed = notificationsFeed,
       _pilotOnboarding = pilotOnboarding,
       _showSnack = showSnack ?? _defaultSnack;

  final ComplianceOpsRepository _repository;
  final SessionService _session;
  final PayrollRepository _payrollRepository;
  final ClientsRepository? _clientsRepository;
  final EngagementsRepository? _engagementsRepository;
  final JobsRepository? _jobsRepository;
  final VisitsRepository? _visitsRepository;
  final CredentialsRepository? _credentialsRepository;
  final BillingRepository? _billingRepository;
  final NotificationsFeedController? _notificationsFeed;
  final PilotOnboardingRepository? _pilotOnboarding;
  final void Function(String title, String message) _showSnack;

  static void _defaultSnack(String title, String message) {
    AppToast.success(title, message);
  }

  final isLoading = false.obs;
  final isLoadingStats = false.obs;
  final errorMessage = RxnString();
  final subscription = Rxn<SubscriptionStatusOut>();
  final pendingSharingRequests = <SharingAccessRequestOut>[].obs;
  final approvingRequestId = RxnString();
  final stats = Rxn<StaffHomeStats>();
  final contractorStats = Rxn<ContractorHomeStats>();
  final burnAlerts = <BurnEnvelopeAlertOut>[].obs;
  final staffProviderAbn = RxnString();
  bool _staffTenantLoaded = false;
  final pilotOnboarding = Rxn<PilotOnboardingOut>();
  final dismissingPilotOnboarding = false.obs;
  final expiryDigest = Rxn<EmployerExpiryDigestOut>();
  final auditCountdown = Rxn<AuditCountdownOut>();
  final auditCountdownDismissed = false.obs;

  /// FE-4.4 — participant file review-due / consent-expiry digest (staff).
  final participantDocDigest = <DocumentExpiryDigestItem>[].obs;

  bool get showParticipantDocDigest =>
      isStaff && canReadClients && participantDocDigest.isNotEmpty;
  int get participantDocOverdueCount =>
      participantDocDigest.where((i) => i.isOverdue).length;

  bool get hasBurnAlerts => burnAlerts.isNotEmpty;
  int get burnAlertCount => burnAlerts.length;
  int get hardBurnCount => burnAlerts.where((a) => a.isHard).length;
  bool get showPilotOnboardingCard =>
      isStaff && (pilotOnboarding.value?.shouldShowCard ?? false);
  bool get showStaffExpiryStrip =>
      isStaff && (expiryDigest.value?.hasExpiring ?? false);
  bool get showContractorExpiryStrip =>
      isContractor &&
      (contractorStats.value?.credentialsExpiringSoon ?? 0) > 0;

  bool get isStaff => _session.isStaff;
  bool get isContractor => _session.isContractor;
  bool get shouldShowDocsBanner => !isStaff && _session.needsDocsAttention;
  bool get shouldShowAwaitingApprovalBanner =>
      !isStaff && _session.needsApprovalWait;
  bool get shouldShowProfileBanner =>
      !isStaff && _session.needsProfileCompletion.value;
  bool get shouldShowLegalBanner =>
      !isStaff && _session.needsPlatformCompliance.value;
  bool get shouldShowProviderAbnBanner =>
      isStaff &&
      _staffTenantLoaded &&
      (staffProviderAbn.value == null || staffProviderAbn.value!.trim().isEmpty);
  bool get canViewBilling =>
      isStaff &&
      (_session.hasPermission(AppPermissions.subscriptionView) ||
          _session.hasPermission(AppPermissions.billingView) ||
          _session.hasPermission(AppPermissions.tenantsManage));

  bool get canReadPilotOnboarding =>
      isStaff && _session.hasPermission(AppPermissions.tenantsRead);

  bool get canReadExpiryDigest =>
      isStaff &&
      (_session.hasPermission(AppPermissions.credentialsRead) ||
          _session.hasPermission(AppPermissions.credentialsManage) ||
          _session.hasPermission(AppPermissions.credentialsReview));

  bool get canReadAuditCountdown =>
      isStaff &&
      (_session.hasPermission(AppPermissions.tenantsRead) ||
          _session.hasPermission(AppPermissions.tenantsManage) ||
          _session.hasPermission(AppPermissions.auditDomainView));

  bool get showAuditCountdownBanner =>
      canReadAuditCountdown &&
      !auditCountdownDismissed.value &&
      (auditCountdown.value?.shouldShowBanner ?? false);

  bool get canInviteWorkers =>
      _session.hasPermission(AppPermissions.contractorsInvite) ||
      _session.hasPermission(AppPermissions.contractorsManage);

  bool get canReadClients =>
      _session.hasPermission(AppPermissions.clientsRead) ||
      _session.hasPermission(AppPermissions.clientsManage);
  bool get canReadContractors =>
      _session.hasPermission(AppPermissions.contractorsRead) ||
      _session.hasPermission(AppPermissions.contractorsManage);
  bool get canReadJobs =>
      _session.hasPermission(AppPermissions.jobsRead) ||
      _session.hasPermission(AppPermissions.jobsManage);
  bool get canReadVisits =>
      _session.hasPermission(AppPermissions.visitsRead) ||
      _session.hasPermission(AppPermissions.visitsManage) ||
      _session.hasPermission(AppPermissions.jobsManage);

  bool get showDashboard => isStaff;

  static const _cacheTtl = Duration(seconds: 45);
  DateTime? _lastLoadedAt;
  Future<void>? _loadInFlight;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Shell tab re-enter (Home ← Settings): force refresh so ABN banner clears.
  void onScreenReenter() {
    // ignore: discarded_futures
    load(force: true);
  }

  bool get _isFresh =>
      _lastLoadedAt != null &&
      DateTime.now().difference(_lastLoadedAt!) < _cacheTtl;

  Future<void> load({bool force = false}) async {
    if (_loadInFlight != null) return _loadInFlight!;
    if (!force && _isFresh) return;

    final future = _loadBody(force: force);
    _loadInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_loadInFlight, future)) {
        _loadInFlight = null;
      }
    }
  }

  Future<void> _loadBody({required bool force}) async {
    isLoading.value = true;
    errorMessage.value = null;

    final feed =
        _notificationsFeed ??
        (Get.isRegistered<NotificationsFeedController>()
            ? Get.find<NotificationsFeedController>()
            : null);
    final notificationsFuture = feed?.load(force: force);

    if (isContractor) {
      try {
        final pending = await _repository.listSharingAccessRequests(
          status: 'pending',
        );
        pendingSharingRequests.assignAll(pending);
      } on AppFailure catch (_) {
        // Non-blocking: home still useful without share banners.
      }
    } else {
      pendingSharingRequests.clear();
    }
    if (isStaff) {
      final tid = _session.tenantId.value;
      if (tid != null) {
        try {
          final t = await _payrollRepository.getTenant(tid);
          staffProviderAbn.value = t.providerAbn;
          _staffTenantLoaded = true;
        } on AppFailure {
          _staffTenantLoaded = false; // hide banner on transient errors
        }
      }
    }
    if (canViewBilling) {
      try {
        subscription.value = await _repository.getSubscription();
      } on AppFailure catch (_) {}
      await _loadBurnAlerts();
    } else {
      burnAlerts.clear();
    }

    await _loadPilotOnboarding();
    await _loadExpiryDigest();
    await _loadParticipantDocDigest();
    await _loadAuditCountdown();

    await notificationsFuture;

    isLoading.value = false;

    if (showDashboard) {
      await loadStats();
    } else {
      stats.value = null;
    }
    if (isContractor) {
      await _loadContractorStats();
    } else {
      contractorStats.value = null;
    }
    _lastLoadedAt = DateTime.now();
  }

  Future<void> loadStats() async {
    if (!showDashboard) return;
    isLoadingStats.value = true;

    final clientsFuture = _loadClientCounts();
    final contractorsFuture = _loadContractorCounts();
    final jobsFuture = _loadJobCounts();
    final visitsFuture = _loadVisitCounts();

    final clients = await clientsFuture;
    final contractors = await contractorsFuture;
    final jobs = await jobsFuture;
    final visits = await visitsFuture;

    stats.value = StaffHomeStats(
      clientsTotal: clients.$1,
      clientsActive: clients.$2,
      contractorsTotal: contractors.$1,
      contractorsActive: contractors.$2,
      contractorsInvited: contractors.$3,
      contractorsPendingDocs: contractors.$4,
      jobsTotal: jobs.$1,
      jobsOpen: jobs.$2,
      visitsToday: visits.$1,
      visitsScheduledToday: visits.$2,
      visitsCompletedToday: visits.$3,
      visitsThisWeek: visits.$4,
    );
    isLoadingStats.value = false;
  }

  Future<void> _loadContractorStats() async {
    isLoadingStats.value = true;
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // ── visits: upcoming 14 days ───────────────────────────────────────────
      List<VisitOut> upcoming = [];
      List<VisitOut> pastVisits = [];
      final visitsRepo = _visitsRepository;
      if (visitsRepo != null) {
        try {
          upcoming = await visitsRepo.listVisits(
            from: today.toUtc(),
            to: today.add(const Duration(days: 14)).toUtc(),
          );
        } on AppFailure catch (e) {
          if (!_isTenantMissingError(e)) rethrow;
        }
        try {
          pastVisits = await visitsRepo.listVisits(
            from: today.subtract(const Duration(days: 180)).toUtc(),
            to: today.toUtc(),
            status: 'completed',
          );
        } on AppFailure catch (e) {
          if (!_isTenantMissingError(e)) rethrow;
        }
      }

      final todayEnd = today.add(const Duration(days: 1));
      final visitsToday =
          upcoming.where((v) {
            final s = v.scheduledStart.toLocal();
            return !v.isCancelled && !s.isBefore(today) && s.isBefore(todayEnd);
          }).length;
      final visitsUpcoming = upcoming.where((v) => !v.isCancelled).length;
      final allCompleted = [
        ...upcoming,
        ...pastVisits,
      ].where((v) => v.isCompleted).toList(growable: false);
      final visitsPaid =
          allCompleted.where((v) => v.paymentStatus == 'paid').length;
      final visitsUnpaid =
          allCompleted.where((v) => v.paymentStatus != 'paid').length;

      // ── engagements ───────────────────────────────────────────────────────
      List<EngagementOut> engagements = [];
      final engRepo = _engagementsRepository;
      if (engRepo != null) {
        try {
          engagements = await engRepo.listMyEngagements();
        } on AppFailure catch (_) {}
      }
      final engActive = engagements.where((e) => e.isActive).length;

      // ── credentials ───────────────────────────────────────────────────────
      List<CredentialOut> credentials = [];
      final credRepo = _credentialsRepository;
      if (credRepo != null) {
        try {
          credentials = await credRepo.listMine();
        } on AppFailure catch (_) {}
      }
      final credApproved =
          credentials.where((c) => c.status == 'approved').length;
      final credMissing =
          credentials.where((c) => c.evidencePresence == 'absent').length;
      final credPending =
          credentials.where((c) => c.status == 'pending_review').length;
      final credExpiring =
          credentials
              .where(
                (c) =>
                    c.status == 'active' ||
                    c.status == 'approved' ||
                    c.status == 'pending_review',
              )
              .where((c) => isCredentialExpiringSoon(c.expiresOn))
              .length;

      contractorStats.value = ContractorHomeStats(
        visitsUpcoming: visitsUpcoming,
        visitsToday: visitsToday,
        visitsCompletedTotal: allCompleted.length,
        visitsPaidTotal: visitsPaid,
        visitsUnpaidCompleted: visitsUnpaid,
        engagementsActive: engActive,
        engagementsTotal: engagements.length,
        credentialsTotal: credentials.length,
        credentialsApproved: credApproved,
        credentialsMissingEvidence: credMissing,
        credentialsPendingReview: credPending,
        credentialsExpiringSoon: credExpiring,
      );
    } on AppFailure catch (e) {
      if (!_isTenantMissingError(e)) {
        errorMessage.value = e.message;
      }
      contractorStats.value = ContractorHomeStats.empty;
    } catch (_) {
      contractorStats.value = ContractorHomeStats.empty;
    } finally {
      isLoadingStats.value = false;
    }
  }

  Future<(int, int)> _loadClientCounts() async {
    final repo = _clientsRepository;
    if (!canReadClients || repo == null) return (0, 0);
    try {
      final clients = await repo.listClients();
      return (
        clients.length,
        clients.where((c) => c.status == 'active').length,
      );
    } on AppFailure catch (_) {
      return (0, 0);
    }
  }

  Future<void> _loadPilotOnboarding() async {
    final repo = _pilotOnboarding;
    if (!canReadPilotOnboarding || repo == null) {
      pilotOnboarding.value = null;
      return;
    }
    try {
      pilotOnboarding.value = await repo.getStatus();
    } on AppFailure {
      // Non-blocking: home still useful without checklist.
      pilotOnboarding.value = null;
    }
  }

  Future<void> _loadExpiryDigest() async {
    final repo = _credentialsRepository;
    if (!canReadExpiryDigest || repo == null) {
      expiryDigest.value = null;
      return;
    }
    try {
      expiryDigest.value = await repo.getEmployerExpiryDigest();
    } on AppFailure {
      expiryDigest.value = null;
    }
  }

  Future<void> _loadParticipantDocDigest() async {
    final repo = _clientsRepository;
    if (!isStaff || !canReadClients || repo == null) {
      participantDocDigest.clear();
      return;
    }
    try {
      final items = await repo.listDocumentExpiryDigest(withinDays: 90);
      // Overdue first, then soonest due.
      final sorted = [...items]..sort(
        (a, b) => (a.effectiveDays ?? 1 << 30).compareTo(
          b.effectiveDays ?? 1 << 30,
        ),
      );
      participantDocDigest.assignAll(sorted);
    } on AppFailure {
      participantDocDigest.clear();
    } catch (_) {
      // Non-blocking: home still useful without the participant-file strip.
      participantDocDigest.clear();
    }
  }

  void openParticipantFromDigest(DocumentExpiryDigestItem item) {
    if (item.clientId.isEmpty) return;
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffClientDetail,
        query: {'id': item.clientId},
      ),
    );
  }

  Future<void> _loadAuditCountdown() async {
    if (!canReadAuditCountdown) {
      auditCountdown.value = null;
      return;
    }
    try {
      auditCountdown.value = await _payrollRepository.getAuditCountdown();
    } on AppFailure {
      auditCountdown.value = null;
    }
  }

  void dismissAuditCountdownBanner() {
    auditCountdownDismissed.value = true;
  }

  void openEvidencePacks() {
    AppNavigator.go(AppRoutes.staffComplianceEvidencePacks);
  }

  void openScreeningRegister() {
    AppNavigator.push(AppRoutes.staffWorkforceScreeningRegister);
  }

  void openAuditDatesSettings() {
    AppNavigator.push(AppRoutes.staffSettings);
  }

  void openStaffExpiryDigest() {
    AppNavigator.go(
      AppNavigator.location(
        AppRoutes.staffWorkforce,
        query: const {'filter': 'expiring'},
      ),
    );
  }

  void openContractorExpiringCredentials() {
    AppNavigator.go(AppRoutes.contractorCredentials);
  }

  Future<void> dismissPilotOnboarding() async {
    final repo = _pilotOnboarding;
    if (repo == null || dismissingPilotOnboarding.value) return;
    dismissingPilotOnboarding.value = true;
    try {
      pilotOnboarding.value = await repo.dismiss();
    } on AppFailure catch (e) {
      AppToast.error('Checklist', e.message);
    } finally {
      dismissingPilotOnboarding.value = false;
    }
  }

  void openPilotInviteWorkers() {
    if (canInviteWorkers) {
      AppNavigator.push(AppRoutes.staffWorkforceInvite);
    } else {
      AppNavigator.go(AppRoutes.staffWorkforce);
    }
  }

  void openPilotAddParticipants() {
    AppNavigator.go(AppRoutes.staffClients);
  }

  void openPilotPublishRoster() {
    AppNavigator.go(AppRoutes.staffVisits);
  }

  Future<void> _loadBurnAlerts() async {
    final repo = _billingRepository;
    if (repo == null || !_session.canViewBilling) {
      burnAlerts.clear();
      return;
    }
    try {
      burnAlerts.assignAll(await repo.listBudgetAlerts());
    } on AppFailure {
      // Non-blocking: home still useful without burn strip.
    }
  }

  void openBurnAlerts() {
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffBillingExports,
        query: {'tab': 'burn'},
      ),
      extra: {'tab': 'burn'},
    );
  }

  Future<(int, int, int, int)> _loadContractorCounts() async {
    final repo = _engagementsRepository;
    if (!canReadContractors || repo == null) {
      return (0, 0, 0, 0);
    }
    try {
      final engagements = await repo.listTenantEngagements();
      return (
        engagements.length,
        engagements.where((e) => e.isActive).length,
        engagements.where((e) => e.isInvited).length,
        engagements.where((e) => e.isPendingDocs).length,
      );
    } on AppFailure catch (_) {
      return (0, 0, 0, 0);
    }
  }

  Future<(int, int)> _loadJobCounts() async {
    final repo = _jobsRepository;
    if (!canReadJobs || repo == null) return (0, 0);
    try {
      final jobs = await repo.listJobs();
      return (jobs.length, jobs.where((j) => j.isOpen).length);
    } on AppFailure catch (_) {
      return (0, 0);
    }
  }

  Future<(int, int, int, int)> _loadVisitCounts() async {
    final repo = _visitsRepository;
    if (!canReadVisits || repo == null) return (0, 0, 0, 0);
    try {
      final now = DateTime.now();
      final dayStart = DateTime(now.year, now.month, now.day);
      final dayEnd = dayStart.add(const Duration(days: 1));
      final visits = await repo.listVisits(
        from: dayStart.toUtc(),
        to: dayStart.add(const Duration(days: 7)).toUtc(),
      );
      final week = visits.where((v) => !v.isCancelled).length;
      final today = visits
          .where((v) {
            final start = v.scheduledStart.toLocal();
            return !start.isBefore(dayStart) && start.isBefore(dayEnd);
          })
          .toList(growable: false);
      return (
        today.where((v) => !v.isCancelled).length,
        today.where((v) => v.isScheduled).length,
        today.where((v) => v.isCompleted).length,
        week,
      );
    } on AppFailure catch (_) {
      return (0, 0, 0, 0);
    }
  }

  bool _isTenantMissingError(AppFailure e) {
    final msg = e.message.toLowerCase();
    final code = e.code.toLowerCase();
    return msg.contains('tenant_id') ||
        msg.contains('tenant id') ||
        code.contains('tenant') ||
        msg.contains('not engaged') ||
        msg.contains('no engagement');
  }

  void openRoute(String route) {
    if (locationPath(AppNavigator.currentLocation) == route) return;
    AppNavigator.go(route);
  }

  String tenantLabelFor(SharingAccessRequestOut request) {
    for (final e in _session.engagements) {
      if (e.id == request.engagementId && e.tenantName.isNotEmpty) {
        return e.tenantName;
      }
    }
    for (final e in _session.engagements) {
      if (e.tenantId == request.tenantId && e.tenantName.isNotEmpty) {
        return e.tenantName;
      }
    }
    return 'An organisation';
  }

  Future<bool> approveSharingRequest(SharingAccessRequestOut request) async {
    approvingRequestId.value = request.id;
    errorMessage.value = null;
    try {
      await _repository.approveSharingAccessRequest(request.id);
      final tenant = tenantLabelFor(request);
      _showSnack('Access approved', 'Credentials shared with $tenant.');
      try {
        final pending = await _repository.listSharingAccessRequests(
          status: 'pending',
        );
        pendingSharingRequests.assignAll(pending);
      } on AppFailure catch (_) {
        pendingSharingRequests.removeWhere((r) => r.id == request.id);
      }
      return true;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return false;
    } catch (e) {
      errorMessage.value = e.toString();
      return false;
    } finally {
      approvingRequestId.value = null;
    }
  }
}

class HomeAlertsView extends GetView<HomeAlertsController> {
  const HomeAlertsView({super.key});

  @override
  Widget build(BuildContext context) {
    final title = controller.isStaff ? 'Dashboard' : 'Support worker home';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(title),
        actions: shellAppBarActions(
          onRefresh: () {
            controller.load(force: true);
          },
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.stats.value == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final err = controller.errorMessage.value;
        final sub = controller.subscription.value;
        final stats = controller.stats.value;
        return RefreshIndicator(
          onRefresh: () => controller.load(force: true),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PageContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (controller.shouldShowLegalBanner) ...[
                      MaterialBanner(
                        content: const Text(
                          'Finish legal — accept terms, notices, and consents to '
                          'continue onboarding.',
                        ),
                        leading: const Icon(Icons.gavel_outlined),
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.08,
                        ),
                        actions: [
                          TextButton(
                            onPressed:
                                () => AppNavigator.push(
                                  AppRoutes.contractorOnboardingLegal,
                                ),
                            child: const Text('Finish legal'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (controller.shouldShowProfileBanner) ...[
                      MaterialBanner(
                        content: const Text(
                          'Complete your profile — Screening, Qualifications, '
                          'Checks, document questions, and ABN.',
                        ),
                        leading: const Icon(Icons.badge_outlined),
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.08,
                        ),
                        actions: [
                          TextButton(
                            onPressed:
                                () => AppNavigator.push(
                                  AppRoutes.contractorProfile,
                                ),
                            child: const Text('Complete profile'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (controller.shouldShowDocsBanner) ...[
                      MaterialBanner(
                        content: const Text(
                          'Documents still needed for an engagement. '
                          'Upload required credentials to continue.',
                        ),
                        leading: const Icon(Icons.description_outlined),
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.08,
                        ),
                        actions: [
                          TextButton(
                            onPressed:
                                () => AppNavigator.push(
                                  AppRoutes.contractorCredentials,
                                ),
                            child: const Text('Upload credentials'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (controller.shouldShowAwaitingApprovalBanner) ...[
                      MaterialBanner(
                        content: const Text(
                          'Your documents are uploaded and waiting for provider '
                          'approval.',
                        ),
                        leading: const Icon(Icons.hourglass_top_outlined),
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.08,
                        ),
                        actions: [
                          TextButton(
                            onPressed:
                                () => AppNavigator.push(
                                  AppRoutes.contractorCredentials,
                                ),
                            child: const Text('View credentials'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    for (final request
                        in controller.pendingSharingRequests) ...[
                      MaterialBanner(
                        content: Text(
                          '${controller.tenantLabelFor(request)} requested access '
                          'to your credentials for compliance review.',
                        ),
                        leading: const Icon(Icons.shield_outlined),
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.08,
                        ),
                        actions: [
                          TextButton(
                            onPressed:
                                controller.approvingRequestId.value ==
                                        request.id
                                    ? null
                                    : () => controller.approveSharingRequest(
                                      request,
                                    ),
                            child:
                                controller.approvingRequestId.value ==
                                        request.id
                                    ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : const Text('Approve'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (err != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorBackground,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          err,
                          style: const TextStyle(color: AppColors.error),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (sub != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Subscription: ${sub.status}'
                                '${sub.planName != null ? ' · ${sub.planName}' : ''}',
                              ),
                            ),
                            TextButton(
                              onPressed: BillingGate.openBillingUrl,
                              child: const Text('Billing'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (controller.shouldShowProviderAbnBanner) ...[
                      MaterialBanner(
                        content: const Text(
                          'Add your provider ABN in Settings before plan-managed invoice exports.',
                        ),
                        leading: const Icon(Icons.business_outlined),
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.08,
                        ),
                        actions: [
                          TextButton(
                            onPressed:
                                () => AppNavigator.push(AppRoutes.staffSettings),
                            child: const Text('Open Settings'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (controller.showPilotOnboardingCard) ...[
                      _PilotOnboardingCard(controller: controller),
                      const SizedBox(height: 16),
                    ],
                    if (controller.showStaffExpiryStrip) ...[
                      Builder(
                        builder: (context) {
                          final digest = controller.expiryDigest.value!;
                          final band = digest.tightestNonEmptyBand!;
                          final risk = digest.coverageRiskShiftCount;
                          return MaterialBanner(
                            content: Text(
                              risk > 0
                                  ? '${band.credentialCount} credential'
                                      '${band.credentialCount == 1 ? '' : 's'} '
                                      'expiring within ${band.withinDays} days'
                                      ' · $risk shift'
                                      '${risk == 1 ? '' : 's'} at coverage risk'
                                  : '${band.credentialCount} credential'
                                      '${band.credentialCount == 1 ? '' : 's'} '
                                      'expiring within ${band.withinDays} days'
                                      ' (${band.workerCount} worker'
                                      '${band.workerCount == 1 ? '' : 's'})',
                            ),
                            leading: Icon(
                              Icons.event_busy_outlined,
                              color:
                                  band.withinDays <= 7
                                      ? AppColors.error
                                      : AppColors.openSlot,
                            ),
                            backgroundColor:
                                band.withinDays <= 7
                                    ? AppColors.errorBackground
                                    : AppColors.openSlotBackground,
                            actions: [
                              TextButton(
                                onPressed: controller.openStaffExpiryDigest,
                                child: const Text('Review workers'),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (controller.showParticipantDocDigest) ...[
                      _ParticipantDocDigestCard(controller: controller),
                      const SizedBox(height: 16),
                    ],
                    if (controller.showContractorExpiryStrip) ...[
                      MaterialBanner(
                        content: Text(
                          '${controller.contractorStats.value!.credentialsExpiringSoon} '
                          'credential'
                          '${controller.contractorStats.value!.credentialsExpiringSoon == 1 ? '' : 's'} '
                          'expired or expiring within 30 days',
                        ),
                        leading: const Icon(
                          Icons.event_busy_outlined,
                          color: AppColors.error,
                        ),
                        backgroundColor: AppColors.errorBackground,
                        actions: [
                          TextButton(
                            onPressed:
                                controller.openContractorExpiringCredentials,
                            child: const Text('View credentials'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (controller.hasBurnAlerts) ...[
                      MaterialBanner(
                        content: Text(
                          controller.hardBurnCount > 0
                              ? '${controller.burnAlertCount} plan burn alert'
                                  '${controller.burnAlertCount == 1 ? '' : 's'}'
                                  ' (${controller.hardBurnCount} hard block)'
                              : '${controller.burnAlertCount} plan burn alert'
                                  '${controller.burnAlertCount == 1 ? '' : 's'}'
                                  ' — envelopes near thresholds',
                        ),
                        leading: Icon(
                          Icons.local_fire_department_outlined,
                          color:
                              controller.hardBurnCount > 0
                                  ? AppColors.error
                                  : AppColors.openSlot,
                        ),
                        backgroundColor:
                            controller.hardBurnCount > 0
                                ? AppColors.errorBackground
                                : AppColors.openSlotBackground,
                        actions: [
                          TextButton(
                            onPressed: controller.openBurnAlerts,
                            child: const Text('View'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (controller.showAuditCountdownBanner) ...[
                      _AuditCountdownBanner(controller: controller),
                      const SizedBox(height: 16),
                    ],
                    if (controller.isContractor)
                      const WorkerEmergencyPlanBanner(),
                    if (controller.isContractor) const WorkerPolicyAckBanner(),
                    if (controller.showDashboard) ...[
                      Text('Overview', style: Get.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (controller.isLoadingStats.value && stats == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (stats != null)
                        _StaffDashboardGrid(
                          stats: stats,
                          controller: controller,
                        ),
                    ] else if (controller.isContractor) ...[
                      if (controller.isLoadingStats.value &&
                          controller.contractorStats.value == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else
                        _ContractorDashboard(
                          stats:
                              controller.contractorStats.value ??
                              ContractorHomeStats.empty,
                          controller: controller,
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// FE-4.4 — participant file alerts (review overdue / consent expiring) with
/// one tap per row into the client detail.
class _ParticipantDocDigestCard extends StatelessWidget {
  const _ParticipantDocDigestCard({required this.controller});

  final HomeAlertsController controller;

  static const _maxRows = 5;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final items = controller.participantDocDigest.toList();
      if (items.isEmpty) return const SizedBox.shrink();
      final overdue = controller.participantDocOverdueCount;
      final critical = overdue > 0;
      final fg = critical ? AppColors.error : AppColors.openSlot;
      final shown = items.take(_maxRows).toList();
      return Container(
        key: const ValueKey('home-participant-doc-digest'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        decoration: BoxDecoration(
          color:
              critical
                  ? AppColors.errorBackground
                  : AppColors.openSlotBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.folder_open_outlined, color: fg, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${items.length} participant file '
                    'alert${items.length == 1 ? '' : 's'}'
                    '${critical ? ' · $overdue overdue' : ''}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: fg),
                  ),
                ),
              ],
            ),
            for (final item in shown)
              ListTile(
                key: ValueKey('home-doc-digest-${item.clientId}-${item.kind}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  item.clientName ?? 'Participant',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  item.summary,
                  style: TextStyle(
                    fontSize: 12,
                    color: item.isOverdue ? AppColors.error : AppColors.textMuted,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => controller.openParticipantFromDigest(item),
              ),
            if (items.length > shown.length)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '+${items.length - shown.length} more',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}

class _AuditCountdownBanner extends StatelessWidget {
  const _AuditCountdownBanner({required this.controller});

  final HomeAlertsController controller;

  @override
  Widget build(BuildContext context) {
    final countdown = controller.auditCountdown.value;
    if (countdown == null) return const SizedBox.shrink();
    final milestone = countdown.primaryMilestone;
    if (milestone == null) return const SizedBox.shrink();

    final days = milestone.daysRemaining;
    final overdue = milestone.window == 'overdue' || days < 0;
    final critical = overdue || days <= 30;
    final warn = !critical && days <= 90;

    final label = overdue
        ? '${milestone.label} is overdue'
        : days == 0
            ? '${milestone.label} is due today'
            : '${milestone.label} in $days day${days == 1 ? '' : 's'}';

    return MaterialBanner(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          const SizedBox(height: 4),
          Text(
            countdown.disclaimer,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
      leading: Icon(
        Icons.event_available_outlined,
        color: critical
            ? AppColors.error
            : warn
                ? AppColors.openSlot
                : AppColors.primary,
      ),
      backgroundColor: critical
          ? AppColors.errorBackground
          : warn
              ? AppColors.openSlotBackground
              : AppColors.primary.withValues(alpha: 0.08),
      actions: [
        TextButton(
          onPressed: controller.openEvidencePacks,
          child: const Text('Evidence packs'),
        ),
        TextButton(
          onPressed: controller.openScreeningRegister,
          child: const Text('Screening'),
        ),
        TextButton(
          onPressed: controller.openAuditDatesSettings,
          child: const Text('Dates'),
        ),
        TextButton(
          onPressed: controller.dismissAuditCountdownBanner,
          child: const Text('Dismiss'),
        ),
      ],
    );
  }
}

class _PilotOnboardingCard extends StatelessWidget {
  const _PilotOnboardingCard({required this.controller});

  final HomeAlertsController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final status = controller.pilotOnboarding.value;
      if (status == null || !status.shouldShowCard) {
        return const SizedBox.shrink();
      }

      Widget step({
        required bool done,
        required String label,
        required VoidCallback onTap,
      }) {
        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            done ? Icons.check_circle : Icons.radio_button_unchecked,
            color: done ? AppColors.success : AppColors.textMuted,
          ),
          title: Text(
            label,
            style: TextStyle(
              decoration: done ? TextDecoration.lineThrough : null,
              color: done ? AppColors.textMuted : AppColors.textDark,
            ),
          ),
          trailing:
              done
                  ? null
                  : TextButton(onPressed: onTap, child: const Text('Go')),
          onTap: done ? null : onTap,
        );
      }

      final dismissing = controller.dismissingPilotOnboarding.value;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Getting started',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed:
                      dismissing ? null : controller.dismissPilotOnboarding,
                  child:
                      dismissing
                          ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Text('Dismiss'),
                ),
              ],
            ),
            const Text(
              'Invite workers, add participants, then publish a roster.',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            step(
              done: status.invitedWorker,
              label: 'Invite support workers',
              onTap: controller.openPilotInviteWorkers,
            ),
            step(
              done: status.createdClient,
              label: 'Add participants',
              onTap: controller.openPilotAddParticipants,
            ),
            step(
              done: status.publishedShift,
              label: 'Publish a first roster shift',
              onTap: controller.openPilotPublishRoster,
            ),
          ],
        ),
      );
    });
  }
}

class _StaffDashboardGrid extends StatelessWidget {
  const _StaffDashboardGrid({required this.stats, required this.controller});

  final StaffHomeStats stats;
  final HomeAlertsController controller;

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[];

    if (controller.canReadClients) {
      tiles.add(
        _StatTile(
          icon: Icons.people_outline,
          label: 'Participants',
          value: '${stats.clientsTotal}',
          detail: '${stats.clientsActive} active',
          onTap: () => controller.openRoute(AppRoutes.staffClients),
        ),
      );
    }

    if (controller.canReadContractors) {
      tiles.add(
        _StatTile(
          icon: Icons.groups_outlined,
          label: 'Support workers',
          value: '${stats.contractorsActive}',
          detail:
              '${stats.contractorsInvited} invited'
              '${stats.contractorsPendingDocs > 0 ? ' · ${stats.contractorsPendingDocs} pending docs' : ''}',
          onTap: () => controller.openRoute(AppRoutes.staffWorkforce),
        ),
      );
    }

    if (controller.canReadJobs) {
      tiles.add(
        _StatTile(
          icon: Icons.work_outline,
          label: 'Supports',
          value: '${stats.jobsOpen}',
          detail: '${stats.jobsTotal} total',
          onTap: () => controller.openRoute(AppRoutes.staffJobs),
        ),
      );
    }

    if (controller.canReadVisits) {
      tiles.add(
        _StatTile(
          icon: Icons.event_available_outlined,
          label: 'Roster',
          value: '${stats.visitsToday}',
          detail:
              'visits: ${stats.visitsToday} today · ${stats.visitsThisWeek} within 7 days',
          onTap: () => controller.openRoute(AppRoutes.staffVisits),
        ),
      );
    }

    if (tiles.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'No overview stats available for your permissions.',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = switch (Breakpoints.classify(width)) {
          DeviceClass.phone => 2,
          DeviceClass.tablet => 3,
          DeviceClass.desktop => 4,
        };
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: columns >= 3 ? 1.45 : 1.35,
          children: tiles,
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Contractor home dashboard
// ─────────────────────────────────────────────────────────────────────────────

class _ContractorDashboard extends StatelessWidget {
  const _ContractorDashboard({required this.stats, required this.controller});

  final ContractorHomeStats stats;
  final HomeAlertsController controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = switch (Breakpoints.classify(width)) {
          DeviceClass.phone => 2,
          DeviceClass.tablet => 3,
          DeviceClass.desktop => 4,
        };
        final childRatio = columns >= 3 ? 1.45 : 1.35;

        // ── Visits section ───────────────────────────────────────────────────
        final visitTiles = [
          _StatTile(
            icon: Icons.event_available_outlined,
            label: 'Upcoming visits',
            value: '${stats.visitsUpcoming}',
            detail:
                stats.visitsToday > 0
                    ? '${stats.visitsToday} today'
                    : 'Next 14 days',
            accent: stats.visitsToday > 0 ? AppColors.primary : null,
            onTap: () => controller.openRoute(AppRoutes.contractorVisits),
          ),
          _StatTile(
            icon: Icons.check_circle_outline,
            label: 'Completed',
            value: '${stats.visitsCompletedTotal}',
            detail: 'All time',
            onTap: () => controller.openRoute(AppRoutes.contractorVisits),
          ),
        ];

        // ── Payments section ─────────────────────────────────────────────────
        final paymentTiles = [
          _StatTile(
            icon: Icons.payments_outlined,
            label: 'Paid visits',
            value: '${stats.visitsPaidTotal}',
            detail: 'Completed & paid',
            onTap: () => controller.openRoute(AppRoutes.contractorPayments),
          ),
          _StatTile(
            icon: Icons.hourglass_top_outlined,
            label: 'Awaiting payment',
            value: '${stats.visitsUnpaidCompleted}',
            detail: 'Completed, unpaid',
            accent: stats.visitsUnpaidCompleted > 0 ? AppColors.openSlot : null,
            onTap: () => controller.openRoute(AppRoutes.contractorPayments),
          ),
        ];

        // ── Engagements section ──────────────────────────────────────────────
        final engagementTile = _StatTile(
          icon: Icons.handshake_outlined,
          label: 'Engagements',
          value: '${stats.engagementsActive}',
          detail: '${stats.engagementsTotal} total',
          onTap: () {},
        );

        // ── Credentials section ──────────────────────────────────────────────
        final credTiles = [
          _StatTile(
            icon: Icons.verified_outlined,
            label: 'Credentials',
            value: '${stats.credentialsApproved}/${stats.credentialsTotal}',
            detail: 'Approved',
            accent:
                stats.credentialsApproved == stats.credentialsTotal &&
                        stats.credentialsTotal > 0
                    ? AppColors.success
                    : null,
            onTap: () => controller.openRoute(AppRoutes.contractorCredentials),
          ),
          if (stats.credentialsMissingEvidence > 0)
            _StatTile(
              icon: Icons.upload_file_outlined,
              label: 'Missing evidence',
              value: '${stats.credentialsMissingEvidence}',
              detail: 'Needs upload',
              accent: AppColors.error,
              onTap:
                  () => controller.openRoute(AppRoutes.contractorCredentials),
            ),
          if (stats.credentialsPendingReview > 0)
            _StatTile(
              icon: Icons.pending_outlined,
              label: 'Pending review',
              value: '${stats.credentialsPendingReview}',
              detail: 'Awaiting staff check',
              onTap:
                  () => controller.openRoute(AppRoutes.contractorCredentials),
            ),
          if (stats.credentialsExpiringSoon > 0)
            _StatTile(
              icon: Icons.event_busy_outlined,
              label: 'Expiring soon',
              value: '${stats.credentialsExpiringSoon}',
              detail: 'Within 30 days',
              accent: AppColors.error,
              onTap:
                  () => controller.openRoute(AppRoutes.contractorCredentials),
            ),
        ];

        Widget section(String title, List<Widget> tiles) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: columns,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: childRatio,
              children: tiles,
            ),
            const SizedBox(height: 20),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            section('VISITS', visitTiles),
            section('PAYMENTS', paymentTiles),
            section('ENGAGEMENTS', [engagementTile]),
            if (stats.credentialsTotal > 0) section('CREDENTIALS', credTiles),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.onTap,
    this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final VoidCallback onTap;

  /// When set, tints the icon and value text with this colour.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final iconColor = accent ?? AppColors.slate600;
    final valueColor = accent ?? AppColors.textDark;
    return Material(
      color:
          accent != null
              ? accent!.withValues(alpha: 0.07)
              : AppColors.cardBackground,
      elevation: accent != null ? 0 : 1,
      shadowColor: AppColors.primary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: iconColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: valueColor,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
