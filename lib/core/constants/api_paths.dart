import 'app_constants.dart';

/// Canonical `/v1` path builders for the contractor domain (design §7).
///
/// Do not add legacy employee / scheduling / PIN paths here.
abstract final class ApiPaths {
  ApiPaths._();

  static const _v1 = AppConstants.apiV1;

  // Auth / session
  static const login = '$_v1/auth/login';
  static const refresh = '$_v1/auth/refresh';
  static const logout = '$_v1/auth/logout';
  static const switchTenant = '$_v1/auth/switch-tenant';
  static const meContext = '$_v1/auth/me/context';
  static const completeFirstLogin = '$_v1/auth/complete_first_login';
  static const usersMe = '$_v1/auth/users/me';
  static const me = '$_v1/me';

  // Contractors
  static const contractorsRegister = '$_v1/contractors/register';
  static String publicContractorInvite(String token) =>
      '$_v1/public/contractor-invites/$token';
  static const contractorMe = '$_v1/contractor-me';
  static const contractorMeEngagements = '$_v1/contractor-me/engagements';
  static const contractorMeCredentials = '$_v1/contractor-me/credentials';
  static String contractorMeCredential(String id) =>
      '$contractorMeCredentials/$id';
  static String contractorMeCredentialSupersede(String id) =>
      '${contractorMeCredential(id)}/supersede';
  static const contractorMePrivacyExport = '$_v1/contractor-me/privacy-export';
  static const contractorMeProfilePhoto = '$_v1/contractor-me/profile-photo';
  static const contractorMePaymentDetails =
      '$_v1/contractor-me/payment-details';
  static const contractorMeTimetable = '$_v1/contractor-me/timetable';
  static const contractorMeAvailability = '$_v1/contractor-me/availability';
  static const contractorMeLeave = '$_v1/contractor-me/leave';
  static String contractorMeLeaveItem(String id) => '$contractorMeLeave/$id';
  static const contractorMeSharingAccessRequests =
      '$_v1/contractor-me/sharing-access-requests';
  static String contractorMeSharingAccessRequestApprove(String id) =>
      '$contractorMeSharingAccessRequests/$id/approve';

  /// Credential category catalog (code + human-readable label).
  static const credentialCategories = '$_v1/credential-categories';

  // Engagements
  static const tenantEngagements = '$_v1/tenants/current/engagements';
  static const tenantEngagementInvitePreview =
      '$tenantEngagements/invite-preview';
  static const tenantContractorInvites =
      '$_v1/tenants/current/contractor-invites';
  static String tenantContractorInviteResend(String inviteId) =>
      '$tenantContractorInvites/$inviteId/resend';
  static String tenantContractorInvite(String inviteId) =>
      '$tenantContractorInvites/$inviteId';
  static String tenantContractorCredentials(String contractorId) =>
      '$_v1/tenants/current/contractors/$contractorId/credentials';
  static String tenantContractorCredentialsReviewContext(String contractorId) =>
      '$_v1/tenants/current/contractors/$contractorId/credentials-review-context';

  /// Staff expiry bands 90/60/30/7 (`credentials.read`).
  static const tenantCredentialsExpiryDigest =
      '$_v1/tenants/current/credentials/expiry-digest';
  static String tenantContractor(String contractorId) =>
      '$_v1/tenants/current/contractors/$contractorId';
  static const tenantContractors = '$_v1/tenants/current/contractors';
  static String tenantContractorProfilePhoto(String contractorId) =>
      '$_v1/tenants/current/contractors/$contractorId/profile-photo';
  static String engagement(String id) => '$_v1/engagements/$id';
  static String engagementAccept(String id) => '${engagement(id)}/accept';
  static String engagementApprove(String id) => '${engagement(id)}/approve';
  static String engagementActivate(String id) => '${engagement(id)}/activate';
  static String engagementApproveAndActivate(String id) =>
      '${engagement(id)}/approve-and-activate';
  static String engagementSuspend(String id) => '${engagement(id)}/suspend';
  static String engagementResume(String id) => '${engagement(id)}/resume';
  static String engagementEnd(String id) => '${engagement(id)}/end';
  static String engagementResendInvite(String id) =>
      '${engagement(id)}/resend-invite';
  static String engagementRequiredDocCategories(String id) =>
      '${engagement(id)}/required-doc-categories';
  static String engagementCredentialReviews(String id) =>
      '${engagement(id)}/credential-reviews';
  static String engagementAvailability(String id) =>
      '${engagement(id)}/availability';
  static String engagementSharingAccessRequests(String engagementId) =>
      '$tenantEngagements/$engagementId/sharing-access-requests';

  // Compliance (OAIC / privacy — not NDIS QMS)
  static const legalDocumentsCurrent =
      '$_v1/compliance/legal-documents/current';

  /// Public register legal read (API-004). Query: `doc_key`.
  static const publicLegalDocumentsCurrent =
      '$_v1/public/legal-documents/current';
  static const collectionNotices = '$_v1/compliance/collection-notices';
  static const legalEvents = '$_v1/compliance/legal-events';
  static const rightsRequests = '$_v1/compliance/rights-requests';
  static String rightsRequest(String id) => '$rightsRequests/$id';
  static const accessHistory = '$_v1/compliance/access-history';
  static const incidents = '$_v1/compliance/incidents';
  static String incident(String id) => '$incidents/$id';
  static const retentionPolicies = '$_v1/compliance/retention-policies';
  static const legalHolds = '$_v1/compliance/legal-holds';
  static String legalHoldRelease(String id) => '$legalHolds/$id/release';
  static const archivedRecords = '$_v1/compliance/archived-records';

  // Domain audit trail
  static const auditDomainEvents = '$_v1/audit/domain-events';

  // Quality & Safeguards (NDIS QMS — separate from OAIC NDB)
  static const qualityConfig = '$_v1/quality/config';
  static const qualityStandards = '$_v1/quality/standards';
  static String qualityStandard(String id) => '$qualityStandards/$id';
  static const qualityStandardsMappings = '$qualityStandards/mappings';
  static String qualityStandardsMapping(String id) =>
      '$qualityStandardsMappings/$id';
  static const qualityAuditPacks = '$_v1/quality/audit-packs';
  static String qualityAuditPack(String id) => '$qualityAuditPacks/$id';
  static String qualityAuditPackDownload(String id) =>
      '${qualityAuditPack(id)}/download';
  static const qualityIncidents = '$_v1/quality/incidents';
  static const qualityIncidentTrends = '$qualityIncidents/trends';
  static String qualityIncident(String id) => '$qualityIncidents/$id';
  static String qualityIncidentActions(String id) =>
      '${qualityIncident(id)}/actions';
  static String qualityIncidentAction(String id, String actionId) =>
      '${qualityIncidentActions(id)}/$actionId';
  static String qualityIncidentClose(String id) =>
      '${qualityIncident(id)}/close';
  static String qualityIncidentPdf(String id) => '${qualityIncident(id)}/pdf';
  static const qualityComplaints = '$_v1/quality/complaints';
  static const qualityComplaintsExport = '$qualityComplaints/export';
  static String qualityComplaint(String id) => '$qualityComplaints/$id';
  static const qualityRisks = '$_v1/quality/risks';
  static const qualityRisksExport = '$qualityRisks/export';
  static String qualityRisk(String id) => '$qualityRisks/$id';
  static const qualityCiActions = '$_v1/quality/ci-actions';
  static const qualityCiActionsExport = '$qualityCiActions/export';
  static String qualityCiAction(String id) => '$qualityCiActions/$id';
  static const qualityInternalAudits = '$_v1/quality/internal-audits';
  static const qualityInternalAuditsExport = '$qualityInternalAudits/export';
  static String qualityInternalAudit(String id) => '$qualityInternalAudits/$id';
  static const qualityRestrictivePractices =
      '$_v1/quality/restrictive-practices';
  static String qualityRestrictivePractice(String id) =>
      '$qualityRestrictivePractices/$id';
  static String qualityRestrictivePracticeUses(String id) =>
      '${qualityRestrictivePractice(id)}/uses';
  static const qualityRestrictivePracticesMonthlyReport =
      '$qualityRestrictivePractices/monthly-report';
  static const qualityEmergencyPlans = '$_v1/quality/emergency-plans';
  static String qualityEmergencyPlan(String id) => '$qualityEmergencyPlans/$id';
  static String qualityEmergencyPlanAck(String id) =>
      '${qualityEmergencyPlan(id)}/ack';
  static const qualityPolicies = '$_v1/quality/policies';
  static String qualityPolicy(String id) => '$qualityPolicies/$id';
  static String qualityPolicyAck(String id) => '${qualityPolicy(id)}/ack';
  static const qualityCommissionNotifications =
      '$_v1/quality/commission-notifications';
  static const qualityCommissionNotificationsExport =
      '$qualityCommissionNotifications/export';
  static String qualityCommissionNotification(String id) =>
      '$qualityCommissionNotifications/$id';
  static const qualityAuditCycles = '$_v1/quality/audit-cycles';
  static String qualityAuditCycle(String id) => '$qualityAuditCycles/$id';
  static String qualityAuditCycleSampleSize(String id) =>
      '${qualityAuditCycle(id)}/sample-size';
  static String qualityAuditCycleParticipants(String id) =>
      '${qualityAuditCycle(id)}/participants';
  static String qualityAuditCycleParticipant(String id, String participantId) =>
      '${qualityAuditCycleParticipants(id)}/$participantId';
  static String qualityAuditCycleCaps(String id) =>
      '${qualityAuditCycle(id)}/caps';
  static String qualityAuditCycleCap(String id, String capId) =>
      '${qualityAuditCycleCaps(id)}/$capId';
  static String qualityAuditCycleCapsExport(String id) =>
      '${qualityAuditCycleCaps(id)}/export';
  static String qualityAuditCycleShareLinks(String id) =>
      '${qualityAuditCycle(id)}/share-links';
  static String qualityAuditCycleShareLinkRevoke(String id, String linkId) =>
      '${qualityAuditCycleShareLinks(id)}/$linkId/revoke';
  static String publicAuditorShare(String token) =>
      '$_v1/public/auditor-share/$token';

  // Worker-mobile quality capture
  static const contractorMeIncidents = '$_v1/contractor-me/incidents';
  static const contractorMeComplaints = '$_v1/contractor-me/complaints';
  static const contractorMeEmergencyPlansPending =
      '$_v1/contractor-me/emergency-plans/pending';
  static String contractorMeEmergencyPlanAck(String id) =>
      '$_v1/contractor-me/emergency-plans/$id/ack';
  static const contractorMePoliciesPending =
      '$_v1/contractor-me/policies/pending';
  static String contractorMePolicyAck(String id) =>
      '$_v1/contractor-me/policies/$id/ack';

  // Tenant screening / risk roles / audit countdown
  static const tenantScreeningRegister =
      '$_v1/tenants/current/credentials/screening-register';
  static const tenantRiskAssessedRoles =
      '$_v1/tenants/current/risk-assessed-roles';
  static String tenantRiskAssessedRole(String id) =>
      '$tenantRiskAssessedRoles/$id';
  static const tenantRiskAssessedRolesHistory =
      '$tenantRiskAssessedRoles/history';
  static const tenantAuditCountdown = '$_v1/tenants/current/audit-countdown';
  static const tenantKeyPersonnel = '$_v1/tenants/current/key-personnel';
  static String tenantKeyPersonnelItem(String id) => '$tenantKeyPersonnel/$id';
  static String tenantContractorEligibilityAsOf(String contractorId) =>
      '$_v1/tenants/current/contractors/$contractorId/eligibility-as-of';

  // Workforce training & supervision
  static const workforceTrainingRecords = '$_v1/workforce/training-records';
  static String workforceTrainingRecord(String id) =>
      '$workforceTrainingRecords/$id';
  static const workforceTrainingMatrix = '$_v1/workforce/training-matrix';
  static String workforceTrainingMatrixItem(String id) =>
      '$workforceTrainingMatrix/$id';
  static const workforceTrainingGaps = '$_v1/workforce/training-gaps';
  static const workforceSupervisionSessions =
      '$_v1/workforce/supervision-sessions';
  static String workforceSupervisionSession(String id) =>
      '$workforceSupervisionSessions/$id';

  // Documents
  static const documentsUploadUrl = '$_v1/documents/upload-url';
  static const documents = '$_v1/documents';
  static String documentFinalize(String id) => '$documents/$id/finalize';
  static String documentDownloadUrl(String id) => '$documents/$id/download-url';
  static String documentContent(String id) => '$documents/$id/content';

  // Clients
  static const clients = '$_v1/clients';
  static String client(String id) => '$clients/$id';
  static String clientRestore(String id) => '${client(id)}/restore';
  static const clientTypes = '$clients/types';
  static String clientType(String id) => '$clientTypes/$id';
  static String clientTypeRequirements(String clientTypeId) =>
      '${clientType(clientTypeId)}/requirements';
  static String clientProfile(String id) => '${client(id)}/profile';
  static String clientProfilePhoto(String id) => '${client(id)}/profile-photo';
  static String clientProfileFact(String id, String requirementKey) =>
      '${clientProfile(id)}/$requirementKey';
  static String clientForm(String id, String formKey) =>
      '${client(id)}/forms/$formKey';
  static String clientLegal(String id, String legalKey) =>
      '${client(id)}/legal/$legalKey';
  static String clientLegalDocumentCurrent(String legalDocKey) =>
      '$clients/legal-documents/$legalDocKey/current';
  static String clientReadiness(String id) => '${client(id)}/readiness';
  static String clientDocumentShares(String id) =>
      '${client(id)}/document-shares';
  static String clientDocumentShare(String id, String shareId) =>
      '${clientDocumentShares(id)}/$shareId';
  static String clientSites(String id) => '${client(id)}/sites';
  static String clientSite(String id, String siteId) =>
      '${clientSites(id)}/$siteId';
  static String clientSiteStops(String id, String siteId) =>
      '${clientSite(id, siteId)}/stops';
  static String clientSiteStop(String id, String siteId, String stopId) =>
      '${clientSiteStops(id, siteId)}/$stopId';
  static String clientContacts(String id) => '${client(id)}/contacts';
  static String clientContact(String id, String contactId) =>
      '${clientContacts(id)}/$contactId';
  static String clientInvites(String id) => '${client(id)}/invites';
  static String clientOngoingSupport(String clientId) =>
      '${client(clientId)}/ongoing-support';
  static String clientOngoingSupportEnsure(String clientId) =>
      '${clientOngoingSupport(clientId)}/ensure';
  static String clientSupportPlans(String clientId) =>
      '${client(clientId)}/support-plans';
  static String clientSupportPlan(String clientId, String planId) =>
      '${clientSupportPlans(clientId)}/$planId';
  static String clientSupportPlanRevisions(String clientId, String planId) =>
      '${clientSupportPlan(clientId, planId)}/revisions';
  static String clientBudgetSummary(String clientId) =>
      '${client(clientId)}/budget-summary';
  static String clientFormDefaults(String clientId) =>
      '${client(clientId)}/form-defaults';
  static String clientStrengthsNeeds(String clientId) =>
      '${client(clientId)}/strengths-needs';
  static String clientStrengthsNeedsCurrent(String clientId) =>
      '${clientStrengthsNeeds(clientId)}/current';
  static String clientStrengthsNeedsAssessment(
    String clientId,
    String assessmentId,
  ) => '${clientStrengthsNeeds(clientId)}/$assessmentId';
  static String clientStrengthsNeedsSubmit(
    String clientId,
    String assessmentId,
  ) => '${clientStrengthsNeedsAssessment(clientId, assessmentId)}/submit';
  static String clientStrengthsNeedsImport(
    String clientId,
    String assessmentId,
  ) =>
      '${clientStrengthsNeedsAssessment(clientId, assessmentId)}/import-to-plan';
  // FE-4.4 participant file hardening (G13)
  static String clientServiceAgreements(String clientId) =>
      '${client(clientId)}/service-agreements';
  static String clientServiceAgreement(String clientId, String id) =>
      '${clientServiceAgreements(clientId)}/$id';
  static String clientRiskAssessments(String clientId) =>
      '${client(clientId)}/risk-assessments';
  static String clientRiskAssessment(String clientId, String id) =>
      '${clientRiskAssessments(clientId)}/$id';
  static const clientDocumentExpiryDigest = '$clients/document-expiry-digest';
  static String publicClientInvite(String token) =>
      '$_v1/public/client-invites/$token';
  static String publicClientInviteAcknowledge(String token) =>
      '${publicClientInvite(token)}/acknowledge';

  /// Address → coordinates (Google Geocoding via backend; no auth).
  static const publicGeocode = '$_v1/public/geocode';

  // Forms / jobs / visits
  static const formTemplates = '$_v1/form-templates';
  static String formTemplate(String id) => '$formTemplates/$id';
  static const formsPreviewRequirements = '$_v1/forms/preview-requirements';
  static const jobs = '$_v1/jobs';
  static const jobsHorizon = '$_v1/jobs/horizon';
  static const jobsOngoingSupport = '$_v1/jobs/ongoing-support';
  static String job(String id) => '$jobs/$id';
  static String jobFormCatalog(String id) => '${job(id)}/form-catalog';
  static String jobRecurrenceRules(String id) => '${job(id)}/recurrence-rules';
  static String jobRecurrenceRule(String id, String ruleId) =>
      '${jobRecurrenceRules(id)}/$ruleId';
  static String jobRecurrenceGenerate(String id, String ruleId) =>
      '${jobRecurrenceRule(id, ruleId)}/generate';
  static String jobRecurrenceSplitFrom(String id, String ruleId) =>
      '${jobRecurrenceRule(id, ruleId)}/split-from';
  static String jobVisits(String id) => '${job(id)}/visits';
  static String jobSupportItem(String id) => '${job(id)}/support-item';
  static const visits = '$_v1/visits';
  static const attendanceAdjustments = '$_v1/attendance/adjustments';
  static const attendanceExceptions = '$_v1/attendance/exceptions';
  static String attendanceExceptionAck(String id) =>
      '$attendanceExceptions/$id/ack';
  static const attendanceSyncConflicts = '$_v1/attendance/sync-conflicts';
  static String attendanceSyncConflictForceAccept(String id) =>
      '$attendanceSyncConflicts/$id/force-accept';
  static String attendanceSyncConflictDiscard(String id) =>
      '$attendanceSyncConflicts/$id/discard';
  static String visit(String id) => '$visits/$id';
  static String visitCancel(String id) => '${visit(id)}/cancel';
  static const cancellations = '$_v1/cancellations';
  static String cancellation(String id) => '$cancellations/$id';
  static String visitCheckIn(String id) => '${visit(id)}/check-in';
  static String visitComplete(String id) => '${visit(id)}/complete';
  static String visitSupportItem(String id) => '${visit(id)}/support-item';
  static String visitPriceTier(String id) => '${visit(id)}/price-tier';
  static String visitTask(String id, String taskId) =>
      '${visit(id)}/tasks/$taskId';
  static String visitTaskBilling(String id, String taskId) =>
      '${visitTask(id, taskId)}/billing';
  static String visitTaskSupportItem(String id, String taskId) =>
      '${visitTask(id, taskId)}/support-item';
  static String visitFormSubmissions(String id) =>
      '${visit(id)}/form-submissions';
  static String visitFormSubmissionRevisions(
    String visitId,
    String templateId,
  ) => '${visitFormSubmissions(visitId)}/$templateId/revisions';
  static String visitShiftBrief(String id) => '${visit(id)}/shift-brief';
  static String visitTripKms(String id) => '${visit(id)}/trip-kms';

  // Shifts / roster
  static const shifts = '$_v1/shifts';
  static const shiftsOpen = '$_v1/shifts/open';
  static const shiftsPlaceOptions = '$_v1/shifts/place-options';
  static String shift(String id) => '$shifts/$id';
  static String shiftComposer(String id) => '${shift(id)}/composer';
  static String shiftCopy(String id) => '${shift(id)}/copy';
  static String shiftPublish(String id) => '${shift(id)}/publish';
  static String shiftClaim(String id) => '${shift(id)}/claim';
  static String shiftAssign(String id) => '${shift(id)}/assign';
  static String shiftAssignBatch(String id) => '${shift(id)}/assign-batch';
  static String shiftRelease(String id) => '${shift(id)}/release';
  static String shiftUnassign(String id) => '${shift(id)}/unassign';
  static String shiftCancel(String id) => '${shift(id)}/cancel';
  static String shiftParticipants(String id) => '${shift(id)}/participants';
  static String shiftParticipantsBatch(String id) =>
      '${shiftParticipants(id)}/batch';
  static String shiftParticipant(String shiftId, String participantId) =>
      '${shiftParticipants(shiftId)}/$participantId';
  static String shiftParticipantAttendance(
    String shiftId,
    String participantId,
  ) => '${shiftParticipant(shiftId, participantId)}/attendance';
  static String shiftParticipantAllocation(
    String shiftId,
    String participantId,
  ) => '${shiftParticipant(shiftId, participantId)}/allocation';
  static String shiftAllocationChanges(String id) =>
      '${shift(id)}/allocation-changes';
  static String shiftFormOverrides(String id) => '${shift(id)}/form-overrides';
  static String shiftVisitSegments(String shiftId, String visitId) =>
      '${shift(shiftId)}/visits/$visitId/segments';
  static String shiftTravel(String id) => '${shift(id)}/travel';
  static String shiftTravelItem(String shiftId, String travelId) =>
      '${shiftTravel(shiftId)}/$travelId';

  // Workforce / roster overlay + assign-context
  static const workforceRosterOverlay = '$_v1/workforce/roster-overlay';
  static const rosterAssignContext = '$_v1/roster/assign-context';

  // NDIS Support Catalogue (staff search; import is platform.admin)
  static const ndisCatalogueItems = '$_v1/ndis-catalogue/items';
  static const platformNdisCatalogueImport =
      '$_v1/platform/ndis-catalogue/import';

  // NDIS invoice export / billing (plan-manager CSV)
  static const invoiceExports = '$_v1/billing/invoice-exports';
  static String invoiceExport(String id) => '$invoiceExports/$id';
  static String invoiceExportCsv(String id) => '${invoiceExport(id)}/csv';
  static String invoiceExportVoid(String id) => '${invoiceExport(id)}/void';
  static const unclaimedAgeing = '$_v1/billing/unclaimed-ageing';
  static const arAgeing = '$_v1/billing/ar-ageing';
  static String invoiceExportAr(String id) => '${invoiceExport(id)}/ar';
  static const budgetAlerts = '$_v1/billing/budget-alerts';
  static const budgetAlertSettings = '$_v1/billing/budget-alert-settings';
  static String publishBurnPreview(String shiftId) =>
      '$_v1/billing/shifts/$shiftId/publish-burn-preview';
  static const paymentEnquiries = '$_v1/billing/payment-enquiries';
  static String paymentEnquiry(String id) => '$paymentEnquiries/$id';
  static const pmDestinationProfiles = '$_v1/billing/pm-destination-profiles';
  static const exportRejections = '$_v1/billing/export-rejections';
  static String exportRejectionResubmit(String id) =>
      '$exportRejections/$id/resubmit';
  static const fundsRiskChecks = '$_v1/billing/funds-risk-checks';
  static String fundsRiskCheck(String id) => '$fundsRiskChecks/$id';
  static const claimsIntegrity = '$_v1/billing/claims-integrity';

  // Payroll / payments
  static String engagementRates(String engagementId) =>
      '$_v1/payroll/engagement-rates/$engagementId';
  static String engagementRate(String rateId) =>
      '$_v1/payroll/engagement-rates/$rateId';
  static const paymentBatches = '$_v1/payment-batches';
  static String paymentBatch(String id) => '$paymentBatches/$id';
  static String paymentBatchPost(String id) => '${paymentBatch(id)}/post';
  static String paymentBatchVoid(String id) => '${paymentBatch(id)}/void';
  static String paymentBatchExportXero(String id) =>
      '${paymentBatch(id)}/export-xero';

  // Xero integrations (optional payroll export)
  static const xero = '$_v1/integrations/xero';
  static const xeroAuthUrl = '$xero/auth-url';
  static const xeroCallback = '$xero/callback';
  static const xeroDisconnect = '$xero/disconnect';
  static const xeroEmployees = '$xero/employees';
  static const xeroEarningsRates = '$xero/earnings-rates';
  static const xeroEmployeeMappings = '$xero/mappings/employees';
  static const xeroPayItemMappings = '$xero/mappings/pay-items';

  // Tenants (settings: timezone / public_holiday_jurisdiction)
  static const tenants = '$_v1/tenants';
  static String tenant(String id) => '$tenants/$id';
  static const tenantsCurrent = '$_v1/tenants/current';
  static const pilotOnboarding = '$tenantsCurrent/pilot-onboarding';
  static const pilotOnboardingDismiss = '$pilotOnboarding/dismiss';

  // Pilot feedback
  static const feedback = '$_v1/feedback';

  // Bulk CSV import
  static const importsParticipantsPreview = '$_v1/imports/participants/preview';
  static const importsParticipantsCommit = '$_v1/imports/participants/commit';
  static const importsWorkersPreview = '$_v1/imports/workers/preview';
  static const importsWorkersCommit = '$_v1/imports/workers/commit';

  // Public feature flags (no auth)
  static const publicFeatureFlags = '$_v1/public/feature-flags';

  /// Public trust metadata (AU residency claim when claimable).
  static const publicPlatformInfo = '$_v1/public/platform-info';

  // Subscription / notifications / branches / members
  static const subscription = '$_v1/subscription';
  static const notificationDevices = '$_v1/notifications/devices';
  static String notificationDevice(String token) =>
      '$notificationDevices/$token';
  static const notificationEvents = '$_v1/notifications/events';
  static const notificationSettings = '$_v1/notifications/settings';
  static const branches = '$_v1/branches';
  static const tenantMembers = '$_v1/tenant-members';
  static String tenantMember(String id) => '$tenantMembers/$id';
  static const tenantMembersAssignableRoles = '$tenantMembers/assignable-roles';

  /// Staff invite magic-link consume (public).
  static const authResetPassword = '$_v1/auth/reset_password';

  // SIL / roster of care (B3) + vacancy (B19)
  static const silHouses = '$_v1/sil/houses';
  static String silHouse(String id) => '$silHouses/$id';
  static String silHouseOverlay(String id) => '${silHouse(id)}/overlay';
  static String silHouseFillVacancy(String id) =>
      '${silHouse(id)}/fill-vacancy';
  static String silHouseMembers(String id) => '${silHouse(id)}/members';
  static String silHouseRocBlocks(String id) => '${silHouse(id)}/roc-blocks';
  static String silHouseCompatRules(String id) =>
      '${silHouse(id)}/compat-rules';
  static String silHouseCompatRule(String houseId, String ruleId) =>
      '${silHouseCompatRules(houseId)}/$ruleId';
  // SIL Module 5A (house evidence)
  static String silHouseModule5aDocuments(String houseId) =>
      '${silHouse(houseId)}/module-5a/documents';
  static String silHouseModule5aDocument(String houseId, String id) =>
      '${silHouseModule5aDocuments(houseId)}/$id';
  static String silHouseModule5aDecisions(String houseId) =>
      '${silHouse(houseId)}/module-5a/decisions';
  static String silHouseModule5aEvidence(String houseId) =>
      '${silHouse(houseId)}/module-5a-evidence';
  static String jobSilHouse(String jobId) => '$_v1/sil/jobs/$jobId/house';
  static String tenantContractorCompetencies(String contractorId) =>
      '$_v1/tenants/current/contractors/$contractorId/competencies';
  static String tenantContractorCompetency(
    String contractorId,
    String skillCode,
  ) => '${tenantContractorCompetencies(contractorId)}/$skillCode';
}
