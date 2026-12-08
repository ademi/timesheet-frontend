import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/constants/api_paths.dart';
import '../../../../core/errors/app_failure.dart';
import '../models/audit_cycle_models.dart';
import '../models/audit_pack_models.dart';
import '../models/commission_notification_models.dart';
import '../models/complaint_models.dart';
import '../models/domain_audit_event_models.dart';
import '../models/emergency_plan_models.dart';
import '../models/key_personnel_models.dart';
import '../models/ndis_incident_models.dart';
import '../models/policy_models.dart';
import '../models/quality_config_models.dart';
import '../models/restrictive_practice_models.dart';
import '../models/retention_models.dart';
import '../models/risk_ci_models.dart';
import '../models/training_models.dart';

/// Remote for `/v1/quality/*`, domain audit trail, and retention APIs.
class QualityRemoteDataSource {
  /// [plainDio] is used for unauthenticated public calls (external auditor
  /// share). When omitted, public calls fall back to [authenticatedDio].
  QualityRemoteDataSource({required Dio authenticatedDio, Dio? plainDio})
    : _dio = authenticatedDio,
      _plainDio = plainDio;

  final Dio _dio;
  final Dio? _plainDio;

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

  // --- Tenant config + Practice Standards (FE-4.1) -------------------------

  Future<QualityConfigOut> getQualityConfig() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiPaths.qualityConfig);
      return QualityConfigOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  /// PATCH tenant overrides. Keys mapped to `null` clear the override.
  Future<QualityConfigOut> patchQualityConfig(Map<String, dynamic> body) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityConfig,
        data: body,
      );
      return QualityConfigOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<PracticeStandardOut>> listStandards({
    String? frameworkCode,
    String? domain,
    String? module,
    bool? active,
    int limit = 500,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityStandards,
        queryParameters: {
          if (frameworkCode != null && frameworkCode.isNotEmpty)
            'framework_code': frameworkCode,
          if (domain != null && domain.isNotEmpty) 'domain': domain,
          if (module != null && module.isNotEmpty) 'module': module,
          if (active != null) 'active': active,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, PracticeStandardOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<PracticeStandardOut> createStandard(Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityStandards,
        data: body,
      );
      return PracticeStandardOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<PracticeStandardOut> patchStandard(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityStandard(id),
        data: body,
      );
      return PracticeStandardOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<EvidenceMappingOut>> listStandardMappings({
    String? standardId,
    String? recordType,
    int limit = 500,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityStandardsMappings,
        queryParameters: {
          if (standardId != null && standardId.isNotEmpty)
            'standard_id': standardId,
          if (recordType != null && recordType.isNotEmpty)
            'record_type': recordType,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, EvidenceMappingOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<EvidenceMappingOut> createStandardMapping(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityStandardsMappings,
        data: body,
      );
      return EvidenceMappingOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<EvidenceMappingOut> patchStandardMapping(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityStandardsMapping(id),
        data: body,
      );
      return EvidenceMappingOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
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
      final list =
          raw is List
              ? raw
              : (raw is Map
                  ? (raw['items'] ?? raw['policies'] ?? const [])
                  : const []);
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
          if (scopeType != null && scopeType.isNotEmpty)
            'scope_type': scopeType,
          if (scopeId != null && scopeId.isNotEmpty) 'scope_id': scopeId,
        },
      );
      final raw = res.data;
      final list =
          raw is List
              ? raw
              : (raw is Map
                  ? (raw['items'] ?? raw['holds'] ?? const [])
                  : const []);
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
          if (scopeType != null && scopeType.isNotEmpty)
            'scope_type': scopeType,
          if (scopeId != null && scopeId.isNotEmpty) 'scope_id': scopeId,
          'limit': limit,
          'offset': offset,
        },
      );
      final raw = res.data;
      final list =
          raw is List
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
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityIncidents,
        queryParameters: {
          if (status != null && status.isNotEmpty) 'status': status,
          if (category != null && category.isNotEmpty) 'category': category,
          if (isReportable != null) 'is_reportable': isReportable,
          if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
          if (contractorId != null && contractorId.isNotEmpty)
            'contractor_id': contractorId,
          if (dateFrom != null) 'date_from': _isoDate(dateFrom),
          if (dateTo != null) 'date_to': _isoDate(dateTo),
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, NdisIncidentOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<NdisIncidentTrendsOut> getIncidentTrends({
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiPaths.qualityIncidentTrends,
        queryParameters: {
          if (dateFrom != null) 'date_from': _isoDate(dateFrom),
          if (dateTo != null) 'date_to': _isoDate(dateTo),
        },
      );
      return NdisIncidentTrendsOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<NdisIncidentOut> getIncident(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiPaths.qualityIncident(id),
      );
      return NdisIncidentOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<NdisIncidentOut> createIncident(Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityIncidents,
        data: body,
        options: Options(
          headers: {'Idempotency-Key': newIdempotencyKey('incident')},
        ),
      );
      return NdisIncidentOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<NdisIncidentOut> patchIncident(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityIncident(id),
        data: body,
      );
      return NdisIncidentOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<NdisIncidentActionOut> createIncidentAction(
    String incidentId,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityIncidentActions(incidentId),
        data: body,
      );
      return NdisIncidentActionOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<NdisIncidentActionOut> patchIncidentAction(
    String incidentId,
    String actionId,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityIncidentAction(incidentId, actionId),
        data: body,
      );
      return NdisIncidentActionOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<NdisIncidentOut> closeIncident(String id) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityIncidentClose(id),
      );
      return NdisIncidentOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> downloadIncidentPdf(String id) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.qualityIncidentPdf(id),
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty incident PDF',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<NdisIncidentOut> createContractorIncident(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.contractorMeIncidents,
        data: body,
        options: Options(
          headers: {'Idempotency-Key': newIdempotencyKey('worker-incident')},
        ),
      );
      return NdisIncidentOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  // --- Complaints -----------------------------------------------------------

  Future<List<ComplaintOut>> listComplaints({
    String? status,
    String? clientId,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityComplaints,
        queryParameters: {
          if (status != null && status.isNotEmpty) 'status': status,
          if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, ComplaintOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<ComplaintOut> getComplaint(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiPaths.qualityComplaint(id),
      );
      return ComplaintOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<ComplaintOut> createComplaint(Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityComplaints,
        data: body,
        options: Options(
          headers: {'Idempotency-Key': newIdempotencyKey('complaint')},
        ),
      );
      return ComplaintOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<ComplaintOut> patchComplaint(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityComplaint(id),
        data: body,
      );
      return ComplaintOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> exportComplaints({String format = 'csv'}) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.qualityComplaintsExport,
        queryParameters: {'format': format},
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty complaints export',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<ComplaintOut> createContractorComplaint(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.contractorMeComplaints,
        data: body,
        options: Options(
          headers: {'Idempotency-Key': newIdempotencyKey('worker-complaint')},
        ),
      );
      return ComplaintOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  // --- Emergency & disaster plans (FE-4.8) ---------------------------------

  Future<List<EmergencyPlanOut>> listEmergencyPlans({
    String? scope,
    String? scopeId,
    String? status,
    int limit = 100,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityEmergencyPlans,
        queryParameters: {
          if (scope != null && scope.isNotEmpty) 'scope': scope,
          if (scopeId != null && scopeId.isNotEmpty) 'scope_id': scopeId,
          if (status != null && status.isNotEmpty) 'status': status,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, EmergencyPlanOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<EmergencyPlanOut> getEmergencyPlan(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiPaths.qualityEmergencyPlan(id),
      );
      return EmergencyPlanOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<EmergencyPlanOut> createEmergencyPlan(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityEmergencyPlans,
        data: body,
        options: Options(
          headers: {'Idempotency-Key': newIdempotencyKey('emergency-plan')},
        ),
      );
      return EmergencyPlanOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<EmergencyPlanOut> patchEmergencyPlan(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityEmergencyPlan(id),
        data: body,
      );
      return EmergencyPlanOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<EmergencyPlanAckOut>> listEmergencyPlanAcks(String id) async {
    try {
      final res = await _dio.get<dynamic>(ApiPaths.qualityEmergencyPlanAck(id));
      return _mapList(res.data, EmergencyPlanAckOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<EmergencyPlanAckOut> createEmergencyPlanAck(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityEmergencyPlanAck(id),
        data: body,
        options: Options(
          headers: {'Idempotency-Key': newIdempotencyKey('emergency-ack')},
        ),
      );
      return EmergencyPlanAckOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  /// Worker self-acknowledgement.
  Future<EmergencyPlanAckOut> createContractorEmergencyPlanAck(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.contractorMeEmergencyPlanAck(id),
        data: body,
        options: Options(
          headers: {
            'Idempotency-Key': newIdempotencyKey('worker-emergency-ack'),
          },
        ),
      );
      return EmergencyPlanAckOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  /// Worker-home pending emergency plans (`auth.session` only).
  Future<List<EmergencyPlanOut>> listPendingEmergencyPlansForWorker({
    int limit = 100,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.contractorMeEmergencyPlansPending,
        queryParameters: {'limit': limit},
      );
      return _mapList(res.data, EmergencyPlanOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  // --- Risk / CI / Internal audits -----------------------------------------

  Future<List<OrgRiskOut>> listRisks({
    bool? overdueReview,
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityRisks,
        queryParameters: {
          if (overdueReview != null) 'overdue_review': overdueReview,
          if (status != null && status.isNotEmpty) 'status': status,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, OrgRiskOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<OrgRiskOut> createRisk(Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityRisks,
        data: body,
      );
      return OrgRiskOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<OrgRiskOut> patchRisk(String id, Map<String, dynamic> body) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityRisk(id),
        data: body,
      );
      return OrgRiskOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> exportRisks({String format = 'csv'}) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.qualityRisksExport,
        queryParameters: {'format': format},
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty risks export',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<CiActionOut>> listCiActions({
    bool? overdue,
    String? sourceType,
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityCiActions,
        queryParameters: {
          if (overdue != null) 'overdue': overdue,
          if (sourceType != null && sourceType.isNotEmpty)
            'source_type': sourceType,
          if (status != null && status.isNotEmpty) 'status': status,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, CiActionOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<CiActionOut> createCiAction(Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityCiActions,
        data: body,
      );
      return CiActionOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<CiActionOut> patchCiAction(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityCiAction(id),
        data: body,
      );
      return CiActionOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> exportCiActions({String format = 'csv'}) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.qualityCiActionsExport,
        queryParameters: {'format': format},
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty CI export',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<InternalAuditOut>> listInternalAudits({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityInternalAudits,
        queryParameters: {
          if (status != null && status.isNotEmpty) 'status': status,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, InternalAuditOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<InternalAuditOut> createInternalAudit(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityInternalAudits,
        data: body,
      );
      return InternalAuditOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<InternalAuditOut> patchInternalAudit(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityInternalAudit(id),
        data: body,
      );
      return InternalAuditOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> exportInternalAudits({String format = 'csv'}) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.qualityInternalAuditsExport,
        queryParameters: {'format': format},
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty internal audits export',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  // --- Workforce training & supervision (FE-4.2) ---------------------------

  Future<List<TrainingMatrixRowOut>> listTrainingMatrix({
    String? roleId,
    int limit = 500,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.workforceTrainingMatrix,
        queryParameters: {
          if (roleId != null && roleId.isNotEmpty)
            'risk_assessed_role_id': roleId,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, TrainingMatrixRowOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<TrainingMatrixRowOut> createTrainingMatrixItem(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.workforceTrainingMatrix,
        data: body,
      );
      return TrainingMatrixRowOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<TrainingMatrixRowOut> patchTrainingMatrixItem(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.workforceTrainingMatrixItem(id),
        data: body,
      );
      return TrainingMatrixRowOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<void> deleteTrainingMatrixItem(String id) async {
    try {
      await _dio.delete<dynamic>(ApiPaths.workforceTrainingMatrixItem(id));
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<TrainingRecordOut>> listTrainingRecords({
    String? contractorId,
    String? topic,
    String? status,
    int limit = 200,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.workforceTrainingRecords,
        queryParameters: {
          if (contractorId != null && contractorId.isNotEmpty)
            'contractor_id': contractorId,
          if (topic != null && topic.isNotEmpty) 'topic': topic,
          if (status != null && status.isNotEmpty) 'status': status,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, TrainingRecordOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<TrainingRecordOut> createTrainingRecord(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.workforceTrainingRecords,
        data: body,
      );
      return TrainingRecordOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<TrainingRecordOut> patchTrainingRecord(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.workforceTrainingRecord(id),
        data: body,
      );
      return TrainingRecordOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Map<String, dynamic> _gapQuery({
    String? contractorId,
    String? roleId,
    String? topic,
  }) => {
    if (contractorId != null && contractorId.isNotEmpty)
      'contractor_id': contractorId,
    if (roleId != null && roleId.isNotEmpty) 'risk_assessed_role_id': roleId,
    if (topic != null && topic.isNotEmpty) 'topic': topic,
  };

  Future<List<TrainingGapOut>> listTrainingGaps({
    String? contractorId,
    String? roleId,
    String? topic,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.workforceTrainingGaps,
        queryParameters: {
          'format': 'json',
          ..._gapQuery(
            contractorId: contractorId,
            roleId: roleId,
            topic: topic,
          ),
        },
      );
      return _mapList(res.data, TrainingGapOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> exportTrainingGapsCsv({
    String? contractorId,
    String? roleId,
    String? topic,
  }) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.workforceTrainingGaps,
        queryParameters: {
          'format': 'csv',
          ..._gapQuery(
            contractorId: contractorId,
            roleId: roleId,
            topic: topic,
          ),
        },
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty training gap export',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<SupervisionSessionOut>> listSupervisionSessions({
    String? contractorId,
    int limit = 200,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.workforceSupervisionSessions,
        queryParameters: {
          if (contractorId != null && contractorId.isNotEmpty)
            'contractor_id': contractorId,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, SupervisionSessionOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<SupervisionSessionOut> createSupervisionSession(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.workforceSupervisionSessions,
        data: body,
      );
      return SupervisionSessionOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<SupervisionSessionOut> patchSupervisionSession(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.workforceSupervisionSession(id),
        data: body,
      );
      return SupervisionSessionOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  // --- Restrictive practices / Module 2A (FE-4.6) --------------------------

  Future<List<RestrictivePracticeOut>> listRestrictivePractices({
    String? clientId,
    String? status,
    String? practiceType,
    int limit = 200,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityRestrictivePractices,
        queryParameters: {
          if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (practiceType != null && practiceType.isNotEmpty)
            'practice_type': practiceType,
          'limit': limit,
          'offset': offset,
        },
      );
      return _mapList(res.data, RestrictivePracticeOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<RestrictivePracticeOut> getRestrictivePractice(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiPaths.qualityRestrictivePractice(id),
      );
      return RestrictivePracticeOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<RestrictivePracticeOut> createRestrictivePractice(
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityRestrictivePractices,
        data: body,
      );
      return RestrictivePracticeOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<RestrictivePracticeOut> patchRestrictivePractice(
    String id,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.qualityRestrictivePractice(id),
        data: body,
      );
      return RestrictivePracticeOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<RestrictivePracticeUseOut>> listRestrictivePracticeUses(
    String practiceId, {
    int limit = 200,
    int offset = 0,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        ApiPaths.qualityRestrictivePracticeUses(practiceId),
        queryParameters: {'limit': limit, 'offset': offset},
      );
      return _mapList(res.data, RestrictivePracticeUseOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<RestrictivePracticeUseOut> createRestrictivePracticeUse(
    String practiceId,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiPaths.qualityRestrictivePracticeUses(practiceId),
        data: body,
        options: Options(
          headers: {'Idempotency-Key': newIdempotencyKey('rp-use')},
        ),
      );
      return RestrictivePracticeUseOut.fromJson(
        Map<String, dynamic>.from(res.data ?? const {}),
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Uint8List> downloadRestrictivePracticesMonthlyReport({
    required String month,
    String format = 'csv',
  }) async {
    try {
      final res = await _dio.get<List<int>>(
        ApiPaths.qualityRestrictivePracticesMonthlyReport,
        queryParameters: {'month': month, 'format': format},
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty monthly report',
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  // --- FE-5 shared helpers --------------------------------------------------

  Future<Uint8List> _getBytes(
    String path, {
    Map<String, dynamic>? query,
    required String emptyMessage,
    Dio? client,
    Map<String, dynamic>? headers,
  }) async {
    try {
      final res = await (client ?? _dio).get<List<int>>(
        path,
        queryParameters: query,
        options: Options(responseType: ResponseType.bytes, headers: headers),
      );
      final data = res.data;
      if (data == null) {
        throw AppFailure(
          code: 'unknown',
          message: emptyMessage,
          presentation: AppFailurePresentation.toast,
        );
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<Map<String, dynamic>> _sendMap(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    Dio? client,
  }) async {
    try {
      final res = await (client ?? _dio).request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(method: method, headers: headers),
      );
      final raw = res.data;
      return raw is Map ? Map<String, dynamic>.from(raw) : const {};
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<T>> _getList<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await _dio.get<dynamic>(path, queryParameters: query);
      return _mapList(res.data, fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  // --- Audit cycles / participants / sample size (FE-5.1) -------------------

  Future<List<AuditCycleOut>> listAuditCycles({
    String? auditType,
    String? status,
    int limit = 100,
    int offset = 0,
  }) => _getList(
    ApiPaths.qualityAuditCycles,
    AuditCycleOut.fromJson,
    query: {
      if (auditType != null && auditType.isNotEmpty) 'audit_type': auditType,
      if (status != null && status.isNotEmpty) 'status': status,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<AuditCycleOut> getAuditCycle(String id) async =>
      AuditCycleOut.fromJson(
        await _sendMap('GET', ApiPaths.qualityAuditCycle(id)),
      );

  Future<AuditCycleOut> createAuditCycle(Map<String, dynamic> body) async =>
      AuditCycleOut.fromJson(
        await _sendMap(
          'POST',
          ApiPaths.qualityAuditCycles,
          body: body,
          headers: {'Idempotency-Key': newIdempotencyKey('audit-cycle')},
        ),
      );

  Future<AuditCycleOut> patchAuditCycle(
    String id,
    Map<String, dynamic> body,
  ) async => AuditCycleOut.fromJson(
    await _sendMap('PATCH', ApiPaths.qualityAuditCycle(id), body: body),
  );

  Future<SampleSizeOut> getAuditCycleSampleSize(
    String id, {
    required int population,
  }) async => SampleSizeOut.fromJson(
    await _sendMap(
      'GET',
      ApiPaths.qualityAuditCycleSampleSize(id),
      query: {'population': population},
    ),
  );

  Future<List<AuditCycleParticipantOut>> listAuditCycleParticipants(
    String id, {
    int limit = 500,
    int offset = 0,
  }) => _getList(
    ApiPaths.qualityAuditCycleParticipants(id),
    AuditCycleParticipantOut.fromJson,
    query: {'limit': limit, 'offset': offset},
  );

  Future<AuditCycleParticipantOut> createAuditCycleParticipant(
    String id,
    Map<String, dynamic> body,
  ) async => AuditCycleParticipantOut.fromJson(
    await _sendMap(
      'POST',
      ApiPaths.qualityAuditCycleParticipants(id),
      body: body,
    ),
  );

  Future<AuditCycleParticipantOut> patchAuditCycleParticipant(
    String id,
    String participantId,
    Map<String, dynamic> body,
  ) async => AuditCycleParticipantOut.fromJson(
    await _sendMap(
      'PATCH',
      ApiPaths.qualityAuditCycleParticipant(id, participantId),
      body: body,
    ),
  );

  // --- CAPs (FE-5.2) --------------------------------------------------------

  Future<List<CapOut>> listCaps(
    String cycleId, {
    String? status,
    int limit = 200,
    int offset = 0,
  }) => _getList(
    ApiPaths.qualityAuditCycleCaps(cycleId),
    CapOut.fromJson,
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<CapOut> getCap(String cycleId, String capId) async => CapOut.fromJson(
    await _sendMap('GET', ApiPaths.qualityAuditCycleCap(cycleId, capId)),
  );

  Future<CapOut> createCap(String cycleId, Map<String, dynamic> body) async =>
      CapOut.fromJson(
        await _sendMap(
          'POST',
          ApiPaths.qualityAuditCycleCaps(cycleId),
          body: body,
          headers: {'Idempotency-Key': newIdempotencyKey('cap')},
        ),
      );

  Future<CapOut> patchCap(
    String cycleId,
    String capId,
    Map<String, dynamic> body,
  ) async => CapOut.fromJson(
    await _sendMap(
      'PATCH',
      ApiPaths.qualityAuditCycleCap(cycleId, capId),
      body: body,
    ),
  );

  Future<Uint8List> exportCaps(String cycleId, {String format = 'csv'}) =>
      _getBytes(
        ApiPaths.qualityAuditCycleCapsExport(cycleId),
        query: {'format': format},
        emptyMessage: 'Empty CAP export',
      );

  // --- Auditor share links (FE-5.3) -----------------------------------------

  Future<List<AuditorShareLinkOut>> listShareLinks(String cycleId) => _getList(
    ApiPaths.qualityAuditCycleShareLinks(cycleId),
    AuditorShareLinkOut.fromJson,
  );

  Future<AuditorShareCreateResult> createShareLink(
    String cycleId,
    Map<String, dynamic> body,
  ) async => AuditorShareCreateResult.fromJson(
    await _sendMap(
      'POST',
      ApiPaths.qualityAuditCycleShareLinks(cycleId),
      body: body,
      headers: {'Idempotency-Key': newIdempotencyKey('share-link')},
    ),
  );

  Future<AuditorShareLinkOut> revokeShareLink(
    String cycleId,
    String linkId,
  ) async => AuditorShareLinkOut.fromJson(
    await _sendMap(
      'POST',
      ApiPaths.qualityAuditCycleShareLinkRevoke(cycleId, linkId),
    ),
  );

  Dio get _publicDio => _plainDio ?? _dio;

  /// Public (no JWT) — `GET /v1/public/auditor-share/{token}?format=json`.
  Future<PublicAuditorShareOut> getPublicAuditorShare(
    String token, {
    required String passcode,
  }) async => PublicAuditorShareOut.fromJson(
    await _sendMap(
      'GET',
      ApiPaths.publicAuditorShare(token),
      query: {'format': 'json'},
      headers: {'X-Auditor-Passcode': passcode},
      client: _publicDio,
    ),
  );

  /// Public (no JWT) — `GET /v1/public/auditor-share/{token}?format=zip`.
  Future<Uint8List> downloadPublicAuditorShareZip(
    String token, {
    required String passcode,
  }) => _getBytes(
    ApiPaths.publicAuditorShare(token),
    query: {'format': 'zip'},
    headers: {'X-Auditor-Passcode': passcode},
    client: _publicDio,
    emptyMessage: 'Empty auditor share download',
  );

  // --- Policies (FE-5.4a) ---------------------------------------------------

  Future<List<PolicyOut>> listPolicies({
    String? status,
    String? category,
    int limit = 100,
    int offset = 0,
  }) => _getList(
    ApiPaths.qualityPolicies,
    PolicyOut.fromJson,
    query: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (category != null && category.isNotEmpty) 'category': category,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<PolicyOut> getPolicy(String id) async =>
      PolicyOut.fromJson(await _sendMap('GET', ApiPaths.qualityPolicy(id)));

  Future<PolicyOut> createPolicy(Map<String, dynamic> body) async =>
      PolicyOut.fromJson(
        await _sendMap(
          'POST',
          ApiPaths.qualityPolicies,
          body: body,
          headers: {'Idempotency-Key': newIdempotencyKey('policy')},
        ),
      );

  Future<PolicyOut> patchPolicy(String id, Map<String, dynamic> body) async =>
      PolicyOut.fromJson(
        await _sendMap('PATCH', ApiPaths.qualityPolicy(id), body: body),
      );

  Future<List<PolicyAckOut>> listPolicyAcks(String id) =>
      _getList(ApiPaths.qualityPolicyAck(id), PolicyAckOut.fromJson);

  Future<PolicyAckOut> createPolicyAck(
    String id,
    Map<String, dynamic> body,
  ) async => PolicyAckOut.fromJson(
    await _sendMap(
      'POST',
      ApiPaths.qualityPolicyAck(id),
      body: body,
      headers: {'Idempotency-Key': newIdempotencyKey('policy-ack')},
    ),
  );

  /// Worker self-acknowledgement.
  Future<PolicyAckOut> createContractorPolicyAck(
    String id,
    Map<String, dynamic> body,
  ) async => PolicyAckOut.fromJson(
    await _sendMap(
      'POST',
      ApiPaths.contractorMePolicyAck(id),
      body: body,
      headers: {'Idempotency-Key': newIdempotencyKey('worker-policy-ack')},
    ),
  );

  /// Worker-home pending policies (`auth.session` only).
  Future<List<PolicyOut>> listPendingPoliciesForWorker({
    int limit = 100,
  }) => _getList(
    ApiPaths.contractorMePoliciesPending,
    PolicyOut.fromJson,
    query: {'limit': limit},
  );

  // --- Commission notifications (FE-5.4b) -----------------------------------

  Future<List<CommissionNotificationOut>> listCommissionNotifications({
    String? notificationType,
    int limit = 100,
    int offset = 0,
  }) => _getList(
    ApiPaths.qualityCommissionNotifications,
    CommissionNotificationOut.fromJson,
    query: {
      if (notificationType != null && notificationType.isNotEmpty)
        'notification_type': notificationType,
      'limit': limit,
      'offset': offset,
    },
  );

  Future<CommissionNotificationOut> getCommissionNotification(
    String id,
  ) async => CommissionNotificationOut.fromJson(
    await _sendMap('GET', ApiPaths.qualityCommissionNotification(id)),
  );

  Future<CommissionNotificationOut> createCommissionNotification(
    Map<String, dynamic> body,
  ) async => CommissionNotificationOut.fromJson(
    await _sendMap(
      'POST',
      ApiPaths.qualityCommissionNotifications,
      body: body,
      headers: {'Idempotency-Key': newIdempotencyKey('commission-notif')},
    ),
  );

  Future<CommissionNotificationOut> patchCommissionNotification(
    String id,
    Map<String, dynamic> body,
  ) async => CommissionNotificationOut.fromJson(
    await _sendMap(
      'PATCH',
      ApiPaths.qualityCommissionNotification(id),
      body: body,
    ),
  );

  Future<Uint8List> exportCommissionNotifications({String format = 'csv'}) =>
      _getBytes(
        ApiPaths.qualityCommissionNotificationsExport,
        query: {'format': format},
        emptyMessage: 'Empty Commission notifications export',
      );

  // --- Key personnel (FE-5.4c) ----------------------------------------------

  Future<List<KeyPersonnelOut>> listKeyPersonnel({
    int limit = 200,
    int offset = 0,
  }) => _getList(
    ApiPaths.tenantKeyPersonnel,
    KeyPersonnelOut.fromJson,
    query: {'limit': limit, 'offset': offset},
  );

  Future<KeyPersonnelOut> createKeyPersonnel(Map<String, dynamic> body) async =>
      KeyPersonnelOut.fromJson(
        await _sendMap('POST', ApiPaths.tenantKeyPersonnel, body: body),
      );

  Future<KeyPersonnelOut> patchKeyPersonnel(
    String id,
    Map<String, dynamic> body,
  ) async => KeyPersonnelOut.fromJson(
    await _sendMap('PATCH', ApiPaths.tenantKeyPersonnelItem(id), body: body),
  );

  static List<T> _mapList<T>(
    dynamic raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final list =
        raw is List
            ? raw
            : raw is Map
            // Training gaps use `gaps`; most list endpoints use `items`.
            ? (raw['items'] ?? raw['gaps'] ?? raw['results'] ?? const [])
            : const [];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }
}
