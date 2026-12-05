import 'dart:typed_data';

import '../datasources/quality_remote_datasource.dart';
import '../models/audit_pack_models.dart';
import '../models/complaint_models.dart';
import '../models/domain_audit_event_models.dart';
import '../models/ndis_incident_models.dart';
import '../models/quality_config_models.dart';
import '../models/retention_models.dart';
import '../models/risk_ci_models.dart';
import '../models/training_models.dart';

/// Quality / QMS repository — config, audit trail, retention, evidence packs, QMS registers.
class QualityRepository {
  QualityRepository({required QualityRemoteDataSource remote}) : _remote = remote;

  final QualityRemoteDataSource _remote;

  /// Raw config map (kept for light consumers such as incident disclaimer copy).
  Future<Map<String, dynamic>> getConfig() => _remote.getConfig();

  // --- Tenant config + Practice Standards (FE-4.1) -------------------------

  Future<QualityConfigOut> getQualityConfig() => _remote.getQualityConfig();

  Future<QualityConfigOut> patchQualityConfig(Map<String, dynamic> body) =>
      _remote.patchQualityConfig(body);

  Future<List<PracticeStandardOut>> listStandards({
    String? frameworkCode,
    String? domain,
    String? module,
    bool? active,
    int limit = 500,
    int offset = 0,
  }) => _remote.listStandards(
    frameworkCode: frameworkCode,
    domain: domain,
    module: module,
    active: active,
    limit: limit,
    offset: offset,
  );

  Future<PracticeStandardOut> createStandard(Map<String, dynamic> body) =>
      _remote.createStandard(body);

  Future<PracticeStandardOut> patchStandard(
    String id,
    Map<String, dynamic> body,
  ) => _remote.patchStandard(id, body);

  Future<List<EvidenceMappingOut>> listStandardMappings({
    String? standardId,
    String? recordType,
    int limit = 500,
    int offset = 0,
  }) => _remote.listStandardMappings(
    standardId: standardId,
    recordType: recordType,
    limit: limit,
    offset: offset,
  );

  Future<EvidenceMappingOut> createStandardMapping(
    Map<String, dynamic> body,
  ) => _remote.createStandardMapping(body);

  Future<EvidenceMappingOut> patchStandardMapping(
    String id,
    Map<String, dynamic> body,
  ) => _remote.patchStandardMapping(id, body);

  Future<DomainAuditEventPage> listDomainEvents({
    String? entityType,
    String? entityId,
    String? actorUserId,
    DateTime? from,
    DateTime? to,
    bool? isBackfilled,
    int limit = 50,
    int offset = 0,
  }) =>
      _remote.listDomainEvents(
        entityType: entityType,
        entityId: entityId,
        actorUserId: actorUserId,
        from: from,
        to: to,
        isBackfilled: isBackfilled,
        limit: limit,
        offset: offset,
      );

  Future<Uint8List> exportDomainEventsCsv({
    String? entityType,
    String? entityId,
    String? actorUserId,
    DateTime? from,
    DateTime? to,
    bool? isBackfilled,
  }) =>
      _remote.exportDomainEventsCsv(
        entityType: entityType,
        entityId: entityId,
        actorUserId: actorUserId,
        from: from,
        to: to,
        isBackfilled: isBackfilled,
      );

  Future<List<RetentionPolicyOut>> listRetentionPolicies() =>
      _remote.listRetentionPolicies();

  Future<List<LegalHoldOut>> listLegalHolds({
    bool? activeOnly,
    String? scopeType,
    String? scopeId,
  }) =>
      _remote.listLegalHolds(
        activeOnly: activeOnly,
        scopeType: scopeType,
        scopeId: scopeId,
      );

  Future<LegalHoldOut> createLegalHold({
    required String scopeType,
    required String scopeId,
    required String reason,
    DateTime? reviewAt,
  }) =>
      _remote.createLegalHold(
        scopeType: scopeType,
        scopeId: scopeId,
        reason: reason,
        reviewAt: reviewAt,
      );

  Future<LegalHoldOut> releaseLegalHold(String id, {String? releaseNote}) =>
      _remote.releaseLegalHold(id, releaseNote: releaseNote);

  Future<ArchivedRecordsPage> listArchivedRecords({
    String? recordType,
    int limit = 50,
    int offset = 0,
  }) =>
      _remote.listArchivedRecords(
        recordType: recordType,
        limit: limit,
        offset: offset,
      );

  Future<List<AuditPackOut>> listAuditPacks({
    String? scopeType,
    String? scopeId,
    int limit = 50,
    int offset = 0,
  }) =>
      _remote.listAuditPacks(
        scopeType: scopeType,
        scopeId: scopeId,
        limit: limit,
        offset: offset,
      );

  Future<AuditPackOut> createAuditPack({
    required String scopeType,
    required String scopeId,
    required DateTime dateFrom,
    required DateTime dateTo,
    String? idempotencyKey,
  }) =>
      _remote.createAuditPack(
        scopeType: scopeType,
        scopeId: scopeId,
        dateFrom: dateFrom,
        dateTo: dateTo,
        idempotencyKey: idempotencyKey,
      );

  Future<AuditPackOut> getAuditPack(String id) => _remote.getAuditPack(id);

  Future<Uint8List> downloadAuditPack(String id) =>
      _remote.downloadAuditPack(id);

  // --- NDIS incidents -------------------------------------------------------

  Future<List<NdisIncidentOut>> listIncidents({
    String? status,
    String? category,
    bool? isReportable,
    String? clientId,
    String? contractorId,
    DateTime? dateFrom,
    DateTime? dateTo,
    int limit = 50,
    int offset = 0,
  }) =>
      _remote.listIncidents(
        status: status,
        category: category,
        isReportable: isReportable,
        clientId: clientId,
        contractorId: contractorId,
        dateFrom: dateFrom,
        dateTo: dateTo,
        limit: limit,
        offset: offset,
      );

  Future<NdisIncidentTrendsOut> getIncidentTrends({
    DateTime? dateFrom,
    DateTime? dateTo,
  }) =>
      _remote.getIncidentTrends(dateFrom: dateFrom, dateTo: dateTo);

  Future<NdisIncidentOut> getIncident(String id) => _remote.getIncident(id);

  Future<NdisIncidentOut> createIncident(Map<String, dynamic> body) =>
      _remote.createIncident(body);

  Future<NdisIncidentOut> patchIncident(String id, Map<String, dynamic> body) =>
      _remote.patchIncident(id, body);

  Future<NdisIncidentActionOut> createIncidentAction(
    String incidentId,
    Map<String, dynamic> body,
  ) =>
      _remote.createIncidentAction(incidentId, body);

  Future<NdisIncidentActionOut> patchIncidentAction(
    String incidentId,
    String actionId,
    Map<String, dynamic> body,
  ) =>
      _remote.patchIncidentAction(incidentId, actionId, body);

  Future<NdisIncidentOut> closeIncident(String id) =>
      _remote.closeIncident(id);

  Future<Uint8List> downloadIncidentPdf(String id) =>
      _remote.downloadIncidentPdf(id);

  Future<NdisIncidentOut> createContractorIncident(Map<String, dynamic> body) =>
      _remote.createContractorIncident(body);

  // --- Complaints -----------------------------------------------------------

  Future<List<ComplaintOut>> listComplaints({
    String? status,
    String? clientId,
    int limit = 50,
    int offset = 0,
  }) =>
      _remote.listComplaints(
        status: status,
        clientId: clientId,
        limit: limit,
        offset: offset,
      );

  Future<ComplaintOut> getComplaint(String id) => _remote.getComplaint(id);

  Future<ComplaintOut> createComplaint(Map<String, dynamic> body) =>
      _remote.createComplaint(body);

  Future<ComplaintOut> patchComplaint(String id, Map<String, dynamic> body) =>
      _remote.patchComplaint(id, body);

  Future<Uint8List> exportComplaints({String format = 'csv'}) =>
      _remote.exportComplaints(format: format);

  Future<ComplaintOut> createContractorComplaint(Map<String, dynamic> body) =>
      _remote.createContractorComplaint(body);

  // --- Risk / CI / Internal audits -----------------------------------------

  Future<List<OrgRiskOut>> listRisks({
    bool? overdueReview,
    String? status,
    int limit = 50,
    int offset = 0,
  }) =>
      _remote.listRisks(
        overdueReview: overdueReview,
        status: status,
        limit: limit,
        offset: offset,
      );

  Future<OrgRiskOut> createRisk(Map<String, dynamic> body) =>
      _remote.createRisk(body);

  Future<OrgRiskOut> patchRisk(String id, Map<String, dynamic> body) =>
      _remote.patchRisk(id, body);

  Future<Uint8List> exportRisks({String format = 'csv'}) =>
      _remote.exportRisks(format: format);

  Future<List<CiActionOut>> listCiActions({
    bool? overdue,
    String? sourceType,
    String? status,
    int limit = 50,
    int offset = 0,
  }) =>
      _remote.listCiActions(
        overdue: overdue,
        sourceType: sourceType,
        status: status,
        limit: limit,
        offset: offset,
      );

  Future<CiActionOut> createCiAction(Map<String, dynamic> body) =>
      _remote.createCiAction(body);

  Future<CiActionOut> patchCiAction(String id, Map<String, dynamic> body) =>
      _remote.patchCiAction(id, body);

  Future<Uint8List> exportCiActions({String format = 'csv'}) =>
      _remote.exportCiActions(format: format);

  Future<List<InternalAuditOut>> listInternalAudits({
    String? status,
    int limit = 50,
    int offset = 0,
  }) =>
      _remote.listInternalAudits(
        status: status,
        limit: limit,
        offset: offset,
      );

  Future<InternalAuditOut> createInternalAudit(Map<String, dynamic> body) =>
      _remote.createInternalAudit(body);

  Future<InternalAuditOut> patchInternalAudit(
    String id,
    Map<String, dynamic> body,
  ) =>
      _remote.patchInternalAudit(id, body);

  Future<Uint8List> exportInternalAudits({String format = 'csv'}) =>
      _remote.exportInternalAudits(format: format);

  // --- Workforce training & supervision (FE-4.2) ---------------------------

  Future<List<TrainingMatrixRowOut>> listTrainingMatrix({
    String? roleId,
    int limit = 500,
    int offset = 0,
  }) => _remote.listTrainingMatrix(
    roleId: roleId,
    limit: limit,
    offset: offset,
  );

  Future<TrainingMatrixRowOut> createTrainingMatrixItem(
    Map<String, dynamic> body,
  ) => _remote.createTrainingMatrixItem(body);

  Future<TrainingMatrixRowOut> patchTrainingMatrixItem(
    String id,
    Map<String, dynamic> body,
  ) => _remote.patchTrainingMatrixItem(id, body);

  Future<void> deleteTrainingMatrixItem(String id) =>
      _remote.deleteTrainingMatrixItem(id);

  Future<List<TrainingRecordOut>> listTrainingRecords({
    String? contractorId,
    String? topic,
    String? status,
    int limit = 200,
    int offset = 0,
  }) => _remote.listTrainingRecords(
    contractorId: contractorId,
    topic: topic,
    status: status,
    limit: limit,
    offset: offset,
  );

  Future<TrainingRecordOut> createTrainingRecord(Map<String, dynamic> body) =>
      _remote.createTrainingRecord(body);

  Future<TrainingRecordOut> patchTrainingRecord(
    String id,
    Map<String, dynamic> body,
  ) => _remote.patchTrainingRecord(id, body);

  Future<List<TrainingGapOut>> listTrainingGaps({
    String? contractorId,
    String? roleId,
    String? topic,
  }) => _remote.listTrainingGaps(
    contractorId: contractorId,
    roleId: roleId,
    topic: topic,
  );

  Future<Uint8List> exportTrainingGapsCsv({
    String? contractorId,
    String? roleId,
    String? topic,
  }) => _remote.exportTrainingGapsCsv(
    contractorId: contractorId,
    roleId: roleId,
    topic: topic,
  );

  Future<List<SupervisionSessionOut>> listSupervisionSessions({
    String? contractorId,
    int limit = 200,
    int offset = 0,
  }) => _remote.listSupervisionSessions(
    contractorId: contractorId,
    limit: limit,
    offset: offset,
  );

  Future<SupervisionSessionOut> createSupervisionSession(
    Map<String, dynamic> body,
  ) => _remote.createSupervisionSession(body);

  Future<SupervisionSessionOut> patchSupervisionSession(
    String id,
    Map<String, dynamic> body,
  ) => _remote.patchSupervisionSession(id, body);
}
