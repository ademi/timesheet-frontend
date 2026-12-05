import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/models/key_personnel_models.dart';
import '../data/repositories/quality_repository.dart';

/// FE-5.4(c) — Settings → Key personnel suitability register.
class KeyPersonnelController extends GetxController {
  KeyPersonnelController({
    required QualityRepository repository,
    required SessionService session,
  }) : _repository = repository,
       _session = session;

  /// Permissions that unlock the register (read).
  static const readAnyOf = AppPermissions.keyPersonnelReadAnyOf;

  final QualityRepository _repository;
  final SessionService _session;

  final people = <KeyPersonnelOut>[].obs;
  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final showFormer = false.obs;

  bool get canRead => _session.hasAny(readAnyOf);

  bool get canManage => _session.hasAny(const [
    AppPermissions.tenantsManage,
    AppPermissions.qualityPoliciesManage,
  ]);

  bool get isReadOnly => canRead && !canManage;

  List<KeyPersonnelOut> get visible =>
      showFormer.value
          ? people.toList(growable: false)
          : people.where((p) => p.isCurrent()).toList(growable: false);

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      people.assignAll(await _repository.listKeyPersonnel());
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<KeyPersonnelOut?> create({
    required String fullName,
    String? roleTitle,
    DateTime? startDate,
    DateTime? endDate,
    String? workerScreeningRef,
    DateTime? suitabilityCheckedAt,
    DateTime? conflictDeclaredAt,
  }) async {
    if (!canManage) return null;
    if (fullName.trim().isEmpty) {
      if (!Get.testMode) AppToast.error('Key personnel', 'Name is required');
      return null;
    }
    isSaving.value = true;
    try {
      final created = await _repository.createKeyPersonnel(
        KeyPersonnelRequests.create(
          fullName: fullName,
          roleTitle: roleTitle,
          startDate: startDate,
          endDate: endDate,
          workerScreeningRef: workerScreeningRef,
          suitabilityCheckedAt: suitabilityCheckedAt,
          conflictDeclaredAt: conflictDeclaredAt,
        ),
      );
      await load();
      if (!Get.testMode) AppToast.success('Key personnel', 'Person added');
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not add person', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patch(KeyPersonnelOut person, Map<String, dynamic> body) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      final updated = await _repository.patchKeyPersonnel(person.id, body);
      final i = people.indexWhere((p) => p.id == person.id);
      if (i >= 0) people[i] = updated;
      if (!Get.testMode) AppToast.success('Key personnel', 'Record updated');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> markSuitabilityChecked(KeyPersonnelOut p, {DateTime? on}) =>
      patch(
        p,
        KeyPersonnelRequests.patch(suitabilityCheckedAt: on ?? DateTime.now()),
      );

  Future<bool> markConflictDeclared(KeyPersonnelOut p, {DateTime? on}) => patch(
    p,
    KeyPersonnelRequests.patch(conflictDeclaredAt: on ?? DateTime.now()),
  );

  Future<bool> endRole(KeyPersonnelOut p, {DateTime? on}) =>
      patch(p, KeyPersonnelRequests.patch(endDate: on ?? DateTime.now()));
}
