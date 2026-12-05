import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../credentials/data/repositories/credentials_repository.dart';
import '../../engagements/data/models/engagement_models.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../data/models/risk_assessed_role_models.dart';
import '../data/models/screening_register_models.dart';

class RiskAssessedRolesController extends GetxController {
  RiskAssessedRolesController({
    required CredentialsRepository repository,
    required SessionService session,
    required EngagementsRepository engagementsRepository,
  }) : _repository = repository,
       _session = session,
       _engagementsRepository = engagementsRepository;

  final CredentialsRepository _repository;
  final SessionService _session;
  final EngagementsRepository _engagementsRepository;

  final roles = <RiskAssessedRoleOut>[].obs;
  final history = <RiskAssessedRoleChangeOut>[].obs;
  final screeningRows = <ScreeningRegisterRowOut>[].obs;
  final engagements = <EngagementOut>[].obs;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final includeEnded = false.obs;
  final historyRoleFilter = ''.obs;
  final tabIndex = 0.obs;

  bool get canRead =>
      _session.hasPermission(AppPermissions.credentialsRead);

  bool get canManage =>
      _session.hasPermission(AppPermissions.credentialsManage);

  bool get isReadOnly => canRead && !canManage;

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  Future<void> refreshAll() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      await Future.wait([
        _loadRoles(),
        _loadHistory(),
        _loadAssignments(),
        _loadEngagements(),
      ]);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadRoles() async {
    final list = await _repository.listRiskAssessedRoles(
      includeEnded: includeEnded.value,
    );
    roles.assignAll(list);
  }

  Future<void> _loadHistory() async {
    final roleId = historyRoleFilter.value.trim();
    final list = await _repository.listRiskAssessedRoleHistory(
      roleId: roleId.isEmpty ? null : roleId,
    );
    history.assignAll(list);
  }

  Future<void> _loadAssignments() async {
    final list = await _repository.getScreeningRegister(includeEnded: true);
    screeningRows.assignAll(list);
  }

  Future<void> _loadEngagements() async {
    final list = await _engagementsRepository.listTenantEngagements();
    engagements.assignAll(list);
  }

  Future<void> setIncludeEnded(bool value) async {
    includeEnded.value = value;
    isLoading.value = true;
    try {
      await _loadRoles();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> setHistoryRoleFilter(String roleId) async {
    historyRoleFilter.value = roleId;
    isLoading.value = true;
    try {
      await _loadHistory();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isLoading.value = false;
    }
  }

  /// Workers currently showing a role on the s 18 screening register.
  List<ScreeningRegisterRowOut> assignmentsForRole(String roleName) {
    return screeningRows
        .where((r) => (r.roleName ?? '') == roleName)
        .toList(growable: false);
  }

  Future<bool> createRole({
    required String roleName,
    bool isRiskAssessed = true,
    String? rationale,
  }) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.createRiskAssessedRole(
        roleName: roleName.trim(),
        isRiskAssessed: isRiskAssessed,
        rationale: rationale,
      );
      await refreshAll();
      if (!Get.testMode) {
        AppToast.success('Role created', roleName.trim());
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Create failed', e.message);
      return false;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Create failed', e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> updateRole(
    RiskAssessedRoleOut role, {
    String? roleName,
    bool? isRiskAssessed,
    String? rationale,
  }) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.patchRiskAssessedRole(
        role.id,
        roleName: roleName,
        isRiskAssessed: isRiskAssessed,
        rationale: rationale,
      );
      await refreshAll();
      if (!Get.testMode) {
        AppToast.success('Role updated', roleName ?? role.roleName);
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> endRole(RiskAssessedRoleOut role) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      final today = DateTime.now();
      await _repository.patchRiskAssessedRole(
        role.id,
        effectiveTo: DateTime(today.year, today.month, today.day),
      );
      await refreshAll();
      if (!Get.testMode) {
        AppToast.success('Role ended', role.roleName);
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('End failed', e.message);
      return false;
    } catch (e) {
      if (!Get.testMode) AppToast.error('End failed', e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> reopenRole(RiskAssessedRoleOut role) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.patchRiskAssessedRole(
        role.id,
        clearEffectiveTo: true,
      );
      await refreshAll();
      if (!Get.testMode) {
        AppToast.success('Role reopened', role.roleName);
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Reopen failed', e.message);
      return false;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Reopen failed', e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
