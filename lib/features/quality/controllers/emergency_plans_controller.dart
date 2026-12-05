import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/data/models/document/document_models.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../documents/data/document_pipeline.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../../sil/data/repositories/sil_repository.dart';
import '../data/models/document_owner_types.dart';
import '../data/models/emergency_plan_models.dart';
import '../data/repositories/quality_repository.dart';

/// Picker option for ack subjects / scope targets.
class EmergencyPlanOption {
  const EmergencyPlanOption({required this.id, required this.name});

  final String id;
  final String name;
}

/// FE-4.8 — staff register of org / site / SIL-house emergency plans.
class EmergencyPlansController extends GetxController {
  EmergencyPlansController({
    required QualityRepository repository,
    required SessionService session,
    DocumentPipeline? documentPipeline,
    SilRepository? silRepository,
    ClientsRepository? clientsRepository,
    EngagementsRepository? engagementsRepository,
  }) : _repository = repository,
       _session = session,
       _documentPipeline = documentPipeline,
       _silRepository = silRepository,
       _clientsRepository = clientsRepository,
       _engagementsRepository = engagementsRepository;

  final QualityRepository _repository;
  final SessionService _session;
  final DocumentPipeline? _documentPipeline;
  final SilRepository? _silRepository;
  final ClientsRepository? _clientsRepository;
  final EngagementsRepository? _engagementsRepository;

  final plans = <EmergencyPlanOut>[].obs;
  final selected = Rxn<EmergencyPlanOut>();
  final acks = <EmergencyPlanAckOut>[].obs;

  final houses = <EmergencyPlanOption>[].obs;
  final workers = <EmergencyPlanOption>[].obs;
  final participants = <EmergencyPlanOption>[].obs;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final isLoadingAcks = false.obs;
  final errorMessage = RxnString();
  final scopeFilter = RxnString();

  bool get canManage =>
      _session.hasPermission(AppPermissions.qualityPoliciesManage);

  bool get canRead => _session.hasAny([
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
    await Future.wait([loadPlans(), _loadLookups()]);
  }

  Future<void> loadPlans() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final list = await _repository.listEmergencyPlans(
        scope: scopeFilter.value,
        limit: 100,
      );
      plans.assignAll(list);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  void setScopeFilter(String? scope) {
    scopeFilter.value = scope;
    loadPlans();
  }

  Future<void> _loadLookups() async {
    final sil = _silRepository;
    if (sil != null) {
      try {
        final list = await sil.listHouses();
        houses.assignAll(
          list
              .where((h) => h.isActive)
              .map((h) => EmergencyPlanOption(id: h.id, name: h.name)),
        );
      } catch (_) {}
    }
    final clients = _clientsRepository;
    if (clients != null) {
      try {
        final list = await clients.listClients();
        participants.assignAll(
          list.map((c) => EmergencyPlanOption(id: c.id, name: c.fullName)),
        );
      } catch (_) {}
    }
    final engagements = _engagementsRepository;
    if (engagements != null) {
      try {
        final list = await engagements.listTenantEngagements();
        final seen = <String>{};
        final options = <EmergencyPlanOption>[];
        for (final e in list) {
          if (e.contractorId.isEmpty || !seen.add(e.contractorId)) continue;
          options.add(
            EmergencyPlanOption(id: e.contractorId, name: e.displayName),
          );
        }
        workers.assignAll(options);
      } catch (_) {}
    }
  }

  String? houseName(String? id) {
    if (id == null) return null;
    for (final h in houses) {
      if (h.id == id) return h.name;
    }
    return null;
  }

  String? subjectName(String type, String id) {
    final list =
        type == EmergencyAckSubjectType.worker ? workers : participants;
    for (final o in list) {
      if (o.id == id) return o.name;
    }
    return null;
  }

  // --- Detail -----------------------------------------------------------------

  Future<void> openPlan(String id) async {
    try {
      selected.value = await _repository.getEmergencyPlan(id);
      await loadAcks(id);
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Emergency plan', e.message);
    }
  }

  void clearSelection() {
    selected.value = null;
    acks.clear();
  }

  Future<void> loadAcks(String planId) async {
    isLoadingAcks.value = true;
    try {
      final list = await _repository.listEmergencyPlanAcks(planId);
      acks.assignAll(list);
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Acknowledgements', e.message);
    } finally {
      isLoadingAcks.value = false;
    }
  }

  // --- Create / update --------------------------------------------------------

  /// Validates scope and returns an error message (or `null` when OK).
  String? validateScope(String scope, String? scopeId) =>
      EmergencyPlanScope.validate(scope, scopeId);

  Future<EmergencyPlanOut?> createPlan({
    required String title,
    required String scope,
    String? scopeId,
    String? description,
    DateTime? reviewDueDate,
    DateTime? lastTestedOn,
    PlatformFile? file,
  }) async {
    if (!canManage) return null;
    if (title.trim().isEmpty) {
      if (!Get.testMode) AppToast.error('Emergency plan', 'Title is required');
      return null;
    }
    final scopeError = validateScope(scope, scopeId);
    if (scopeError != null) {
      if (!Get.testMode) AppToast.error('Emergency plan', scopeError);
      return null;
    }
    isSaving.value = true;
    try {
      var created = await _repository.createEmergencyPlan(
        EmergencyPlanRequests.create(
          title: title,
          scope: scope,
          scopeId: scopeId,
          description: description,
          reviewDueDate: reviewDueDate,
          lastTestedOn: lastTestedOn,
        ),
      );
      if (file != null) {
        final docId = await _uploadPlanDocument(created.id, file);
        if (docId != null) {
          created = await _repository.patchEmergencyPlan(created.id, {
            'document_id': docId,
          });
        }
      }
      await loadPlans();
      if (!Get.testMode) {
        AppToast.success('Emergency plans', 'Plan added');
      }
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not add plan', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patchSelected(Map<String, dynamic> body) async {
    final plan = selected.value;
    if (plan == null || !canManage) return false;
    isSaving.value = true;
    try {
      selected.value = await _repository.patchEmergencyPlan(plan.id, body);
      await loadPlans();
      if (!Get.testMode) AppToast.success('Emergency plans', 'Plan updated');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> updateDates({DateTime? reviewDueDate, DateTime? lastTestedOn}) {
    return patchSelected({
      'review_due_date':
          reviewDueDate == null
              ? null
              : EmergencyPlanRequests.isoDate(reviewDueDate),
      'last_tested_on':
          lastTestedOn == null
              ? null
              : EmergencyPlanRequests.isoDate(lastTestedOn),
    });
  }

  Future<bool> archiveSelected() => patchSelected({'status': 'archived'});

  /// Pick + upload a plan document for the selected plan and link it.
  Future<bool> replaceDocument() async {
    final plan = selected.value;
    if (plan == null || !canUploadDocument) return false;
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return false;
    isSaving.value = true;
    try {
      final docId = await _uploadPlanDocument(plan.id, result.files.first);
      if (docId == null) return false;
      selected.value = await _repository.patchEmergencyPlan(plan.id, {
        'document_id': docId,
      });
      await loadPlans();
      if (!Get.testMode) {
        AppToast.success('Emergency plans', 'Document uploaded');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<String?> _uploadPlanDocument(String planId, PlatformFile file) async {
    final pipeline = _documentPipeline;
    final bytes = file.bytes;
    if (pipeline == null || bytes == null || bytes.isEmpty) return null;
    final ext = (file.extension ?? '').toLowerCase();
    final doc = await pipeline.uploadEvidence(
      request: UploadUrlRequest(
        ownerType: DocumentOwnerTypes.emergencyPlan,
        ownerId: planId,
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
        category: 'emergency_plan',
      ),
      bytes: bytes,
    );
    return doc.id;
  }

  Future<void> openDocument() async {
    final plan = selected.value;
    final docId = plan?.documentId;
    final pipeline = _documentPipeline;
    if (docId == null || pipeline == null) return;
    try {
      await pipeline.openDocument(
        docId,
        ownerType: DocumentOwnerTypes.emergencyPlan,
      );
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not open document', e.message);
    }
  }

  // --- Acknowledgements -------------------------------------------------------

  /// Staff records an acknowledgement for a worker or participant.
  Future<EmergencyPlanAckOut?> recordAck({
    required String subjectType,
    required String subjectId,
    String method = EmergencyAckMethod.inApp,
  }) async {
    final plan = selected.value;
    if (plan == null || !canManage) return null;
    if (!EmergencyAckSubjectType.all.contains(subjectType)) return null;
    if (subjectId.trim().isEmpty) {
      if (!Get.testMode) {
        AppToast.error('Acknowledgement', 'Choose who is acknowledging');
      }
      return null;
    }
    isSaving.value = true;
    try {
      final created = await _repository.createEmergencyPlanAck(
        plan.id,
        EmergencyPlanRequests.ack(
          subjectType: subjectType,
          subjectId: subjectId.trim(),
          method: method,
        ),
      );
      await loadAcks(plan.id);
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

  bool hasAck(String subjectType, String subjectId) =>
      acks.any((a) => a.subjectType == subjectType && a.subjectId == subjectId);

  int ackCountFor(String subjectType) =>
      acks.where((a) => a.subjectType == subjectType).length;

  /// Workers on the roster with no acknowledgement for the selected plan.
  List<EmergencyPlanOption> get workersMissingAck => workers
      .where((w) => !hasAck(EmergencyAckSubjectType.worker, w.id))
      .toList(growable: false);

  List<EmergencyPlanOption> get participantsMissingAck => participants
      .where((p) => !hasAck(EmergencyAckSubjectType.participant, p.id))
      .toList(growable: false);
}
