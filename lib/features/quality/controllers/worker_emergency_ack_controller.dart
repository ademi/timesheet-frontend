import 'package:get/get.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/models/emergency_plan_models.dart';
import '../data/repositories/quality_repository.dart';

/// Worker home — emergency plans still needing the worker's acknowledgement.
class WorkerEmergencyAckController extends GetxController {
  WorkerEmergencyAckController({
    required QualityRepository repository,
    required SessionService session,
  }) : _repository = repository,
       _session = session;

  final QualityRepository _repository;
  final SessionService _session;

  final pending = <EmergencyPlanOut>[].obs;
  final isLoading = false.obs;
  final isAcking = false.obs;
  final dismissed = false.obs;

  bool get isContractor => _session.isContractor;

  bool get showBanner => isContractor && !dismissed.value && pending.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    final contractorId = _session.contractorId.value;
    if (!isContractor || contractorId == null || contractorId.isEmpty) {
      pending.clear();
      return;
    }
    isLoading.value = true;
    try {
      pending.assignAll(
        await _repository.listPendingEmergencyPlansForWorker(contractorId),
      );
    } catch (_) {
      pending.clear();
    } finally {
      isLoading.value = false;
    }
  }

  void dismiss() => dismissed.value = true;

  /// `POST /v1/contractor-me/emergency-plans/{id}/ack`; removes it on success.
  Future<bool> acknowledge(
    String planId, {
    String method = EmergencyAckMethod.inApp,
  }) async {
    if (isAcking.value) return false;
    isAcking.value = true;
    try {
      await _repository.createContractorEmergencyPlanAck(
        planId,
        EmergencyPlanRequests.workerAck(method: method),
      );
      pending.removeWhere((p) => p.id == planId);
      if (!Get.testMode) {
        AppToast.success('Emergency plan', 'Acknowledged — thank you');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not acknowledge', e.message);
      return false;
    } finally {
      isAcking.value = false;
    }
  }
}
