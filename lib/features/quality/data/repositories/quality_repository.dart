import 'dart:typed_data';

import '../datasources/quality_remote_datasource.dart';
import '../models/audit_pack_models.dart';
import '../models/domain_audit_event_models.dart';
import '../models/retention_models.dart';

/// Quality / QMS repository — config, audit trail, retention, evidence packs.
class QualityRepository {
  QualityRepository({required QualityRemoteDataSource remote}) : _remote = remote;

  final QualityRemoteDataSource _remote;

  Future<Map<String, dynamic>> getConfig() => _remote.getConfig();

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
}
