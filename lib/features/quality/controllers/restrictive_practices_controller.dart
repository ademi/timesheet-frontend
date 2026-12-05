import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/data/models/document/document_models.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../clients/data/models/client_models.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../documents/data/document_pipeline.dart';
import '../data/models/document_owner_types.dart';
import '../data/models/ndis_incident_models.dart';
import '../data/models/restrictive_practice_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';
import 'ndis_incidents_controller.dart';

/// Module 2A — authorised restrictive practices, usage log, monthly report.
class RestrictivePracticesController extends GetxController {
  RestrictivePracticesController({
    required QualityRepository repository,
    required SessionService session,
    ClientsRepository? clientsRepository,
    DocumentPipeline? documentPipeline,
  }) : _repository = repository,
       _session = session,
       _clientsRepository = clientsRepository,
       _documentPipeline = documentPipeline;

  final QualityRepository _repository;
  final SessionService _session;
  final ClientsRepository? _clientsRepository;
  final DocumentPipeline? _documentPipeline;

  /// `null` while the tenant config is still loading.
  final module2aEnabled = Rxn<bool>();

  final practices = <RestrictivePracticeOut>[].obs;
  final uses = <RestrictivePracticeUseOut>[].obs;
  final selected = Rxn<RestrictivePracticeOut>();
  final clients = <ClientOut>[].obs;

  final isLoading = false.obs;
  final isLoadingUses = false.obs;
  final isSaving = false.obs;
  final isDownloading = false.obs;
  final errorMessage = RxnString();

  /// Filters on the main register (`client_id`, `status`).
  final clientFilter = RxnString();
  final statusFilter = RxnString();

  /// Month for the Commission report (first day of month).
  final reportMonth = Rx<DateTime>(
    DateTime(DateTime.now().year, DateTime.now().month),
  );

  bool get canManage => _session.hasPermission(AppPermissions.qualityRpManage);

  bool get canRead => _session.hasAny([
    AppPermissions.qualityRpRead,
    AppPermissions.qualityRpManage,
  ]);

  bool get isReadOnly => canRead && !canManage;

  /// Can open Settings → Audit constants to flip `module_2a_enabled`.
  bool get canManageConfig =>
      _session.hasPermission(AppPermissions.tenantsManage);

  /// Can raise an NDIS incident from an unauthorised use.
  bool get canCreateIncident =>
      _session.hasPermission(AppPermissions.qualityIncidentsManage);

  bool get isModuleDisabled => module2aEnabled.value == false;

  String clientName(String clientId) {
    for (final c in clients) {
      if (c.id == clientId) return c.fullName;
    }
    return clientId;
  }

  @override
  void onInit() {
    super.onInit();
    bootstrap();
  }

  Future<void> bootstrap() async {
    await loadModuleFlag();
    if (module2aEnabled.value == false) return;
    await Future.wait([loadClients(), loadPractices()]);
  }

  /// Reads `module_2a_enabled` from `GET /v1/quality/config`.
  Future<void> loadModuleFlag() async {
    try {
      final cfg = await _repository.getQualityConfig();
      module2aEnabled.value = cfg.effective.module2aEnabled ?? false;
    } on AppFailure catch (e) {
      // Config unreadable — let the list call decide (403 module_2a_disabled).
      errorMessage.value = e.message;
      module2aEnabled.value = null;
    } catch (_) {
      module2aEnabled.value = null;
    }
  }

  bool _handleModuleDisabled(AppFailure e) {
    if (e.code != 'module_2a_disabled') return false;
    module2aEnabled.value = false;
    errorMessage.value = null;
    practices.clear();
    uses.clear();
    selected.value = null;
    return true;
  }

  Future<void> loadClients() async {
    final repo = _clientsRepository;
    if (repo == null) return;
    try {
      clients.assignAll(await repo.listClients());
    } catch (_) {
      // Picker is optional — ids still work.
    }
  }

  Future<void> loadPractices() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final list = await _repository.listRestrictivePractices(
        clientId: clientFilter.value,
        status: statusFilter.value,
        limit: 200,
      );
      practices.assignAll(
        list
            .map(
              (p) =>
                  p.clientName == null && clients.isNotEmpty
                      ? _withClientName(p)
                      : p,
            )
            .toList(growable: false),
      );
      module2aEnabled.value ??= true;
      final selId = selected.value?.id;
      if (selId != null) {
        final match = practices.where((p) => p.id == selId);
        if (match.isNotEmpty) selected.value = match.first;
      }
    } on AppFailure catch (e) {
      if (!_handleModuleDisabled(e)) errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  RestrictivePracticeOut _withClientName(RestrictivePracticeOut p) {
    final name = clientName(p.clientId);
    if (name == p.clientId) return p;
    return RestrictivePracticeOut(
      id: p.id,
      tenantId: p.tenantId,
      clientId: p.clientId,
      clientName: name,
      bspDocumentId: p.bspDocumentId,
      practiceType: p.practiceType,
      stateAuthorisationRef: p.stateAuthorisationRef,
      authorisedFrom: p.authorisedFrom,
      authorisedTo: p.authorisedTo,
      practitionerName: p.practitionerName,
      practitionerNdisId: p.practitionerNdisId,
      status: p.status,
      createdAt: p.createdAt,
      updatedAt: p.updatedAt,
    );
  }

  void setClientFilter(String? clientId) {
    clientFilter.value =
        (clientId == null || clientId.isEmpty) ? null : clientId;
    loadPractices();
  }

  void setStatusFilter(String? status) {
    statusFilter.value = status;
    loadPractices();
  }

  // --- Detail + usage log ---------------------------------------------------

  Future<void> openPractice(String id) async {
    final match = practices.where((p) => p.id == id);
    if (match.isNotEmpty) selected.value = match.first;
    await loadUses(id);
  }

  void clearSelection() {
    selected.value = null;
    uses.clear();
  }

  Future<void> loadUses(String practiceId) async {
    isLoadingUses.value = true;
    try {
      uses.assignAll(
        await _repository.listRestrictivePracticeUses(practiceId, limit: 200),
      );
    } on AppFailure catch (e) {
      if (!_handleModuleDisabled(e)) errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoadingUses.value = false;
    }
  }

  Future<RestrictivePracticeOut?> createPractice({
    required String clientId,
    required RestrictivePracticeType type,
    String? stateAuthorisationRef,
    DateTime? authorisedFrom,
    DateTime? authorisedTo,
    String? practitionerName,
    String? practitionerNdisId,
    String? bspDocumentId,
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    try {
      final created = await _repository.createRestrictivePractice(
        RestrictivePracticeOut.toRequestBody(
          clientId: clientId,
          practiceType: type.apiValue,
          stateAuthorisationRef: stateAuthorisationRef,
          authorisedFrom: authorisedFrom,
          authorisedTo: authorisedTo,
          practitionerName: practitionerName,
          practitionerNdisId: practitionerNdisId,
          bspDocumentId: bspDocumentId,
        ),
      );
      await loadPractices();
      if (!Get.testMode) {
        AppToast.success('Restrictive practice', 'Authorised practice saved');
      }
      return created;
    } on AppFailure catch (e) {
      if (!_handleModuleDisabled(e) && !Get.testMode) {
        AppToast.error('Could not save practice', e.message);
      }
      return null;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Could not save practice', '$e');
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
      selected.value = await _repository.patchRestrictivePractice(id, body);
      await loadPractices();
      if (!Get.testMode) {
        AppToast.success('Restrictive practice', 'Practice updated');
      }
      return true;
    } on AppFailure catch (e) {
      if (!_handleModuleDisabled(e) && !Get.testMode) {
        AppToast.error('Update failed', e.message);
      }
      return false;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', '$e');
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Uploads a BSP document (`owner_type=restrictive_practice`) and links it.
  Future<bool> attachBspDocument() async {
    final pipeline = _documentPipeline;
    final practice = selected.value;
    if (pipeline == null || practice == null || !canManage) {
      if (!Get.testMode) {
        AppToast.error('Upload unavailable', 'Document pipeline not ready');
      }
      return false;
    }
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return false;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      if (!Get.testMode) AppToast.error('Upload', 'Could not read file bytes');
      return false;
    }
    isSaving.value = true;
    try {
      final doc = await pipeline.uploadEvidence(
        request: UploadUrlRequest(
          ownerType: DocumentOwnerTypes.restrictivePractice,
          ownerId: practice.id,
          filename: file.name,
          contentType:
              file.extension == 'pdf'
                  ? 'application/pdf'
                  : 'application/octet-stream',
          sizeBytes: bytes.length,
          category: 'bsp',
        ),
        bytes: bytes,
      );
      isSaving.value = false;
      return await patchSelected({'bsp_document_id': doc.id});
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', e.message);
      return false;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', '$e');
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Logs a use. Returns the created row so the view can prompt for an NDIS
  /// incident when [RestrictivePracticeUseOut.needsReportableIncident].
  Future<RestrictivePracticeUseOut?> logUse({
    required DateTime usedAt,
    int? durationMinutes,
    bool? wasAuthorised,
    String? circumstances,
    String? deescalationTried,
    String? visitId,
  }) async {
    final practice = selected.value;
    if (practice == null || !canManage) return null;
    isSaving.value = true;
    try {
      final created = await _repository.createRestrictivePracticeUse(
        practice.id,
        RestrictivePracticeUseOut.toRequestBody(
          usedAt: usedAt,
          durationMinutes: durationMinutes,
          wasAuthorised: wasAuthorised,
          circumstances: circumstances,
          deescalationTried: deescalationTried,
          visitId: visitId,
          clientId: practice.clientId,
        ),
      );
      await loadUses(practice.id);
      if (!Get.testMode) {
        AppToast.success('Usage log', 'Use recorded');
      }
      return created;
    } on AppFailure catch (e) {
      if (!_handleModuleDisabled(e) && !Get.testMode) {
        AppToast.error('Could not log use', e.message);
      }
      return null;
    } catch (e) {
      if (!Get.testMode) AppToast.error('Could not log use', '$e');
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Whether to show the 1-tap "Create NDIS Reportable Incident" prompt.
  bool shouldPromptIncident(RestrictivePracticeUseOut use) =>
      canCreateIncident && use.needsReportableIncident;

  /// Hands the prefill to [NdisIncidentsController] and navigates (category
  /// `unauthorised_rp`). The provider still decides reportability.
  NdisIncidentPrefill? openCreateIncident(
    RestrictivePracticeUseOut use, {
    bool navigate = true,
  }) {
    final practice =
        selected.value ??
        practices.firstWhereOrNull((p) => p.id == use.practiceId);
    if (practice == null || !canCreateIncident) return null;
    final prefill = buildUnauthorisedRpIncidentPrefill(
      practice: practice,
      use: use,
    );
    NdisIncidentsController.pendingCreateIncident = prefill;
    if (navigate) AppNavigator.go(AppRoutes.staffComplianceNdisIncidents);
    return prefill;
  }

  // --- Monthly Commission report ---------------------------------------------

  void setReportMonth(DateTime month) {
    reportMonth.value = DateTime(month.year, month.month);
  }

  String get reportMonthParam =>
      restrictivePracticeReportMonth(reportMonth.value);

  /// Downloads CSV or PDF for [reportMonth]. Returns true when bytes saved.
  Future<bool> downloadMonthlyReport(String format) async {
    final fmt = format == 'pdf' ? 'pdf' : 'csv';
    isDownloading.value = true;
    try {
      final bytes = await _repository.downloadRestrictivePracticesMonthlyReport(
        month: reportMonthParam,
        format: fmt,
      );
      await downloadQualityFile(
        bytes: bytes,
        filename: 'restrictive-practices-$reportMonthParam.$fmt',
        kind: fmt == 'pdf' ? QualityDownloadKind.pdf : QualityDownloadKind.csv,
      );
      return true;
    } on AppFailure catch (e) {
      if (!_handleModuleDisabled(e) && !Get.testMode) {
        AppToast.error('Monthly report', e.message);
      }
      return false;
    } finally {
      isDownloading.value = false;
    }
  }
}
