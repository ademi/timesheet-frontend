import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/data/models/document/document_models.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../documents/data/document_pipeline.dart';
import '../data/models/document_owner_types.dart';
import '../data/models/risk_ci_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';

class RiskCiController extends GetxController {
  RiskCiController({
    required QualityRepository repository,
    required SessionService session,
    DocumentPipeline? documentPipeline,
  }) : _repository = repository,
       _session = session,
       _documentPipeline = documentPipeline;

  final QualityRepository _repository;
  final SessionService _session;
  final DocumentPipeline? _documentPipeline;

  final tabIndex = 0.obs;
  final risks = <OrgRiskOut>[].obs;
  final ciActions = <CiActionOut>[].obs;
  final internalAudits = <InternalAuditOut>[].obs;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final overdueRisksOnly = false.obs;
  final overdueCiOnly = false.obs;

  /// Prefill when navigated from incident/complaint "Create CI Action".
  static Map<String, String>? pendingCreateCi;

  final pendingCiSourceType = RxnString();
  final pendingCiSourceId = RxnString();
  final pendingCiTitle = RxnString();
  final pendingCiDescription = RxnString();

  bool get canManage =>
      _session.hasPermission(AppPermissions.qualityRiskManage);

  bool get canRead => _session.hasAny([
    AppPermissions.qualityRiskRead,
    AppPermissions.qualityRiskManage,
  ]);

  bool get isReadOnly => canRead && !canManage;

  @override
  void onInit() {
    super.onInit();
    _consumePendingCreate();
    refreshAll();
  }

  void _consumePendingCreate() {
    final pending = pendingCreateCi;
    if (pending == null) return;
    pendingCreateCi = null;
    tabIndex.value = 1;
    pendingCiSourceType.value = pending['source_type'];
    pendingCiSourceId.value = pending['source_id'];
    pendingCiTitle.value = pending['title'];
    pendingCiDescription.value = pending['description'];
  }

  Future<void> refreshAll() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      await Future.wait([
        loadRisks(),
        loadCiActions(),
        loadInternalAudits(),
      ]);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadRisks() async {
    try {
      final list = await _repository.listRisks(
        overdueReview: overdueRisksOnly.value ? true : null,
        limit: 100,
      );
      risks.assignAll(list);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    }
  }

  Future<void> loadCiActions() async {
    try {
      final list = await _repository.listCiActions(
        overdue: overdueCiOnly.value ? true : null,
        limit: 100,
      );
      ciActions.assignAll(list);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    }
  }

  Future<void> loadInternalAudits() async {
    try {
      final list = await _repository.listInternalAudits(limit: 100);
      internalAudits.assignAll(list);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    }
  }

  void setOverdueRisksOnly(bool v) {
    overdueRisksOnly.value = v;
    loadRisks();
  }

  void setOverdueCiOnly(bool v) {
    overdueCiOnly.value = v;
    loadCiActions();
  }

  Future<OrgRiskOut?> createRisk({
    required String title,
    required int likelihood,
    required int consequence,
    String category = 'operational',
    String description = '',
    String? controls,
    String? treatmentPlan,
    DateTime? reviewDueDate,
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    try {
      final created = await _repository.createRisk({
        'title': title.trim(),
        'likelihood': likelihood,
        'consequence': consequence,
        'category': category,
        'description': description.trim(),
        if (controls != null && controls.trim().isNotEmpty)
          'controls': controls.trim(),
        if (treatmentPlan != null && treatmentPlan.trim().isNotEmpty)
          'treatment_plan': treatmentPlan.trim(),
        if (reviewDueDate != null)
          'review_due_date': _isoDate(reviewDueDate),
      });
      await loadRisks();
      if (!Get.testMode) AppToast.success('Risk register', 'Risk added');
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not create risk', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patchRisk(String id, Map<String, dynamic> body) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.patchRisk(id, body);
      await loadRisks();
      if (!Get.testMode) AppToast.success('Risk register', 'Risk updated');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<CiActionOut?> createCiAction({
    required String title,
    String description = '',
    String sourceType = 'manual',
    String? sourceId,
    DateTime? dueDate,
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    try {
      final created = await _repository.createCiAction({
        'title': title.trim(),
        'description': description.trim(),
        'source_type': sourceType,
        if (sourceId != null && sourceId.isNotEmpty) 'source_id': sourceId,
        if (dueDate != null) 'due_date': _isoDate(dueDate),
      });
      pendingCiSourceType.value = null;
      pendingCiSourceId.value = null;
      pendingCiTitle.value = null;
      pendingCiDescription.value = null;
      await loadCiActions();
      if (!Get.testMode) {
        AppToast.success('Continuous improvement', 'CI action created');
      }
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not create CI action', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> closeCiAction(
    String id, {
    String? closureEvidence,
    String? evidenceDocumentId,
  }) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.patchCiAction(id, {
        'status': 'closed',
        if (closureEvidence != null) 'closure_evidence': closureEvidence,
        if (evidenceDocumentId != null)
          'evidence_document_id': evidenceDocumentId,
      });
      await loadCiActions();
      if (!Get.testMode) {
        AppToast.success('Continuous improvement', 'CI action closed');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Close failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<String?> uploadCiEvidence(String ciActionId) async {
    final pipeline = _documentPipeline;
    if (pipeline == null || !canManage) return null;
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) return null;
    isSaving.value = true;
    try {
      final doc = await pipeline.uploadEvidence(
        request: UploadUrlRequest(
          ownerType: DocumentOwnerTypes.ciAction,
          ownerId: ciActionId,
          filename: file.name,
          contentType: file.extension == 'pdf'
              ? 'application/pdf'
              : 'application/octet-stream',
          sizeBytes: bytes.length,
          category: 'closure_evidence',
        ),
        bytes: bytes,
      );
      await closeCiAction(ciActionId, evidenceDocumentId: doc.id);
      return doc.id;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<InternalAuditOut?> createInternalAudit({
    required String title,
    String? standardScope,
    DateTime? scheduledDate,
    String? auditorName,
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    try {
      final created = await _repository.createInternalAudit({
        'title': title.trim(),
        if (standardScope != null && standardScope.trim().isNotEmpty)
          'standard_scope': standardScope.trim(),
        if (scheduledDate != null) 'scheduled_date': _isoDate(scheduledDate),
        if (auditorName != null && auditorName.trim().isNotEmpty)
          'auditor_name': auditorName.trim(),
      });
      await loadInternalAudits();
      if (!Get.testMode) {
        AppToast.success('Internal audit', 'Audit scheduled');
      }
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not create audit', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> completeInternalAuditAndCreateFinding({
    required String auditId,
    required String findingsSummary,
    required String ciTitle,
  }) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.patchInternalAudit(auditId, {
        'status': 'completed',
        'completed_date': _isoDate(DateTime.now()),
        'findings_summary': findingsSummary.trim(),
      });
      await _repository.createCiAction({
        'title': ciTitle.trim(),
        'description': findingsSummary.trim(),
        'source_type': 'internal_audit',
        'source_id': auditId,
      });
      await Future.wait([loadInternalAudits(), loadCiActions()]);
      if (!Get.testMode) {
        AppToast.success(
          'Internal audit',
          'Audit completed and CI finding created',
        );
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not complete audit', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> exportRisks({String format = 'csv'}) async {
    await _export(
      () => _repository.exportRisks(format: format),
      'org-risks.$format',
      format,
    );
  }

  Future<void> exportCi({String format = 'csv'}) async {
    await _export(
      () => _repository.exportCiActions(format: format),
      'ci-actions.$format',
      format,
    );
  }

  Future<void> exportInternalAudits({String format = 'csv'}) async {
    await _export(
      () => _repository.exportInternalAudits(format: format),
      'internal-audits.$format',
      format,
    );
  }

  Future<void> _export(
    Future<List<int>> Function() fetch,
    String filename,
    String format,
  ) async {
    try {
      final bytes = await fetch();
      await downloadQualityFile(
        bytes: bytes,
        filename: filename,
        kind: format == 'pdf'
            ? QualityDownloadKind.pdf
            : QualityDownloadKind.csv,
      );
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Export failed', e.message);
    }
  }

  static String _isoDate(DateTime d) {
    final local = DateTime(d.year, d.month, d.day);
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}
