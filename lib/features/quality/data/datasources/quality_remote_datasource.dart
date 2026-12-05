import 'package:dio/dio.dart';

import '../../../../core/constants/api_paths.dart';
import '../../../../core/errors/app_failure.dart';

/// Thin remote stub for `/v1/quality/*` — expanded in later FE phases.
class QualityRemoteDataSource {
  QualityRemoteDataSource({required Dio authenticatedDio})
    : _dio = authenticatedDio;

  final Dio _dio;

  Future<Map<String, dynamic>> getConfig() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiPaths.qualityConfig);
      return Map<String, dynamic>.from(res.data ?? const {});
    } on DioException catch (e) {
      throw AppFailure.fromDio(e);
    }
  }
}
