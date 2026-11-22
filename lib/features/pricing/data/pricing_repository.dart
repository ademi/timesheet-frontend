import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/constants/api_paths.dart';
import '../../../core/network/api_client.dart';
import 'pricing_models.dart';

/// Loads public pricing schema. Falls back to [PricingSchema.stub] until BE
/// ships `GET /v1/public/pricing` (or if the call fails).
class PricingRepository {
  PricingRepository({required Dio plainDio}) : _dio = plainDio;

  final Dio _dio;

  PricingSchema? _cached;
  DateTime? _cachedAt;
  bool _servedStub = false;
  static const _ttl = Duration(minutes: 10);

  /// True when the last successful load used the local stub (API missing).
  bool get servedStub => _servedStub;

  Future<PricingSchema> load({bool force = false}) async {
    if (!force &&
        _cached != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _ttl) {
      return _cached!;
    }
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiPaths.publicPricing,
      );
      final data = response.data;
      if (data == null) {
        return _cacheStub();
      }
      final schema = PricingSchema.fromJson(data);
      _cached = schema;
      _cachedAt = DateTime.now();
      _servedStub = false;
      return schema;
    } catch (_) {
      return _cacheStub();
    }
  }

  PricingSchema _cacheStub() {
    _cached = PricingSchema.stub;
    _cachedAt = DateTime.now();
    _servedStub = true;
    return PricingSchema.stub;
  }

  static PricingRepository ensureRegistered() {
    if (Get.isRegistered<PricingRepository>()) {
      return Get.find<PricingRepository>();
    }
    if (!Get.isRegistered<ApiClient>()) {
      final repo = PricingRepository(plainDio: Dio());
      Get.put(repo, permanent: true);
      return repo;
    }
    final repo = PricingRepository(
      plainDio: Get.find<ApiClient>().plainDio,
    );
    Get.put(repo, permanent: true);
    return repo;
  }
}
