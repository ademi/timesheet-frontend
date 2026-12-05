import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../data/models/participant_file_models.dart';
import '../data/repositories/clients_repository.dart';

/// FE-4.4 — service agreements + risk assessments for one participant.
///
/// Created on demand by `ClientsController.ensureParticipantFileController`
/// when the Agreements / Risk tab opens. Read needs `clients.read`; writes
/// need `clients.manage` (auditors with read only see a read-only view).
class ParticipantFileController extends GetxController {
  ParticipantFileController({
    required ClientsRepository repository,
    required SessionService session,
    required this.clientId,
    this.onChanged,
  }) : _repository = repository,
       _session = session;

  final ClientsRepository _repository;
  final SessionService _session;
  final String clientId;

  /// Called after a successful write (refreshes header digest banner).
  final void Function()? onChanged;

  final agreements = <ServiceAgreementOut>[].obs;
  final riskAssessments = <RiskAssessmentOut>[].obs;
  final isLoadingAgreements = false.obs;
  final isLoadingRisks = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();

  bool get canManage => _session.hasPermission(AppPermissions.clientsManage);
  bool get canRead =>
      canManage || _session.hasPermission(AppPermissions.clientsRead);

  ServiceAgreementOut? get activeAgreement =>
      agreements.where((a) => a.isActive).firstOrNull;
  RiskAssessmentOut? get activeRisk =>
      riskAssessments.where((r) => r.isActive).firstOrNull;

  Future<void> loadAll() async {
    await Future.wait([loadAgreements(), loadRisks()]);
  }

  Future<void> loadAgreements() async {
    if (!canRead) {
      errorMessage.value = 'Missing clients.read permission.';
      return;
    }
    isLoadingAgreements.value = true;
    try {
      agreements.assignAll(await _repository.listServiceAgreements(clientId));
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoadingAgreements.value = false;
    }
  }

  Future<void> loadRisks() async {
    if (!canRead) {
      errorMessage.value = 'Missing clients.read permission.';
      return;
    }
    isLoadingRisks.value = true;
    try {
      riskAssessments.assignAll(await _repository.listRiskAssessments(clientId));
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoadingRisks.value = false;
    }
  }

  /// Creates a new agreement version. With `activate: true` the server
  /// supersedes the prior active version; we reload to pick that up.
  Future<ServiceAgreementOut?> createAgreement(
    ServiceAgreementCreateRequest body,
  ) async {
    if (!canManage) {
      errorMessage.value = 'Missing clients.manage permission.';
      return null;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final created = await _repository.createServiceAgreement(clientId, body);
      await loadAgreements();
      onChanged?.call();
      return created;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return null;
    } catch (e) {
      errorMessage.value = e.toString();
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Activates a draft agreement (server supersedes the prior active one).
  Future<bool> activateAgreement(ServiceAgreementOut agreement) =>
      patchAgreement(
        agreement,
        const ServiceAgreementPatchRequest(status: 'active'),
      );

  /// Records proof the participant received a copy.
  Future<bool> recordDelivery(
    ServiceAgreementOut agreement, {
    required DateTime deliveredAt,
    required String method,
  }) => patchAgreement(
    agreement,
    ServiceAgreementPatchRequest(
      deliveredToParticipantAt: deliveredAt,
      deliveryMethod: method,
    ),
  );

  Future<bool> patchAgreement(
    ServiceAgreementOut agreement,
    ServiceAgreementPatchRequest body,
  ) async {
    if (!canManage) {
      errorMessage.value = 'Missing clients.manage permission.';
      return false;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      await _repository.patchServiceAgreement(clientId, agreement.id, body);
      await loadAgreements();
      onChanged?.call();
      return true;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return false;
    } catch (e) {
      errorMessage.value = e.toString();
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<RiskAssessmentOut?> createRisk(
    RiskAssessmentCreateRequest body,
  ) async {
    if (!canManage) {
      errorMessage.value = 'Missing clients.manage permission.';
      return null;
    }
    if (!riskLevels.contains(body.overallRiskLevel)) {
      errorMessage.value = 'Choose an overall risk rating.';
      return null;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final created = await _repository.createRiskAssessment(clientId, body);
      await loadRisks();
      onChanged?.call();
      return created;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return null;
    } catch (e) {
      errorMessage.value = e.toString();
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> activateRisk(RiskAssessmentOut risk) async {
    if (!canManage) {
      errorMessage.value = 'Missing clients.manage permission.';
      return false;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      await _repository.patchRiskAssessment(
        clientId,
        risk.id,
        const RiskAssessmentPatchRequest(status: 'active'),
      );
      await loadRisks();
      onChanged?.call();
      return true;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return false;
    } catch (e) {
      errorMessage.value = e.toString();
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
