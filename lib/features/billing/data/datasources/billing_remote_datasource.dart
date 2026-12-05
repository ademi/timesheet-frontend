import 'package:dio/dio.dart';

import '../../../../core/constants/api_paths.dart';
import '../../../../core/errors/app_failure.dart';
import '../models/billing_models.dart';
import '../models/claims_integrity_models.dart';

class BillingRemoteDataSource {
  BillingRemoteDataSource({required Dio authenticatedDio})
    : _dio = authenticatedDio;

  final Dio _dio;

  Future<List<InvoiceExportOut>> listInvoiceExports({int limit = 100}) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        ApiPaths.invoiceExports,
        queryParameters: {'limit': limit},
      );
      return _mapList(response.data, InvoiceExportOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<InvoiceExportOut> createInvoiceExport(
    InvoiceExportCreateRequest body,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiPaths.invoiceExports,
        data: body.toJson(),
      );
      return _require(
        response.data,
        InvoiceExportOut.fromJson,
        'create export',
      );
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<InvoiceExportOut> getInvoiceExport(String exportId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiPaths.invoiceExport(exportId),
      );
      return _require(response.data, InvoiceExportOut.fromJson, 'get export');
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<String> downloadInvoiceExportCsv(String exportId) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiPaths.invoiceExportCsv(exportId),
        options: Options(
          responseType: ResponseType.plain,
          headers: {Headers.acceptHeader: 'text/csv,text/plain,*/*'},
        ),
      );
      final csv = _decodeCsvPayload(response.data);
      if (csv.isEmpty) {
        throw AppFailure(
          code: 'unknown',
          message: 'Empty CSV export response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return csv;
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  String _decodeCsvPayload(dynamic data) {
    if (data == null) return '';
    if (data is String) return data;
    if (data is List<int>) {
      return String.fromCharCodes(data);
    }
    return data.toString();
  }

  Future<InvoiceExportOut> voidInvoiceExport(String exportId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiPaths.invoiceExportVoid(exportId),
      );
      return _require(response.data, InvoiceExportOut.fromJson, 'void export');
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<UnclaimedAgeingVisitOut>> listUnclaimedAgeing({
    String? clientId,
    String? branchId,
    int? minDays,
    bool approaching90 = false,
    int limit = 200,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        ApiPaths.unclaimedAgeing,
        queryParameters: {
          if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
          if (branchId != null && branchId.isNotEmpty) 'branch_id': branchId,
          if (minDays != null) 'min_days': minDays,
          if (approaching90) 'approaching_90': true,
          'limit': limit,
        },
      );
      return _mapList(response.data, UnclaimedAgeingVisitOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<BurnEnvelopeAlertOut>> listBudgetAlerts({
    String? severity,
    int limit = 200,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        ApiPaths.budgetAlerts,
        queryParameters: {
          if (severity != null) 'severity': severity,
          'limit': limit,
        },
      );
      return _mapList(response.data, BurnEnvelopeAlertOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<PublishBurnReportOut> previewPublishBurn(String shiftId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiPaths.publishBurnPreview(shiftId),
      );
      return PublishBurnReportOut.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<PaymentEnquiryOut>> listPaymentEnquiries({
    String? clientId,
    String? status,
    int limit = 200,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        ApiPaths.paymentEnquiries,
        queryParameters: {
          if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
          if (status != null) 'status': status,
          'limit': limit,
        },
      );
      return _mapList(response.data, PaymentEnquiryOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<ClaimsIntegrityReportOut> getClaimsIntegrity({
    required DateTime dateFrom,
    required DateTime dateTo,
    String? clientId,
    int unclaimedAfterDays = 7,
    double quantityToleranceHours = 0.05,
    bool includeTraces = true,
    int limit = 500,
  }) async {
    try {
      String iso(DateTime d) {
        final local = DateTime(d.year, d.month, d.day);
        return '${local.year.toString().padLeft(4, '0')}-'
            '${local.month.toString().padLeft(2, '0')}-'
            '${local.day.toString().padLeft(2, '0')}';
      }

      final response = await _dio.get<Map<String, dynamic>>(
        ApiPaths.claimsIntegrity,
        queryParameters: {
          'date_from': iso(dateFrom),
          'date_to': iso(dateTo),
          if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
          'unclaimed_after_days': unclaimedAfterDays,
          'quantity_tolerance_hours': quantityToleranceHours,
          'include_traces': includeTraces,
          'limit': limit,
        },
      );
      final data = response.data;
      if (data == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Empty claims integrity response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return ClaimsIntegrityReportOut.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<ArAgeingExportOut>> listArAgeing({
    String? managementType,
    int? minDays,
    bool includePaid = false,
    int limit = 200,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        ApiPaths.arAgeing,
        queryParameters: {
          if (managementType != null && managementType.isNotEmpty)
            'management_type': managementType,
          if (minDays != null) 'min_days': minDays,
          if (includePaid) 'include_paid': true,
          'limit': limit,
        },
      );
      return _mapList(response.data, ArAgeingExportOut.fromJson);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<ArAgeingExportOut> patchArExport(
    String exportId, {
    String? arPaymentStatus,
    String? delayReason,
    bool clearDelayReason = false,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.invoiceExportAr(exportId),
        data: {
          if (arPaymentStatus != null) 'ar_payment_status': arPaymentStatus,
          if (delayReason != null) 'delay_reason': delayReason,
          if (clearDelayReason) 'clear_delay_reason': true,
        },
      );
      return _require(response.data, ArAgeingExportOut.fromJson, 'patch AR');
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  List<T> _mapList<T>(
    List<dynamic>? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final list = raw ?? const [];
    return list
        .whereType<Map>()
        .map((e) => fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  T _require<T>(
    Map<String, dynamic>? data,
    T Function(Map<String, dynamic>) fromJson,
    String label,
  ) {
    if (data == null) {
      throw AppFailure(
        code: 'unknown',
        message: 'Empty $label response',
        presentation: AppFailurePresentation.toast,
      );
    }
    return fromJson(data);
  }
}
