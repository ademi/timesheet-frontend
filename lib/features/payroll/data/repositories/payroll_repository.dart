import '../../../quality/data/models/audit_countdown_models.dart';
import '../datasources/payroll_remote_datasource.dart';
import '../models/payroll_models.dart';

class PayrollRepository {
  PayrollRepository({required PayrollRemoteDataSource remote})
    : _remote = remote;

  final PayrollRemoteDataSource _remote;

  Future<List<EngagementRateOut>> listRates(String engagementId) =>
      _remote.listRates(engagementId);

  Future<EngagementRateOut> createRate(
    String engagementId,
    EngagementRateCreateRequest body,
  ) => _remote.createRate(engagementId, body);

  Future<EngagementRateOut> patchRate(
    String rateId, {
    String? effectiveTo,
    RateBands? bands,
  }) => _remote.patchRate(rateId, effectiveTo: effectiveTo, bands: bands);

  Future<List<PaymentBatchOut>> listBatches({String? status}) =>
      _remote.listBatches(status: status);

  Future<PaymentBatchOut> createBatch(
    PaymentBatchCreateRequest body, {
    required String idempotencyKey,
  }) => _remote.createBatch(body, idempotencyKey: idempotencyKey);

  Future<PaymentBatchOut> postBatch(String id) => _remote.postBatch(id);

  Future<PaymentBatchOut> voidBatch(String id) => _remote.voidBatch(id);

  Future<TenantSettingsOut> getTenant(String tenantId) =>
      _remote.getTenant(tenantId);

  Future<AuditCountdownOut> getAuditCountdown({DateTime? asOf}) =>
      _remote.getAuditCountdown(asOf: asOf);

  Future<TenantSettingsOut> patchTenant(
    String tenantId, {
    String? timezone,
    String? publicHolidayJurisdiction,
    String? geofenceOutsidePolicy,
    String? providerAbn,
    String? ndisProviderRegistrationStatus,
    String? defaultProgressNoteTemplateId,
    bool setDefaultProgressNoteTemplate = false,
    String? ndisRegistrationNumber,
    bool setNdisRegistrationNumber = false,
    String? ndisAuditType,
    bool setNdisAuditType = false,
    String? registrationStartDate,
    bool setRegistrationStartDate = false,
    String? registrationExpiryDate,
    bool setRegistrationExpiryDate = false,
    String? midtermAuditDueDate,
    bool setMidtermAuditDueDate = false,
    String? recertificationDueDate,
    bool setRecertificationDueDate = false,
    String? approvedAuditorName,
    bool setApprovedAuditorName = false,
    List<String>? registeredGroups,
    bool setRegisteredGroups = false,
  }) => _remote.patchTenant(
    tenantId,
    timezone: timezone,
    publicHolidayJurisdiction: publicHolidayJurisdiction,
    geofenceOutsidePolicy: geofenceOutsidePolicy,
    providerAbn: providerAbn,
    ndisProviderRegistrationStatus: ndisProviderRegistrationStatus,
    defaultProgressNoteTemplateId: defaultProgressNoteTemplateId,
    setDefaultProgressNoteTemplate: setDefaultProgressNoteTemplate,
    ndisRegistrationNumber: ndisRegistrationNumber,
    setNdisRegistrationNumber: setNdisRegistrationNumber,
    ndisAuditType: ndisAuditType,
    setNdisAuditType: setNdisAuditType,
    registrationStartDate: registrationStartDate,
    setRegistrationStartDate: setRegistrationStartDate,
    registrationExpiryDate: registrationExpiryDate,
    setRegistrationExpiryDate: setRegistrationExpiryDate,
    midtermAuditDueDate: midtermAuditDueDate,
    setMidtermAuditDueDate: setMidtermAuditDueDate,
    recertificationDueDate: recertificationDueDate,
    setRecertificationDueDate: setRecertificationDueDate,
    approvedAuditorName: approvedAuditorName,
    setApprovedAuditorName: setApprovedAuditorName,
    registeredGroups: registeredGroups,
    setRegisteredGroups: setRegisteredGroups,
  );
}
