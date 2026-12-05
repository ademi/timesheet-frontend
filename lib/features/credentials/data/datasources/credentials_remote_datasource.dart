import 'package:dio/dio.dart';

import '../../../../core/constants/api_paths.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../quality/data/models/eligibility_as_of_models.dart';
import '../models/credential_models.dart';

class CredentialsRemoteDataSource {
  CredentialsRemoteDataSource({required Dio authenticatedDio})
    : _dio = authenticatedDio;

  final Dio _dio;

  Future<List<CredentialCategory>> listCredentialCategories() async {
    try {
      final response = await _dio.get<List<dynamic>>(
        ApiPaths.credentialCategories,
      );
      final list = response.data ?? const [];
      return list
          .whereType<Map>()
          .map((e) => CredentialCategory.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<List<CredentialOut>> listMine() async {
    try {
      final response = await _dio.get<List<dynamic>>(
        ApiPaths.contractorMeCredentials,
      );
      return _mapList(response.data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<CredentialOut> create(CredentialCreateRequest body) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiPaths.contractorMeCredentials,
        data: body.toJson(),
      );
      final data = response.data;
      if (data == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Empty credential create response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return CredentialOut.fromJson(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<CredentialOut> patch(String id, CredentialUpdateRequest body) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        ApiPaths.contractorMeCredential(id),
        data: body.toJson(),
      );
      final data = response.data;
      if (data == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Empty credential patch response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return CredentialOut.fromJson(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<CredentialOut> supersede(
    String id,
    CredentialSupersedeRequest body,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiPaths.contractorMeCredentialSupersede(id),
        data: body.toJson(),
      );
      final data = response.data;
      if (data == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Empty supersede response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return CredentialOut.fromJson(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  /// Staff metadata list for a contractor.
  ///
  /// Pass [engagementId] only for credential-review UI (grant required; empty
  /// list if no grant). Omit it for workforce filters (missing docs / expiry)
  /// so metadata is visible without a sharing grant — same as the expiry digest.
  Future<List<CredentialOut>> listForTenantContractor(
    String contractorId, {
    String? engagementId,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        ApiPaths.tenantContractorCredentials(contractorId),
        queryParameters:
            engagementId == null
                ? null
                : {'engagement_id': engagementId},
      );
      return _mapList(response.data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  /// Pack + flags + credentials for staff review audit UI.
  Future<CredentialReviewContextOut> getReviewContext(
    String contractorId, {
    required String engagementId,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiPaths.tenantContractorCredentialsReviewContext(contractorId),
        queryParameters: {'engagement_id': engagementId},
      );
      final data = response.data;
      if (data == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Empty credentials review context response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return CredentialReviewContextOut.fromJson(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<EmployerExpiryDigestOut> getEmployerExpiryDigest() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiPaths.tenantCredentialsExpiryDigest,
      );
      final data = response.data;
      if (data == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Empty expiry-digest response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return EmployerExpiryDigestOut.fromJson(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<CredentialReviewOut> createReview({
    required String engagementId,
    required CredentialReviewCreateRequest body,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiPaths.engagementCredentialReviews(engagementId),
        data: body.toJson(),
      );
      final data = response.data;
      if (data == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Empty review response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return CredentialReviewOut.fromJson(data);
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  Future<EligibilityAsOfOut> eligibilityAsOf({
    required String contractorId,
    required DateTime date,
  }) async {
    try {
      final local = date.toLocal();
      final y = local.year.toString().padLeft(4, '0');
      final m = local.month.toString().padLeft(2, '0');
      final d = local.day.toString().padLeft(2, '0');
      final response = await _dio.get<Map<String, dynamic>>(
        ApiPaths.tenantContractorEligibilityAsOf(contractorId),
        queryParameters: {'date': '$y-$m-$d'},
      );
      final data = response.data;
      if (data == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Empty eligibility-as-of response',
          presentation: AppFailurePresentation.toast,
        );
      }
      return EligibilityAsOfOut.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }

  List<CredentialOut> _mapList(List<dynamic>? raw) {
    final list = raw ?? const [];
    return list
        .whereType<Map>()
        .map((e) => CredentialOut.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }
}
