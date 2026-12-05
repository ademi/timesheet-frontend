import 'package:get/get.dart';

import '../../../core/getx/put_fresh.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/token_storage.dart';
import '../../clients/data/datasources/clients_remote_datasource.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../compliance_ops/bindings/compliance_ops_binding.dart';
import '../../credentials/bindings/credentials_binding.dart';
import '../../credentials/data/repositories/credentials_repository.dart';
import '../../engagements/bindings/engagements_binding.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../../sil/data/datasources/sil_remote_datasource.dart';
import '../../sil/data/repositories/sil_repository.dart';
import '../../documents/data/datasources/documents_remote_datasource.dart';
import '../../documents/data/document_pipeline.dart';
import '../controllers/audit_config_controller.dart';
import '../controllers/audit_cycles_controller.dart';
import '../controllers/audit_trail_controller.dart';
import '../controllers/auditor_share_controller.dart';
import '../controllers/commission_notifications_controller.dart';
import '../controllers/complaints_controller.dart';
import '../controllers/key_personnel_controller.dart';
import '../controllers/policies_controller.dart';
import '../controllers/worker_policy_ack_controller.dart';
import '../controllers/emergency_plans_controller.dart';
import '../controllers/evidence_pack_controller.dart';
import '../controllers/worker_emergency_ack_controller.dart';
import '../controllers/ndis_incidents_controller.dart';
import '../controllers/quality_hub_controller.dart';
import '../controllers/restrictive_practices_controller.dart';
import '../controllers/retention_controller.dart';
import '../controllers/risk_assessed_roles_controller.dart';
import '../controllers/risk_ci_controller.dart';
import '../controllers/screening_register_controller.dart';
import '../controllers/training_controller.dart';
import '../data/datasources/quality_remote_datasource.dart';
import '../data/repositories/quality_repository.dart';

/// Shared DI for Quality & Compliance hub + later QMS modules.
class QualityHubBinding extends Bindings {
  @override
  void dependencies() {
    ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putOrReenter(
      () => QualityHubController(
        session: Get.find<SessionService>(),
        repository:
            Get.isRegistered<QualityRepository>()
                ? Get.find<QualityRepository>()
                : null,
      ),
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
          plainDio: Get.find<ApiClient>().plainDio,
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
    if (!Get.isRegistered<DocumentsRemoteDataSource>()) {
      Get.lazyPut<DocumentsRemoteDataSource>(
        () => DocumentsRemoteDataSource(
          authenticatedDio: Get.find<ApiClient>().dio,
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<DocumentPipeline>()) {
      Get.lazyPut<DocumentPipeline>(
        () => DocumentPipeline(remote: Get.find<DocumentsRemoteDataSource>()),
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

class EvidencePackBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    EngagementsBinding.ensureShared();
    _ensureClientsForPicker();
    _ensureSilForPicker();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => EvidencePackController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
        clientsRepository: Get.find<ClientsRepository>(),
        engagementsRepository: Get.find<EngagementsRepository>(),
        silRepository: Get.find<SilRepository>(),
      ),
    );
  }

  static void _ensureClientsForPicker() {
    if (!Get.isRegistered<ClientsRemoteDataSource>()) {
      Get.lazyPut<ClientsRemoteDataSource>(
        () => ClientsRemoteDataSource(
          authenticatedDio: Get.find<ApiClient>().dio,
          plainDio: Get.find<ApiClient>().plainDio,
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<ClientsRepository>()) {
      Get.lazyPut<ClientsRepository>(
        () => ClientsRepository(remote: Get.find<ClientsRemoteDataSource>()),
        fenix: true,
      );
    }
  }

  static void _ensureSilForPicker() {
    if (!Get.isRegistered<SilRemoteDataSource>()) {
      Get.lazyPut<SilRemoteDataSource>(
        () => SilRemoteDataSource(authenticatedDio: Get.find<ApiClient>().dio),
        fenix: true,
      );
    }
    if (!Get.isRegistered<SilRepository>()) {
      Get.lazyPut<SilRepository>(
        () => SilRepository(Get.find<SilRemoteDataSource>()),
        fenix: true,
      );
    }
  }
}

class ScreeningRegisterBinding extends Bindings {
  @override
  void dependencies() {
    CredentialsBinding.ensureDependencies();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => ScreeningRegisterController(
        repository: Get.find<CredentialsRepository>(),
        session: Get.find<SessionService>(),
      ),
    );
  }
}

class RiskAssessedRolesBinding extends Bindings {
  @override
  void dependencies() {
    CredentialsBinding.ensureDependencies();
    EngagementsBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => RiskAssessedRolesController(
        repository: Get.find<CredentialsRepository>(),
        session: Get.find<SessionService>(),
        engagementsRepository: Get.find<EngagementsRepository>(),
      ),
    );
  }
}

class NdisIncidentsBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => NdisIncidentsController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
        documentPipeline:
            Get.isRegistered<DocumentPipeline>()
                ? Get.find<DocumentPipeline>()
                : null,
      ),
    );
  }
}

/// Restrictive practices — Module 2A (FE-4.6).
class RestrictivePracticesBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    EvidencePackBinding._ensureClientsForPicker();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => RestrictivePracticesController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
        clientsRepository:
            Get.isRegistered<ClientsRepository>()
                ? Get.find<ClientsRepository>()
                : null,
        documentPipeline:
            Get.isRegistered<DocumentPipeline>()
                ? Get.find<DocumentPipeline>()
                : null,
      ),
    );
  }
}

class ComplaintsBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => ComplaintsController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
      ),
    );
  }
}

/// Settings → Audit constants & Practice Standards (FE-4.1).
class AuditConfigBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => AuditConfigController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
      ),
    );
  }
}

/// Workforce → Training matrix, records, gap report, supervision (FE-4.2).
class TrainingBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    CredentialsBinding.ensureDependencies();
    EngagementsBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => TrainingController(
        repository: Get.find<QualityRepository>(),
        credentialsRepository: Get.find<CredentialsRepository>(),
        engagementsRepository: Get.find<EngagementsRepository>(),
        session: Get.find<SessionService>(),
        documentPipeline:
            Get.isRegistered<DocumentPipeline>()
                ? Get.find<DocumentPipeline>()
                : null,
      ),
    );
  }
}

/// Compliance → Emergency & disaster plans (FE-4.8).
class EmergencyPlansBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    CredentialsBinding.ensureDependencies();
    EngagementsBinding.ensureShared();
    EvidencePackBinding._ensureClientsForPicker();
    EvidencePackBinding._ensureSilForPicker();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => EmergencyPlansController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
        documentPipeline:
            Get.isRegistered<DocumentPipeline>()
                ? Get.find<DocumentPipeline>()
                : null,
        silRepository: Get.find<SilRepository>(),
        clientsRepository: Get.find<ClientsRepository>(),
        engagementsRepository: Get.find<EngagementsRepository>(),
      ),
    );
  }
}

/// Worker home pending-ack banner controller (FE-4.8).
///
/// Called from `HomeAlertsBinding`; no-ops for staff and when the session is
/// not ready so existing home flows are unaffected.
class WorkerEmergencyAckBinding extends Bindings {
  @override
  void dependencies() {
    ensure();
  }

  static void ensure() {
    if (!Get.isRegistered<SessionService>()) return;
    if (!Get.find<SessionService>().isContractor) return;
    QualityHubBinding.ensureShared();
    putOrReenter(
      () => WorkerEmergencyAckController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
      ),
      onReenter: (c) => c.load(),
    );
  }

  static void reset() {
    if (Get.isRegistered<WorkerEmergencyAckController>()) {
      Get.delete<WorkerEmergencyAckController>(force: true);
    }
  }
}

/// Compliance → Audit cycles, opt-outs, CAPs, share links (FE-5.1..FE-5.3).
class AuditCyclesBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    EvidencePackBinding._ensureClientsForPicker();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => AuditCyclesController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
        clientsRepository:
            Get.isRegistered<ClientsRepository>()
                ? Get.find<ClientsRepository>()
                : null,
        documentPipeline:
            Get.isRegistered<DocumentPipeline>()
                ? Get.find<DocumentPipeline>()
                : null,
        currentUserId: () => Get.find<TokenStorage>().jwtClaims?.sub,
      ),
    );
  }
}

/// Public `/auditor/:token` viewer (FE-5.3) — no session required.
class AuditorShareBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    // Token is read in onInit; recreate so a second link cannot reuse the
    // prior token / passcode state under GoRouter.
    putFresh(
      () => AuditorShareController(repository: Get.find<QualityRepository>()),
    );
  }
}

/// Compliance → Policy library + acknowledgement matrix (FE-5.4a).
class PoliciesBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    EngagementsBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => PoliciesController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
        documentPipeline:
            Get.isRegistered<DocumentPipeline>()
                ? Get.find<DocumentPipeline>()
                : null,
        engagementsRepository: Get.find<EngagementsRepository>(),
      ),
    );
  }
}

/// Worker home pending policy-ack banner controller (FE-5.4a).
///
/// Called from `HomeAlertsBinding`; no-ops for staff and when the session is
/// not ready so existing home flows are unaffected.
class WorkerPolicyAckBinding extends Bindings {
  @override
  void dependencies() {
    ensure();
  }

  static void ensure() {
    if (!Get.isRegistered<SessionService>()) return;
    if (!Get.find<SessionService>().isContractor) return;
    QualityHubBinding.ensureShared();
    putOrReenter(
      () => WorkerPolicyAckController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
      ),
      onReenter: (c) => c.load(),
    );
  }

  static void reset() {
    if (Get.isRegistered<WorkerPolicyAckController>()) {
      Get.delete<WorkerPolicyAckController>(force: true);
    }
  }
}

/// Compliance → Commission notifications log (FE-5.4b).
class CommissionNotificationsBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => CommissionNotificationsController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
      ),
    );
  }
}

/// Settings → Key personnel suitability register (FE-5.4c).
class KeyPersonnelBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => KeyPersonnelController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
      ),
    );
  }
}

class RiskCiBinding extends Bindings {
  @override
  void dependencies() {
    QualityHubBinding.ensureShared();
    if (!Get.isRegistered<SessionService>()) return;
    putFresh(
      () => RiskCiController(
        repository: Get.find<QualityRepository>(),
        session: Get.find<SessionService>(),
        documentPipeline:
            Get.isRegistered<DocumentPipeline>()
                ? Get.find<DocumentPipeline>()
                : null,
      ),
    );
  }
}
