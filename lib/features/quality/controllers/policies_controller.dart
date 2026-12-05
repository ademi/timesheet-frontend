import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/data/models/document/document_models.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../documents/data/document_pipeline.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../data/models/document_owner_types.dart';
import '../data/models/policy_models.dart';
import '../data/models/quality_json.dart';
import '../data/repositories/quality_repository.dart';

/// Worker option for the acknowledgement matrix.
class PolicyWorkerOption {
  const PolicyWorkerOption({required this.id, required this.name});

  final String id;
  final String name;
}

/// FE-5.4(a) — staff policy library with versioned documents and an
/// acknowledgement matrix.
class PoliciesController extends GetxController {
  PoliciesController({
    required QualityRepository repository,
    required SessionService session,
    DocumentPipeline? documentPipeline,
    EngagementsRepository? engagementsRepository,
  }) : _repository = repository,
       _session = session,
       _documentPipeline = documentPipeline,
       _engagementsRepository = engagementsRepository;

  final QualityRepository _repository;
  final SessionService _session;
  final DocumentPipeline? _documentPipeline;
  final EngagementsRepository? _engagementsRepository;

  final policies = <PolicyOut>[].obs;
  final selected = Rxn<PolicyOut>();
  final acks = <PolicyAckOut>[].obs;
  final workers = <PolicyWorkerOption>[].obs;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final isLoadingAcks = false.obs;
  final errorMessage = RxnString();
  final categoryFilter = RxnString();

  bool get canManage =>
      _session.hasPermission(AppPermissions.qualityPoliciesManage);

  bool get canRead => _session.hasAny(const [
    AppPermissions.qualityPoliciesRead,
    AppPermissions.qualityPoliciesManage,
  ]);

  bool get isReadOnly => canRead && !canManage;

  bool get canUploadDocument => canManage && _documentPipeline != null;

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([loadPolicies(), _loadWorkers()]);
  }

  Future<void> loadPolicies() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      policies.assignAll(
        await _repository.listPolicies(
          category: categoryFilter.value,
          limit: 100,
        ),
      );
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  void setCategoryFilter(String? category) {
    categoryFilter.value = category;
    loadPolicies();
  }

  Future<void> _loadWorkers() async {
    final repo = _engagementsRepository;
    if (repo == null) return;
    try {
      final list = await repo.listTenantEngagements();
      final seen = <String>{};
      final options = <PolicyWorkerOption>[];
      for (final e in list) {
        if (e.contractorId.isEmpty || !seen.add(e.contractorId)) continue;
        options.add(
          PolicyWorkerOption(id: e.contractorId, name: e.displayName),
        );
      }
      workers.assignAll(options);
    } catch (_) {}
  }

  String? workerName(String id) {
    for (final w in workers) {
      if (w.id == id) return w.name;
    }
    return null;
  }

  // --- detail ---------------------------------------------------------------

  Future<void> openPolicy(String id) async {
    try {
      selected.value = await _repository.getPolicy(id);
      await loadAcks(id);
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Policy', e.message);
    }
  }

  void clearSelection() {
    selected.value = null;
    acks.clear();
  }

  Future<void> loadAcks(String policyId) async {
    isLoadingAcks.value = true;
    try {
      acks.assignAll(await _repository.listPolicyAcks(policyId));
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Acknowledgements', e.message);
    } finally {
      isLoadingAcks.value = false;
    }
  }

  // --- create / update ------------------------------------------------------

  Future<PolicyOut?> createPolicy({
    required String title,
    String? category,
    String? version,
    DateTime? effectiveFrom,
    DateTime? reviewDueDate,
    bool requiresWorkerAck = false,
    PlatformFile? file,
  }) async {
    if (!canManage) return null;
    if (title.trim().isEmpty) {
      if (!Get.testMode) AppToast.error('Policy', 'Title is required');
      return null;
    }
    isSaving.value = true;
    try {
      var created = await _repository.createPolicy(
        PolicyRequests.create(
          title: title,
          category: category,
          version: version,
          effectiveFrom: effectiveFrom,
          reviewDueDate: reviewDueDate,
          requiresWorkerAck: requiresWorkerAck,
        ),
      );
      if (file != null) {
        final docId = await _uploadPolicyDocument(created.id, file);
        if (docId != null) {
          created = await _repository.patchPolicy(created.id, {
            'document_id': docId,
          });
        }
      }
      await loadPolicies();
      if (!Get.testMode) AppToast.success('Policies', 'Policy added');
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not add policy', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patchSelected(Map<String, dynamic> body) async {
    final policy = selected.value;
    if (policy == null || !canManage) return false;
    isSaving.value = true;
    try {
      selected.value = await _repository.patchPolicy(policy.id, body);
      await loadPolicies();
      if (!Get.testMode) AppToast.success('Policies', 'Policy updated');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> updateDates({DateTime? effectiveFrom, DateTime? reviewDueDate}) {
    return patchSelected({
      'effective_from': effectiveFrom == null ? null : qjIsoDate(effectiveFrom),
      'review_due_date':
          reviewDueDate == null ? null : qjIsoDate(reviewDueDate),
    });
  }

  Future<bool> setRequiresWorkerAck(bool value) =>
      patchSelected({'requires_worker_ack': value});

  /// New version of the policy text: bumps `version` (and optionally links a
  /// freshly uploaded document in the same step via [replaceDocument]).
  Future<bool> setVersion(String version) {
    final v = version.trim();
    if (v.isEmpty) return Future.value(false);
    return patchSelected({'version': v});
  }

  Future<bool> archiveSelected() => patchSelected({'status': 'archived'});

  /// Pick + upload a policy document (`owner_type=policy`) and link it.
  Future<bool> replaceDocument() async {
    final policy = selected.value;
    if (policy == null || !canUploadDocument) return false;
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return false;
    isSaving.value = true;
    try {
      final docId = await _uploadPolicyDocument(policy.id, result.files.first);
      if (docId == null) return false;
      selected.value = await _repository.patchPolicy(policy.id, {
        'document_id': docId,
      });
      await loadPolicies();
      if (!Get.testMode) AppToast.success('Policies', 'Document uploaded');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<String?> _uploadPolicyDocument(
    String policyId,
    PlatformFile file,
  ) async {
    final pipeline = _documentPipeline;
    final bytes = file.bytes;
    if (pipeline == null || bytes == null || bytes.isEmpty) return null;
    final ext = (file.extension ?? '').toLowerCase();
    final doc = await pipeline.uploadEvidence(
      request: UploadUrlRequest(
        ownerType: DocumentOwnerTypes.policy,
        ownerId: policyId,
        filename: file.name,
        contentType:
            ext == 'pdf'
                ? 'application/pdf'
                : ext == 'png'
                ? 'image/png'
                : (ext == 'jpg' || ext == 'jpeg')
                ? 'image/jpeg'
                : 'application/octet-stream',
        sizeBytes: bytes.length,
        category: 'policy',
      ),
      bytes: bytes,
    );
    return doc.id;
  }

  Future<void> openDocument() async {
    final docId = selected.value?.documentId;
    final pipeline = _documentPipeline;
    if (docId == null || pipeline == null) return;
    try {
      await pipeline.openDocument(docId, ownerType: DocumentOwnerTypes.policy);
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not open document', e.message);
    }
  }

  // --- acknowledgements -----------------------------------------------------

  /// Staff records an acknowledgement on behalf of a worker.
  Future<PolicyAckOut?> recordWorkerAck({
    required String contractorId,
    String method = PolicyAckMethod.inApp,
  }) async {
    final policy = selected.value;
    if (policy == null || !canManage) return null;
    if (contractorId.trim().isEmpty) {
      if (!Get.testMode) {
        AppToast.error('Acknowledgement', 'Choose who is acknowledging');
      }
      return null;
    }
    isSaving.value = true;
    try {
      final created = await _repository.createPolicyAck(
        policy.id,
        PolicyRequests.ack(contractorId: contractorId.trim(), method: method),
      );
      await loadAcks(policy.id);
      if (!Get.testMode) {
        AppToast.success('Acknowledgements', 'Acknowledgement recorded');
      }
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not record', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Acked for the current policy version.
  bool hasWorkerAck(String contractorId) {
    final version = selected.value?.version;
    return acks.any(
      (a) =>
          a.contractorId == contractorId &&
          (version == null ||
              a.policyVersion == null ||
              a.policyVersion == version),
    );
  }

  int get workerAckCount => acks.where((a) => a.isWorker).length;

  /// Workers on the roster with no acknowledgement for the selected policy.
  List<PolicyWorkerOption> get workersMissingAck =>
      workers.where((w) => !hasWorkerAck(w.id)).toList(growable: false);
}
