abstract class AppRoutes {
  static const gateway = '/gateway';
  static const login = '/login';
  static const firstLogin = '/first-login';

  /// Landing → admin web handoff (hash tokens). Not a real shell screen.
  static const adminPanel = '/admin-panel';

  /// Landing alias when `admin_must_change_password` — maps to [firstLogin].
  static const changePassword = '/change-password';

  /// Staff invite magic link → set password (`/auth/reset-password/{token}`).
  static const resetPassword = '/auth/reset-password/:token';

  static String resetPasswordWithToken(String token) =>
      '/auth/reset-password/$token';

  static const adminBranchGateway = '/admin/branches';

  // --- Dual shells (contractor domain) ---
  static const wrongActor = '/wrong-actor';

  // StaffShell
  static const staffHome = '/staff/home';
  static const staffWorkforce = '/staff/workforce';
  static const staffWorkforceInvite = '/staff/workforce/invite';
  static const staffWorkforceDetail = '/staff/workforce/detail';
  static const staffWorkforceRateForm = '/staff/workforce/detail/rate-form';
  static const staffClients = '/staff/clients';
  static const staffClientsImport = '/staff/clients/import';
  static const staffWorkforceImport = '/staff/workforce/import';
  static const staffWorkforceScreeningRegister =
      '/staff/workforce/screening-register';
  static const staffWorkforceRiskAssessedRoles =
      '/staff/workforce/risk-assessed-roles';
  static const staffWorkforceTraining = '/staff/workforce/training';
  static const staffClientForm = '/staff/clients/form';
  static const staffClientOnboarding = '/staff/clients/onboarding';
  static const staffClientDetail = '/staff/clients/detail';
  static const staffClientSupportPlan = '/staff/clients/support-plan';
  static const staffClientStrengthsNeeds = '/staff/clients/strengths-needs';
  static const staffClientSiteForm = '/staff/clients/site-form';
  static const staffClientContactForm = '/staff/clients/contact-form';
  static const staffSilHouses = '/staff/sil/houses';
  static const staffSilHouseDetail = '/staff/sil/houses/detail';

  /// Advanced Supports list (demoted from staff shell nav; entry via Settings).
  static const staffJobs = '/staff/jobs';
  static const staffJobForm = '/staff/jobs/form';
  static const staffOngoingSupport = '/staff/jobs/ongoing-support';

  /// Unified one-session / ongoing support stepped composer (Phase 6.1).
  static const staffUnifiedSupport = '/staff/support/compose';

  /// Unified rostering occurrence composer (A8). Soft-cutover target for legacy compose routes.
  static const staffRosterCompose = '/staff/roster/compose';

  static const staffJobDetail = '/staff/jobs/detail';
  static const staffRecurrenceRuleForm = '/staff/jobs/recurrence-rule-form';
  static const staffFormTemplates = '/staff/jobs/form-templates';
  static const staffJobManageTemplates = '/staff/jobs/manage-templates';
  static const staffFormTemplateEditor = '/staff/jobs/form-template-editor';
  static const staffVisits = '/staff/visits';
  static const staffVisitDetail = '/staff/visits/detail';
  static const staffShiftDetail = '/staff/visits/shift-detail';
  static const staffAttendanceReview = '/staff/attendance-review';

  /// Full-screen Group Shift wizard (People · When · Review).
  static const staffGroupShiftBook = '/staff/visits/book-group';

  /// Draft-only full-screen Edit group (PUT participants).
  static const staffGroupShiftEdit = '/staff/visits/shift-detail/edit-group';

  /// Full-screen per-participant time-window editor (local Done only).
  static const staffGroupShiftWindows =
      '/staff/visits/shift-detail/participant-windows';

  /// Full-screen Remove from group (DELETE + equal|none rebalance).
  static const staffGroupShiftRemove =
      '/staff/visits/shift-detail/remove-participant';

  /// Full-screen billing attendance (present / no_show / partial).
  static const staffGroupShiftAttendance =
      '/staff/visits/shift-detail/participant-attendance';

  /// Full-screen Publish group shift wizard (Item · People · Stay · Review).
  static const staffGroupShiftPublish =
      '/staff/visits/shift-detail/publish-group';

  /// Full-screen provider travel wizard (Item · Split · Review).
  static const staffGroupShiftTravel = '/staff/visits/shift-detail/travel';

  static const staffPayments = '/staff/payments';
  static const staffBillingExports = '/staff/billing/exports';
  static const staffBillingExportDetail = '/staff/billing/exports/detail';
  static const staffCompliance = '/staff/compliance';

  /// Quality & Compliance hub sub-routes (`/staff/compliance/...`).
  static const staffComplianceEvidencePacks =
      '/staff/compliance/evidence-packs';
  static const staffComplianceNdisIncidents =
      '/staff/compliance/ndis-incidents';
  static const staffComplianceComplaints = '/staff/compliance/complaints';
  static const staffComplianceRiskCi = '/staff/compliance/risk-ci';
  static const staffComplianceAuditTrail = '/staff/compliance/audit-trail';
  static const staffComplianceRetention = '/staff/compliance/retention';
  static const staffCompliancePolicies = '/staff/compliance/policies';
  static const staffComplianceDataBreaches =
      '/staff/compliance/data-breaches';
  static const staffComplianceRightsAccess =
      '/staff/compliance/rights-access';
  static const staffComplianceRestrictivePractices =
      '/staff/compliance/restrictive-practices';
  static const staffComplianceEmergencyPlans =
      '/staff/compliance/emergency-plans';
  static const staffComplianceAuditCycles = '/staff/compliance/audit-cycles';
  static const staffComplianceCommissionNotifications =
      '/staff/compliance/commission-notifications';

  /// Deep link: open an audit cycle scrolled to its CAP tracker (FE-5.2).
  static const staffComplianceAuditCycleCaps =
      '/staff/compliance/audit-cycles/:id/caps';

  static String staffComplianceAuditCycleCapsFor(String cycleId) =>
      '/staff/compliance/audit-cycles/$cycleId/caps';

  static const staffSettings = '/staff/settings';

  /// Settings → Integrations → Xero (staff path).
  static const staffXeroSettings = '/staff/settings/integrations/xero';

  /// Settings → Audit constants & Practice Standards (FE-4.1).
  static const staffAuditConfig = '/staff/settings/audit-config';

  /// Settings → Key personnel suitability register (FE-5.4c).
  static const staffKeyPersonnel = '/staff/settings/key-personnel';

  /// OAuth browser return path (matches BE default `…/settings/integrations/xero`).
  static const xeroSettingsOAuthReturn = '/settings/integrations/xero';

  /// Staff directory (shell tab) — gated by tenant_members.read / .manage.
  static const staffMembers = '/staff/members';
  static const staffAdd = '/staff/members/add';
  static const staffDetail = '/staff/members/detail';
  static const staffCredentialReview = '/staff/credentials-review';

  // ContractorShell + public / onboarding
  static const contractorRegister = '/contractor/register';

  /// Path-token registration link from invitation email (`/contractor/register/{token}`).
  static const contractorRegisterWithToken = '/contractor/register/:token';
  static const contractorOnboarding = '/contractor/onboarding';
  static const contractorOnboardingLegal = '/contractor/onboarding/legal';
  static const contractorOnboardingNotices = '/contractor/onboarding/notices';
  static const contractorOnboardingConsents = '/contractor/onboarding/consents';
  static const contractorOnboardingEngagement =
      '/contractor/onboarding/engagement';
  static const contractorOnboardingCredentials =
      '/contractor/onboarding/credentials';
  static const contractorHome = '/contractor/home';
  static const contractorVisits = '/contractor/visits';
  static const contractorVisitDetail = '/contractor/visits/detail';
  static const contractorSchedule = '/contractor/schedule';
  static const contractorCredentials = '/contractor/credentials';
  static const contractorCredentialCreate = '/contractor/credentials/create';
  static const contractorCredentialCreateMissing =
      '/contractor/credentials/create-missing';
  static const contractorCredentialDetail = '/contractor/credentials/detail';
  static const contractorProfile = '/contractor/profile';
  static const contractorCompleteAccount = '/contractor/complete-account';
  static const contractorPayments = '/contractor/payments';

  /// Public client invite acknowledge (design §4.1 / §6.6).
  static const publicClientInvite = '/invites/client/:token';

  /// Alias for backend email links (`public_app_base_url/invite/{token}`).
  static const publicClientInviteLegacy = '/invite/:token';

  /// External auditor share viewer — public, passcode-gated (FE-5.3).
  static const publicAuditorShare = '/auditor/:token';

  static String publicAuditorSharePath(String token) => '/auditor/$token';
}

/// Staff shell route names.
abstract final class StaffRoutes {
  StaffRoutes._();

  static const home = AppRoutes.staffHome;
  static const workforce = AppRoutes.staffWorkforce;
  static const clients = AppRoutes.staffClients;
  static const jobs = AppRoutes.staffJobs;
  static const visits = AppRoutes.staffVisits;
  static const payments = AppRoutes.staffPayments;
  static const billing = AppRoutes.staffBillingExports;
  static const compliance = AppRoutes.staffCompliance;
  static const members = AppRoutes.staffMembers;
  static const settings = AppRoutes.staffSettings;

  static const List<String> all = [
    home,
    workforce,
    clients,
    jobs,
    visits,
    payments,
    billing,
    compliance,
    members,
    settings,
  ];
}

/// Contractor shell route names.
abstract final class ContractorRoutes {
  ContractorRoutes._();

  static const home = AppRoutes.contractorHome;
  static const visits = AppRoutes.contractorVisits;
  static const visitDetail = AppRoutes.contractorVisitDetail;
  static const schedule = AppRoutes.contractorSchedule;
  static const credentials = AppRoutes.contractorCredentials;
  static const profile = AppRoutes.contractorProfile;
  static const onboarding = AppRoutes.contractorOnboarding;
  static const register = AppRoutes.contractorRegister;

  static const List<String> all = [
    home,
    visits,
    visitDetail,
    schedule,
    credentials,
    profile,
  ];
}
