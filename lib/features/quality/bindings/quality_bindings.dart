import 'package:get/get.dart';

import '../../../core/getx/put_fresh.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/token_storage.dart';
import '../../compliance_ops/bindings/compliance_ops_binding.dart';
import '../controllers/audit_trail_controller.dart';
import '../controllers/quality_hub_controller.dart';
import '../controllers/retention_controller.dart';
import '../data/datasources/quality_remote_datasource.dart';
import '../data/repositories/quality_repository.dart';

/// Shared DI for Quality & Compliance hub + later QMS modules.
class QualityHubBinding extends Bindings {
  @override
  void dependencies() {
    ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putOrReenter(
      () => QualityHubController(session: Get.find<SessionService>()),
    );
  }

  static void ensureShared() {
    if (!Get.isRegistered<TokenStorage>()) {
      Get.put<TokenStorage>(TokenStorage(), permanent: true);
    }
    if (!Get.isRegistered<ApiClient>()) {
      Get.put<ApiClient>(ApiClient(Get.find<TokenStorage>()), permanent: true);
    }
    ComplianceOpsBinding.ensureShared();

    if (!Get.isRegistered<QualityRemoteDataSource>()) {
      Get.lazyPut<QualityRemoteDataSource>(
        () => QualityRemoteDataSource(
          authenticatedDio: Get.find<ApiClient>().dio,
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<QualityRepository>()) {
      Get.lazyPut<QualityRepository>(
        () => QualityRepository(remote: Get.find<QualityRemoteDataSource>()),
        fenix: true,
      );
    }
  }
}

/// Privacy / OAIC sub-pages still use [StaffComplianceBinding].
class QualitySectionPlaceholderBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
  }
}

class AuditTrailBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => AuditTrailController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
      ),
    );
  }
}

class RetentionBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => RetentionController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
      ),
    );
  }
}
