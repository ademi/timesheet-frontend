/// `docs.documents.owner_type` values accepted by `POST /v1/documents/upload-url`.
///
/// Existing operational types plus QMS / audit types from BE-0.
abstract final class DocumentOwnerTypes {
  DocumentOwnerTypes._();

  // Existing
  static const contractor = 'contractor';
  static const client = 'client';
  static const job = 'job';
  static const visit = 'visit';
  static const formSubmission = 'form_submission';

  // QMS / audit (tenant-scoped)
  static const tenant = 'tenant';
  static const silHouse = 'sil_house';
  static const ndisIncident = 'ndis_incident';
  static const complaint = 'complaint';
  static const riskItem = 'risk_item';
  static const ciAction = 'ci_action';
  static const trainingRecord = 'training_record';
  static const supervisionLog = 'supervision_log';
  static const restrictivePractice = 'restrictive_practice';
  static const emergencyPlan = 'emergency_plan';
  static const auditPack = 'audit_pack';
  static const cap = 'cap';
  static const policy = 'policy';

  /// Owner types that should stream via authenticated `/content` (not signed URL).
  static const Set<String> preferContentProxy = {
    tenant,
    silHouse,
    ndisIncident,
    complaint,
    riskItem,
    ciAction,
    trainingRecord,
    supervisionLog,
    restrictivePractice,
    emergencyPlan,
    auditPack,
    cap,
    policy,
  };

  static bool usesContentProxy(String ownerType) =>
      preferContentProxy.contains(ownerType);
}
