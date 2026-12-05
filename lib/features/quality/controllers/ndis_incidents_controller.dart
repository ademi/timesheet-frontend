import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/data/models/document/document_models.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../documents/data/document_pipeline.dart';
import '../data/models/document_owner_types.dart';
import '../data/models/domain_audit_event_models.dart';
import '../data/models/ndis_incident_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';
import 'risk_ci_controller.dart';

class NdisIncidentsController extends GetxController {
  NdisIncidentsController({
    required QualityRepository repository,
    required SessionService session,
    DocumentPipeline? documentPipeline,
  }) : _repository = repository,
       _session = session,
       _documentPipeline = documentPipeline;

  final QualityRepository _repository;
  final SessionService _session;
  final DocumentPipeline? _documentPipeline;

  final incidents = <NdisIncidentOut>[].obs;
  final trends = Rxn<NdisIncidentTrendsOut>();
  final selected = Rxn<NdisIncidentOut>();
  final history = <DomainAuditEventOut>[].obs;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final isLoadingDetail = false.obs;
  final errorMessage = RxnString();

  /// Prefill handed over from other registers (e.g. unauthorised restrictive
  /// practice → `unauthorised_rp`). Consumed once in [onInit].
  static NdisIncidentPrefill? pendingCreateIncident;

  /// Set when [pendingCreateIncident] was consumed; the view opens the create
  /// dialog with these values then calls [clearPendingPrefill].
  final pendingPrefill = Rxn<NdisIncidentPrefill>();

  final statusFilter = RxnString();
  final reportableOnly = false.obs;
  final priorityFilter = RxnString();
  final configDisclaimer = RxnString();

  bool get canManage =>
      _session.hasPermission(AppPermissions.qualityIncidentsManage);

  bool get canRead => _session.hasAny([
    AppPermissions.qualityIncidentsRead,
    AppPermissions.qualityIncidentsManage,
  ]);

  bool get isReadOnly => canRead && !canManage;

  List<String> get closeBlockers => selected.value?.closeBlockers ?? const [];

  bool get canCloseSelected => canManage && (selected.value?.canClose ?? false);

  @override
  void onInit() {
    super.onInit();
    _consumePendingCreate();
    refreshAll();
  }

  void _consumePendingCreate() {
    final pending = pendingCreateIncident;
    if (pending == null) return;
    pendingCreateIncident = null;
    if (canManage) pendingPrefill.value = pending;
  }

  void clearPendingPrefill() => pendingPrefill.value = null;

  Future<void> refreshAll() async {
    await Future.wait([loadIncidents(), loadTrends(), _loadConfigDisclaimer()]);
  }

  Future<void> _loadConfigDisclaimer() async {
    try {
      final cfg = await _repository.getConfig();
      final d = cfg['disclaimer']?.toString();
      if (d != null && d.trim().isNotEmpty) {
        configDisclaimer.value = d.trim();
      }
    } catch (_) {
      // Optional helper copy.
    }
  }

  Future<void> loadIncidents() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final list = await _repository.listIncidents(
        status: statusFilter.value,
        isReportable: reportableOnly.value ? true : null,
        limit: 100,
      );
      var filtered = list;
      final prio = priorityFilter.value;
      if (prio != null && prio.isNotEmpty) {
        filtered = list
            .where((i) => i.priority == prio)
            .toList(growable: false);
      }
      incidents.assignAll(filtered);
      final selId = selected.value?.id;
      if (selId != null) {
        final match = filtered.where((i) => i.id == selId);
        if (match.isNotEmpty) {
          selected.value = match.first;
        }
      }
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadTrends() async {
    try {
      final t = await _repository.getIncidentTrends();
      trends.value = t;
    } on AppFailure catch (e) {
      if (!Get.testMode) {
        AppToast.error('Trends', e.message);
      }
    } catch (_) {}
  }

  void setStatusFilter(String? status) {
    statusFilter.value = status;
    loadIncidents();
  }

  void setReportableOnly(bool value) {
    reportableOnly.value = value;
    loadIncidents();
  }

  void setPriorityFilter(String? priority) {
    priorityFilter.value = priority;
    loadIncidents();
  }

  Future<void> openIncident(String id) async {
    isLoadingDetail.value = true;
    errorMessage.value = null;
    try {
      final detail = await _repository.getIncident(id);
      selected.value = detail;
      await _loadHistory(id);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      if (!Get.testMode) AppToast.error('Incident', e.message);
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoadingDetail.value = false;
    }
  }

  void clearSelection() {
    selected.value = null;
    history.clear();
  }

  Future<void> _loadHistory(String id) async {
    try {
      final page = await _repository.listDomainEvents(
        entityType: 'ndis_incident',
        entityId: id,
        limit: 50,
      );
      history.assignAll(page.items);
    } catch (_) {
      history.clear();
    }
  }

  Future<NdisIncidentOut?> createIncident({
    required String title,
    required String description,
    required String category,
    required DateTime becameAwareAt,
    bool? isReportable,
    String? priority,
    String? severity,
    DateTime? occurredAt,
    String? locationText,
    String? visitId,
    List<String> participantIds = const [],
    List<String> workerIds = const [],
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    try {
      final created = await _repository.createIncident({
        'title': title.trim(),
        'description': description.trim(),
        'category': category,
        'became_aware_at': becameAwareAt.toUtc().toIso8601String(),
        if (isReportable != null) 'is_reportable': isReportable,
        if (priority != null) 'priority': priority,
        if (severity != null) 'severity': severity,
        if (occurredAt != null)
          'occurred_at': occurredAt.toUtc().toIso8601String(),
        if (locationText != null && locationText.trim().isNotEmpty)
          'location_text': locationText.trim(),
        if (visitId != null && visitId.isNotEmpty) 'visit_id': visitId,
        if (participantIds.isNotEmpty) 'participant_ids': participantIds,
        if (workerIds.isNotEmpty) 'worker_ids': workerIds,
      });
      await loadIncidents();
      await loadTrends();
      selected.value = created;
      await _loadHistory(created.id);
      if (!Get.testMode) {
        AppToast.success('Incident', 'Incident created');
      }
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not create incident', e.message);
      return null;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Could not create incident', '$e');
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patchSelected(Map<String, dynamic> body) async {
    final id = selected.value?.id;
    if (id == null || !canManage) return false;
    isSaving.value = true;
    try {
      final updated = await _repository.patchIncident(id, body);
      selected.value = updated;
      await loadIncidents();
      await _loadHistory(id);
      if (!Get.testMode) {
        AppToast.success('Incident', 'Incident updated');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', '$e');
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> addCorrectiveAction({
    required String description,
    DateTime? dueDate,
    String? ownerUserId,
  }) async {
    final id = selected.value?.id;
    if (id == null || !canManage) return false;
    isSaving.value = true;
    try {
      await _repository.createIncidentAction(id, {
        'description': description.trim(),
        if (dueDate != null)
          'due_date':
              '${dueDate.year.toString().padLeft(4, '0')}-'
              '${dueDate.month.toString().padLeft(2, '0')}-'
              '${dueDate.day.toString().padLeft(2, '0')}',
        if (ownerUserId != null && ownerUserId.isNotEmpty)
          'owner_user_id': ownerUserId,
      });
      await openIncident(id);
      if (!Get.testMode) {
        AppToast.success('Corrective action', 'Action added');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not add action', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> completeAction(
    String actionId, {
    String? evidenceDocumentId,
  }) async {
    final id = selected.value?.id;
    if (id == null || !canManage) return false;
    isSaving.value = true;
    try {
      await _repository.patchIncidentAction(id, actionId, {
        'status': 'completed',
        if (evidenceDocumentId != null)
          'evidence_document_id': evidenceDocumentId,
      });
      await openIncident(id);
      if (!Get.testMode) {
        AppToast.success('Corrective action', 'Marked complete');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not update action', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<String?> uploadActionEvidence(String actionId) async {
    final pipeline = _documentPipeline;
    final incident = selected.value;
    if (pipeline == null || incident == null || !canManage) {
      if (!Get.testMode) {
        AppToast.error('Upload unavailable', 'Document pipeline not ready');
      }
      return null;
    }
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      if (!Get.testMode) AppToast.error('Upload', 'Could not read file bytes');
      return null;
    }
    isSaving.value = true;
    try {
      final doc = await pipeline.uploadEvidence(
        request: UploadUrlRequest(
          ownerType: DocumentOwnerTypes.ndisIncident,
          ownerId: incident.id,
          filename: file.name,
          contentType:
              file.extension == 'pdf'
                  ? 'application/pdf'
                  : 'application/octet-stream',
          sizeBytes: bytes.length,
          category: 'cap_evidence',
        ),
        bytes: bytes,
      );
      await completeAction(actionId, evidenceDocumentId: doc.id);
      return doc.id;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', e.message);
      return null;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', '$e');
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> closeSelected() async {
    final incident = selected.value;
    if (incident == null || !canManage) return false;
    if (!incident.canClose) {
      if (!Get.testMode) {
        AppToast.error('Cannot close yet', incident.closeBlockers.join('\n'));
      }
      return false;
    }
    isSaving.value = true;
    try {
      final closed = await _repository.closeIncident(incident.id);
      selected.value = closed;
      await loadIncidents();
      await _loadHistory(incident.id);
      if (!Get.testMode) {
        AppToast.success('Incident', 'Incident closed');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Close blocked', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> exportPdf() async {
    final id = selected.value?.id;
    if (id == null) return;
    try {
      final bytes = await _repository.downloadIncidentPdf(id);
      await downloadQualityFile(
        bytes: bytes,
        filename: 'ndis-incident-$id.pdf',
        kind: QualityDownloadKind.pdf,
      );
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('PDF export', e.message);
    }
  }

  void openCreateCiAction() {
    final incident = selected.value;
    if (incident == null) return;
    RiskCiController.pendingCreateCi = {
      'source_type': 'ndis_incident',
      'source_id': incident.id,
      'title': 'CI from incident: ${incident.title}',
      'description': incident.description,
    };
    AppNavigator.go(AppRoutes.staffComplianceRiskCi);
  }
}
