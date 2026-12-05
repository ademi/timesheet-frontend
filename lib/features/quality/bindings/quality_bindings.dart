import 'package:get/get.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/token_storage.dart';
import '../../compliance_ops/bindings/compliance_ops_binding.dart';

/// Shared DI for Quality & Compliance hub + later QMS modules.
class QualityHubBinding extends Bindings {
  @override
  void dependencies() {
    ensureShared();
  }

  static void ensureShared() {
    if (!Get.isRegistered<TokenStorage>()) {
      Get.put<TokenStorage>(TokenStorage(), permanent: true);
    }
    if (!Get.isRegistered<ApiClient>()) {
      Get.put<ApiClient>(ApiClient(Get.find<TokenStorage>()), permanent: true);
    }
    ComplianceOpsBinding.ensureShared();
  }
}

/// Privacy / OAIC sub-pages still use [StaffComplianceBinding].
class QualitySectionPlaceholderBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
  }
}
