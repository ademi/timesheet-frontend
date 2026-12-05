import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/constants/api_paths.dart';
import '../../../../core/errors/app_failure.dart';
import '../models/audit_pack_models.dart';
import '../models/domain_audit_event_models.dart';
import '../models/retention_models.dart';

/// Remote for `/v1/quality/*`, domain audit trail, and retention APIs.
class QualityRemoteDataSource {
  QualityRemoteDataSource({required Dio authenticatedDio})
    : _dio = authenticatedDio;

  final Dio _dio;

  static String newIdempotencyKey(String hint) {
    final safe = hint.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return 'fe-$safe-${DateTime.now().toUtc().microsecondsSinceEpoch}';
  }

  static String _isoDate(DateTime d) {
    final local = DateTime(d.year, d.month, d.day);
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Future<Map<String, dynamic>> getConfig() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiPaths.qualityConfig);
      return Map<String, dynamic>.from(res.data ?? const {});
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<DomainAuditEventPage> listDomainEvents({
    String? entityType,
    String? entityId,
    String? actorUserId,
    DateTime? from,
    DateTime? to,
    bool? isBackfilled,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiPaths.auditDomainEvents,
        queryParameters: {
          if (entityType != null && entityType.trim().isNotEmpty)
            'entity_type': entityType.trim(),
          if (entityId != null && entityId.trim().isNotEmpty)
            'entity_id': entityId.trim(),
          if (actorUserId != null && actorUserId.trim().isNotEmpty)
            'actor_user_id': actorUserId.trim(),
          if (from != null) 'from': from.toUtc().toIso8601String(),
          if (to != null) 'to': to.toUtc().toIso8601String(),
          if (isBackfilled != null) 'is_backfilled': isBackfilled,
          'limit': limit,
          'offset': offset,
        },
      );
      return DomainAuditEventPage.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> exportDomainEventsCsv({
    String? entityType,
    String? entityId,
    String? actorUserId,
    DateTime? from,
    DateTime? to,
    bool? isBackfilled,
  }) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.auditDomainEvents,
        queryParameters: {
          'format': 'csv',
          if (entityType != null && entityType.trim().isNotEmpty)
            'entity_type': entityType.trim(),
          if (entityId != null && entityId.trim().isNotEmpty)
            'entity_id': entityId.trim(),
          if (actorUserId != null && actorUserId.trim().isNotEmpty)
            'actor_user_id': actorUserId.trim(),
          if (from != null) 'from': from.toUtc().toIso8601String(),
          if (to != null) 'to': to.toUtc().toIso8601String(),
          if (isBackfilled != null) 'is_backfilled': isBackfilled,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty CSV response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<RetentionPolicyOut>> listRetentionPolicies() async {
    try {
      final res = await _dio.get<dynamic>(ApiPaths.retentionPolicies);
      final raw = res.data;
      final list = raw is List
          ? raw
          : (raw is Map ? (raw['items'] ?? raw['policies'] ?? const []) : const []);
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) => RetentionPolicyOut.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<LegalHoldOut>> listLegalHolds({
    bool? activeOnly,
    String? scopeType,
    String? scopeId,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.legalHolds,
        queryParameters: {
          if (activeOnly != null) 'active_only': activeOnly,
          if (scopeType != null && scopeType.isNotEmpty) 'scope_type': scopeType,
          if (scopeId != null && scopeId.isNotEmpty) 'scope_id': scopeId,
        },
      );
      final raw = res.data;
      final list = raw is List
          ? raw
          : (raw is Map ? (raw['items'] ?? raw['holds'] ?? const []) : const []);
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) => LegalHoldOut.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<LegalHoldOut> createLegalHold({
    required String scopeType,
    required String scopeId,
    required String reason,
    DateTime? reviewAt,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.legalHolds,
        data: {
          'scope_type': scopeType,
          'scope_id': scopeId,
          'reason': reason,
          if (reviewAt != null) 'review_at': reviewAt.toUtc().toIso8601String(),
        },
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty response for create legal hold',
          presentation: AppFailurePresentation.toast,
        );
      }
      return LegalHoldOut.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<LegalHoldOut> releaseLegalHold(
    String id, {
    String? releaseNote,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.legalHoldRelease(id),
        data: {
          if (releaseNote != null && releaseNote.trim().isNotEmpty)
            'release_note': releaseNote.trim(),
        },
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty response for release legal hold',
          presentation: AppFailurePresentation.toast,
        );
      }
      return LegalHoldOut.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<ArchivedRecordsPage> listArchivedRecords({
    String? recordType,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.archivedRecords,
        queryParameters: {
          if (recordType != null && recordType.isNotEmpty)
            'record_type': recordType,
          'limit': limit,
          'offset': offset,
        },
      );
      return ArchivedRecordsPage.fromJson(res.data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<AuditPackOut>> listAuditPacks({
    String? scopeType,
    String? scopeId,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityAuditPacks,
        queryParameters: {
          if (scopeType != null && scopeType.isNotEmpty) 'scope_type': scopeType,
          if (scopeId != null && scopeId.isNotEmpty) 'scope_id': scopeId,
          'limit': limit,
          'offset': offset,
        },
      );
      final raw = res.data;
      final list = raw is List
          ? raw
          : (raw is Map ? (raw['items'] ?? const []) : const []);
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) => AuditPackOut.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<AuditPackOut> createAuditPack({
    required String scopeType,
    required String scopeId,
    required DateTime dateFrom,
    required DateTime dateTo,
    String? idempotencyKey,
  }) async {
    try {
      final key = idempotencyKey ?? newIdempotencyKey('audit-pack');
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityAuditPacks,
        data: {
          'scope_type': scopeType,
          'scope_id': scopeId,
          'date_from': _isoDate(dateFrom),
          'date_to': _isoDate(dateTo),
        },
        options: Options(headers: {'Idempotency-Key': key}),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty response for create audit pack',
          presentation: AppFailurePresentation.toast,
        );
      }
      return AuditPackOut.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<AuditPackOut> getAuditPack(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiPaths.qualityAuditPack(id),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty response for audit pack',
          presentation: AppFailurePresentation.toast,
        );
      }
      return AuditPackOut.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> downloadAuditPack(String id) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.qualityAuditPackDownload(id),
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty audit pack download',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }
}
