import 'package:get/get.dart';

import '../../../core/getx/put_fresh.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/token_storage.dart';
import '../../billing/bindings/billing_binding.dart';
import '../../billing/data/repositories/billing_repository.dart';
import '../../clients/bindings/clients_binding.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../contractor_me/data/datasources/contractor_me_remote_datasource.dart';
import '../../contractor_me/data/repositories/contractor_me_repository.dart';
import '../../credentials/bindings/credentials_binding.dart';
import '../../credentials/data/repositories/credentials_repository.dart';
import '../../documents/data/document_pipeline.dart';
import '../../engagements/bindings/engagements_binding.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../../jobs/bindings/jobs_binding.dart';
import '../../jobs/data/repositories/jobs_repository.dart';
import '../../payroll/bindings/payroll_binding.dart';
import '../../payroll/data/repositories/payroll_repository.dart';
import '../../visits/bindings/visits_binding.dart';
import '../../visits/data/repositories/visits_repository.dart';
import '../../pilot_onboarding/data/datasources/pilot_onboarding_remote_datasource.dart';
import '../../pilot_onboarding/data/repositories/pilot_onboarding_repository.dart';
import '../../quality/bindings/quality_bindings.dart';
import '../controllers/contractor_profile_controller.dart';
import '../controllers/notifications_feed_controller.dart';
import '../controllers/staff_compliance_controller.dart';
import '../data/datasources/compliance_ops_remote_datasource.dart';
import '../data/repositories/compliance_ops_repository.dart';
import '../views/home_alerts_view.dart';

class ComplianceOpsBinding extends Bindings {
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
    if (!Get.isRegistered<ComplianceOpsRemoteDataSource>()) {
      Get.lazyPut<ComplianceOpsRemoteDataSource>(
        () => ComplianceOpsRemoteDataSource(
          authenticatedDio: Get.find<ApiClient>().dio,
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<ComplianceOpsRepository>()) {
      Get.lazyPut<ComplianceOpsRepository>(
        () => ComplianceOpsRepository(
          remote: Get.find<ComplianceOpsRemoteDataSource>(),
        ),
        fenix: true,
      );
    }
  }
}

class StaffComplianceBinding extends Bindings {
  @override
  void dependencies() {
    ComplianceOpsBinding.ensureShared();
    CredentialsBinding.ensureDependencies();
    EngagementsBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putOrReenter(
      () => StaffComplianceController(
        repository: Get.find<ComplianceOpsRepository>(),
        credentialsRepository: Get.find<CredentialsRepository>(),
        engagementsRepository: Get.find<EngagementsRepository>(),
        session: Get.find<SessionService>(),
      ),
      onReenter: (c) => c.onScreenReenter(),
    );
  }
}

class ContractorProfileOpsBinding extends Bindings {
  @override
  void dependencies() {
    ComplianceOpsBinding.ensureShared();
    CredentialsBinding.ensureDependencies();
    if (!Get.isRegistered<SessionService>()) return;
    if (!Get.isRegistered<ContractorMeRemoteDataSource>()) {
      Get.lazyPut<ContractorMeRemoteDataSource>(
        () => ContractorMeRemoteDataSource(
          authenticatedDio: Get.find<ApiClient>().dio,
          plainDio: Get.find<ApiClient>().plainDio,
        ),
      );
    }
    if (!Get.isRegistered<ContractorMeRepository>()) {
      Get.lazyPut<ContractorMeRepository>(
        () => ContractorMeRepository(
          remote: Get.find<ContractorMeRemoteDataSource>(),
        ),
      );
    }
    putOrReenter(
      () => ContractorProfileController(
        repository: Get.find<ComplianceOpsRepository>(),
        session: Get.find<SessionService>(),
        documentPipeline:
            Get.isRegistered<DocumentPipeline>()
                ? Get.find<DocumentPipeline>()
                : null,
        meRepository: Get.find<ContractorMeRepository>(),
      ),
      onReenter: (c) => c.onScreenReenter(),
    );
  }
}

class HomeAlertsBinding extends Bindings {
  @override
  void dependencies() {
    ComplianceOpsBinding.ensureShared();
    ClientsBinding.ensureShared();
    EngagementsBinding.ensureShared();
    JobsBinding.ensureShared();
    VisitsBinding.ensureShared();
    CredentialsBinding.ensureDependencies();
    BillingBinding.ensureShared();
    PayrollBinding.ensureShared();
    NotificationsFeedController.ensureRegistered();
    if (!Get.isRegistered<ApiClient>()) {
      Get.put<ApiClient>(ApiClient(Get.find<TokenStorage>()), permanent: true);
    }
    if (!Get.isRegistered<PilotOnboardingRemoteDataSource>()) {
      Get.lazyPut<PilotOnboardingRemoteDataSource>(
        () => PilotOnboardingRemoteDataSource(
          authenticatedDio: Get.find<ApiClient>().dio,
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<PilotOnboardingRepository>()) {
      Get.lazyPut<PilotOnboardingRepository>(
        () => PilotOnboardingRepository(
          remote: Get.find<PilotOnboardingRemoteDataSource>(),
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<SessionService>()) return;
    // Permanent across tab switches; re-enter forces refresh (ABN banner, etc.).
    putOrReenter<HomeAlertsController>(
      () => HomeAlertsController(
        repository: Get.find<ComplianceOpsRepository>(),
        session: Get.find<SessionService>(),
        payrollRepository: Get.find<PayrollRepository>(),
        clientsRepository: Get.find<ClientsRepository>(),
        engagementsRepository: Get.find<EngagementsRepository>(),
        jobsRepository: Get.find<JobsRepository>(),
        visitsRepository: Get.find<VisitsRepository>(),
        credentialsRepository: Get.find<CredentialsRepository>(),
        billingRepository:
            Get.isRegistered<BillingRepository>()
                ? Get.find<BillingRepository>()
                : null,
        notificationsFeed: Get.find<NotificationsFeedController>(),
        pilotOnboarding:
            Get.isRegistered<PilotOnboardingRepository>()
                ? Get.find<PilotOnboardingRepository>()
                : null,
      ),
      permanent: true,
      onReenter: (c) => c.onScreenReenter(),
    );
    // FE-4.8 — worker pending emergency-plan acknowledgement banner.
    WorkerEmergencyAckBinding.ensure();
    // FE-5.4 — worker pending policy acknowledgement banner.
    WorkerPolicyAckBinding.ensure();
  }

  /// Drop permanent home controller on logout / tenant switch.
  static void reset() {
    WorkerEmergencyAckBinding.reset();
    WorkerPolicyAckBinding.reset();
    if (Get.isRegistered<HomeAlertsController>()) {
      Get.delete<HomeAlertsController>(force: true);
    }
  }
}
