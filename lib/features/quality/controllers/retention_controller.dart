import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/models/retention_models.dart';
import '../data/repositories/quality_repository.dart';

class RetentionController extends GetxController {
  RetentionController({
    required QualityRepository repository,
    required SessionService session,
  }) : _repository = repository,
       _session = session;

  final QualityRepository _repository;
  final SessionService _session;

  final policies = <RetentionPolicyOut>[].obs;
  final holds = <LegalHoldOut>[].obs;
  final archived = <ArchivedRecordOut>[].obs;
  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final tabIndex = 0.obs;
  final archivedTypeFilter = ''.obs; // '' | client | worker_engagement

  bool get canRead =>
      _session.hasPermission(AppPermissions.complianceRetentionRead);

  bool get canManage =>
      _session.hasPermission(AppPermissions.complianceRetentionManage);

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
        _loadPolicies(),
        _loadHolds(),
        _loadArchived(),
      ]);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadPolicies() async {
    final list = await _repository.listRetentionPolicies();
    policies.assignAll(list);
  }

  Future<void> _loadHolds({bool activeOnly = true}) async {
    final list = await _repository.listLegalHolds(activeOnly: activeOnly);
    holds.assignAll(list);
  }

  Future<void> _loadArchived() async {
    final type = archivedTypeFilter.value.trim();
    final page = await _repository.listArchivedRecords(
      recordType: type.isEmpty ? null : type,
      limit: 100,
    );
    archived.assignAll(page.items);
  }

  Future<void> setArchivedTypeFilter(String value) async {
    archivedTypeFilter.value = value;
    isLoading.value = true;
    try {
      await _loadArchived();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> placeHold({
    required String scopeType,
    required String scopeId,
    required String reason,
    DateTime? reviewAt,
  }) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.createLegalHold(
        scopeType: scopeType,
        scopeId: scopeId,
        reason: reason,
        reviewAt: reviewAt,
      );
      AppToast.success('Legal hold', 'Hold placed');
      await _loadHolds();
      await _loadArchived();
      return true;
    } on AppFailure catch (e) {
      AppToast.error('Legal hold', e.message);
      return false;
    } catch (e) {
      AppToast.error('Legal hold', e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> releaseHold(String id, {String? releaseNote}) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.releaseLegalHold(id, releaseNote: releaseNote);
      AppToast.success('Legal hold', 'Hold released');
      await _loadHolds();
      await _loadArchived();
      return true;
    } on AppFailure catch (e) {
      AppToast.error('Legal hold', e.message);
      return false;
    } catch (e) {
      AppToast.error('Legal hold', e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
