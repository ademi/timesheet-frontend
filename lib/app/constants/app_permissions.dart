/// RBAC permission keys for DOMAIN_V2 (JWT `permissions` claim).
///
/// Catalog: docs/migration/phase1/app-permissions-catalog.md
abstract final class AppPermissions {
  AppPermissions._();

  static const authSession = 'auth.session';

  static const tenantsRead = 'tenants.read';
  static const tenantsManage = 'tenants.manage';

  static const tenantMembersRead = 'tenant_members.read';
  static const tenantMembersManage = 'tenant_members.manage';

  static const contractorsRead = 'contractors.read';
  static const contractorsInvite = 'contractors.invite';
  static const contractorsApprove = 'contractors.approve';
  static const contractorsManage = 'contractors.manage';
  static const contractorsDocsRead = 'contractors.docs.read';

  static const clientsRead = 'clients.read';
  static const clientsManage = 'clients.manage';
  static const clientsTypesRead = 'clients.types.read';
  static const clientsProfileManage = 'clients.profile.manage';
  static const clientsLegalAccept = 'clients.legal.accept';
  static const clientsDocsManage = 'clients.docs.manage';
  static const clientsDocsShare = 'clients.docs.share';
  static const clientsReadinessRead = 'clients.readiness.read';

  static const jobsRead = 'jobs.read';
  static const jobsManage = 'jobs.manage';

  static const visitsRead = 'visits.read';
  static const visitsManage = 'visits.manage';
  static const visitsCheckIn = 'visits.check_in';
  static const visitsComplete = 'visits.complete';

  static const shiftsRead = 'shifts.read';
  static const shiftsManage = 'shifts.manage';
  static const shiftsClaim = 'shifts.claim';

  static const documentsUpload = 'documents.upload';

  static const paymentsView = 'payments.view';
  static const paymentsManage = 'payments.manage';
  static const paymentsViewOwn = 'payments.view_own';

  /// Connect / disconnect / catalogues / mappings for optional Xero export.
  static const integrationsXeroManage = 'integrations.xero.manage';

  static const attendanceAdjust = 'attendance.adjust';

  /// Amend notes / times on visits that are already paid or invoice-exported.
  static const visitsAmendBilled = 'visits.amend_billed';

  static const notificationsReceive = 'notifications.receive';
  static const notificationsManage = 'notifications.manage';

  static const contractorScheduleManage = 'contractor.schedule.manage';

  static const branchesRead = 'branches.read';
  static const branchesManage = 'branches.manage';

  static const auditView = 'audit.view';
  static const rbacManage = 'rbac.manage';

  /// Subscription landing page — do not build Flutter subscription UI.
  static const subscriptionView = 'subscription.view';
  static const subscriptionManage = 'subscription.manage';

  /// NDIS invoice export (plan-manager CSV): list/get/download vs create/void.
  static const billingView = 'billing.view';
  static const billingManage = 'billing.manage';

  static const credentialsRead = 'credentials.read';
  static const credentialsManage = 'credentials.manage';
  static const credentialsReview = 'credentials.review';
  static const credentialsSourceRead = 'credentials.source.read';

  static const complianceLegalRead = 'compliance.legal.read';
  static const complianceLegalAccept = 'compliance.legal.accept';
  static const complianceConsentManage = 'compliance.consent.manage';
  static const complianceRightsManage = 'compliance.rights.manage';
  static const complianceIncidentsManage = 'compliance.incidents.manage';
  static const complianceAuditView = 'compliance.audit.view';

  /// Append-only domain audit trail (`GET /v1/audit/domain-events`).
  static const auditDomainView = 'audit.domain.view';

  /// NDIS Quality & Safeguards registers (separate from OAIC NDB).
  static const qualityIncidentsRead = 'quality.incidents.read';
  static const qualityIncidentsManage = 'quality.incidents.manage';
  static const qualityComplaintsRead = 'quality.complaints.read';
  static const qualityComplaintsManage = 'quality.complaints.manage';
  static const qualityRiskRead = 'quality.risk.read';
  static const qualityRiskManage = 'quality.risk.manage';
  static const qualityRpRead = 'quality.rp.read';
  static const qualityRpManage = 'quality.rp.manage';
  static const qualityPoliciesRead = 'quality.policies.read';
  static const qualityPoliciesManage = 'quality.policies.manage';
  static const qualityAuditPacksExport = 'quality.audit_packs.export';

  /// 7-year retention policies / archived records (read).
  static const complianceRetentionRead = 'compliance.retention.read';

  /// Place / release legal holds on retained records.
  static const complianceRetentionManage = 'compliance.retention.manage';

  /// Training matrix, records, supervision, gap report.
  static const workforceTrainingRead = 'workforce.training.read';
  static const workforceTrainingManage = 'workforce.training.manage';

  /// Pilot feedback (event-demo gaps).
  static const feedbackSubmit = 'feedback.submit';
  static const feedbackRead = 'feedback.read';

  /// Superuser — UI gates treat as all permissions (mirror backend).
  static const platformAdmin = 'platform.admin';

  /// Read access to Settings → Audit constants & Practice Standards.
  static const List<String> auditConfigReadAnyOf = [
    tenantsRead,
    tenantsManage,
    qualityPoliciesRead,
    qualityPoliciesManage,
    auditDomainView,
  ];

  /// Read access to Settings → Key personnel suitability register.
  static const List<String> keyPersonnelReadAnyOf = [
    tenantsRead,
    tenantsManage,
    qualityPoliciesRead,
    qualityPoliciesManage,
  ];

  /// Any permission that unlocks the Quality & Compliance hub / nav item.
  static const List<String> qualityComplianceHubAnyOf = [
    credentialsReview,
    complianceRightsManage,
    complianceIncidentsManage,
    complianceAuditView,
    auditDomainView,
    qualityIncidentsRead,
    qualityIncidentsManage,
    qualityComplaintsRead,
    qualityComplaintsManage,
    qualityRiskRead,
    qualityRiskManage,
    qualityRpRead,
    qualityRpManage,
    qualityPoliciesRead,
    qualityPoliciesManage,
    qualityAuditPacksExport,
    complianceRetentionRead,
    workforceTrainingRead,
    workforceTrainingManage,
  ];
}
