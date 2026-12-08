import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/data/models/document/document_models.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/routes/middlewares/auth_route_utils.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../clients/data/models/client_models.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../documents/data/document_pipeline.dart';
import '../data/models/audit_cycle_models.dart';
import '../data/models/audit_pack_models.dart';
import '../data/models/document_owner_types.dart';
import '../data/models/quality_config_models.dart';
import '../data/models/quality_json.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';
import 'risk_ci_controller.dart';

/// Outcome of generating one participant evidence pack from a cycle.
class CyclePackResult {
  const CyclePackResult({
    required this.participant,
    this.pack,
    this.errorMessage,
  });

  final AuditCycleParticipantOut participant;
  final AuditPackOut? pack;
  final String? errorMessage;

  bool get ok => pack != null;
}

/// FE-5.1 / FE-5.2 / FE-5.3 — audit cycles, participant opt-outs, CAP tracker
/// and (feature-flagged) external auditor share links.
class AuditCyclesController extends GetxController {
  /// Fallback sample-size caveat, shown only if the API sends no disclaimer.
  static const fallbackSampleDisclaimer =
      'Indicative only — your auditor decides the final sample.';

  AuditCyclesController({
    required QualityRepository repository,
    required SessionService session,
    ClientsRepository? clientsRepository,
    DocumentPipeline? documentPipeline,
    String? Function()? currentUserId,
  }) : _repository = repository,
       _session = session,
       _clientsRepository = clientsRepository,
       _documentPipeline = documentPipeline,
       _currentUserId = currentUserId;

  final QualityRepository _repository;
  final SessionService _session;
  final ClientsRepository? _clientsRepository;
  final DocumentPipeline? _documentPipeline;
  final String? Function()? _currentUserId;

  // --- state ----------------------------------------------------------------

  final cycles = <AuditCycleOut>[].obs;
  final selected = Rxn<AuditCycleOut>();
  final participants = <AuditCycleParticipantOut>[].obs;
  final caps = <CapOut>[].obs;
  final shareLinks = <AuditorShareLinkOut>[].obs;
  final clients = <ClientOut>[].obs;
  final sampleSize = Rxn<SampleSizeOut>();
  final config = Rxn<QualityConfigOut>();
  final packResults = <CyclePackResult>[].obs;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final isLoadingDetail = false.obs;
  final isLoadingSampleSize = false.obs;
  final isGeneratingPacks = false.obs;
  final errorMessage = RxnString();

  /// Set by the `/audit-cycles/:id/caps` deep link; the view scrolls to CAPs.
  final scrollToCaps = false.obs;

  // --- permissions ----------------------------------------------------------

  bool get canManage =>
      _session.hasPermission(AppPermissions.qualityRiskManage);

  bool get canRead => _session.hasAny(const [
    AppPermissions.qualityRiskRead,
    AppPermissions.qualityRiskManage,
    AppPermissions.qualityAuditPacksExport,
    AppPermissions.auditDomainView,
  ]);

  bool get isReadOnly => canRead && !canManage;

  /// Generating participant packs needs the audit-pack export permission.
  bool get canGeneratePacks =>
      canManage &&
      _session.hasPermission(AppPermissions.qualityAuditPacksExport);

  bool get canUploadDocument => canManage && _documentPipeline != null;

  bool get canPickClients => _clientsRepository != null;

  // --- config-derived -------------------------------------------------------

  /// Tenant `cap_default_due_days` — never hard-coded in the client.
  int? get capDefaultDueDays => config.value?.effective.capDefaultDueDays;

  /// Pre-filled CAP due date, or `null` when the config is not loaded.
  DateTime? defaultCapDueDate({DateTime? now}) =>
      CapRequests.defaultDueDate(defaultDays: capDefaultDueDays, from: now);

  /// `audit_external_share` feature flag from the tenant quality config.
  bool get shareEnabled =>
      config.value?.effective.auditExternalShareEnabled ?? false;

  bool get canViewShareLinks => shareEnabled && canRead;

  bool get canMintShare => shareEnabled && canManage;

  // --- lifecycle ------------------------------------------------------------

  @override
  void onInit() {
    super.onInit();
    loadConfig();
    loadCycles();
    final deepLinkId = routeParam('id');
    if (deepLinkId != null) {
      scrollToCaps.value = true;
      openCycle(deepLinkId);
    }
  }

  Future<void> loadConfig() async {
    try {
      config.value = await _repository.getQualityConfig();
    } catch (_) {
      // Readers without tenant-config access: CAP default + share stay hidden.
    }
  }

  Future<void> loadCycles() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      cycles.assignAll(await _repository.listAuditCycles());
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  // --- cycles ---------------------------------------------------------------

  Future<AuditCycleOut?> createCycle({
    required String auditType,
    String? auditorOrg,
    DateTime? scheduledStage1At,
    DateTime? scheduledStage2At,
    DateTime? samplePeriodFrom,
    DateTime? samplePeriodTo,
    String? notes,
  }) async {
    if (!canManage) return null;
    if (!AuditCycleType.all.contains(auditType)) {
      if (!Get.testMode) AppToast.error('Audit cycle', 'Choose an audit type');
      return null;
    }
    isSaving.value = true;
    try {
      final created = await _repository.createAuditCycle(
        AuditCycleRequests.create(
          auditType: auditType,
          auditorOrg: auditorOrg,
          scheduledStage1At: scheduledStage1At,
          scheduledStage2At: scheduledStage2At,
          samplePeriodFrom: samplePeriodFrom,
          samplePeriodTo: samplePeriodTo,
          notes: notes,
        ),
      );
      await loadCycles();
      if (!Get.testMode) AppToast.success('Audit cycles', 'Cycle created');
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not create cycle', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patchSelectedCycle(Map<String, dynamic> body) async {
    final cycle = selected.value;
    if (cycle == null || !canManage) return false;
    isSaving.value = true;
    try {
      selected.value = await _repository.patchAuditCycle(cycle.id, body);
      await loadCycles();
      if (!Get.testMode) AppToast.success('Audit cycles', 'Cycle updated');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> openCycle(String id) async {
    isLoadingDetail.value = true;
    try {
      selected.value = await _repository.getAuditCycle(id);
      packResults.clear();
      sampleSize.value = null;
      if (config.value == null) await loadConfig();
      await Future.wait([
        loadParticipants(),
        loadCaps(),
        loadShareLinks(),
        loadClients(),
      ]);
      await loadSampleSize();
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Audit cycle', e.message);
    } finally {
      isLoadingDetail.value = false;
    }
  }

  void clearSelection() {
    selected.value = null;
    participants.clear();
    caps.clear();
    shareLinks.clear();
    sampleSize.value = null;
    packResults.clear();
    scrollToCaps.value = false;
  }

  // --- participants & opt-outs ----------------------------------------------

  Future<void> loadParticipants() async {
    final id = selected.value?.id;
    if (id == null) return;
    try {
      participants.assignAll(await _repository.listAuditCycleParticipants(id));
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Participants', e.message);
    }
  }

  Future<void> loadClients() async {
    final repo = _clientsRepository;
    if (repo == null || clients.isNotEmpty) return;
    try {
      final list = await repo.listClients();
      clients.assignAll(list.where((c) => c.status != 'archived'));
    } catch (_) {}
  }

  String participantName(AuditCycleParticipantOut p) {
    final name = p.clientName;
    if (name != null && name.isNotEmpty) return name;
    for (final c in clients) {
      if (c.id == p.clientId) return c.fullName;
    }
    return p.clientId;
  }

  /// Clients not yet on the cycle.
  List<ClientOut> get addableClients {
    final onCycle = participants.map((p) => p.clientId).toSet();
    return clients.where((c) => !onCycle.contains(c.id)).toList();
  }

  Future<int> addParticipants(List<String> clientIds) async {
    final cycle = selected.value;
    if (cycle == null || !canManage || clientIds.isEmpty) return 0;
    isSaving.value = true;
    var added = 0;
    try {
      for (final id in clientIds) {
        try {
          await _repository.createAuditCycleParticipant(
            cycle.id,
            AuditCycleRequests.addParticipant(id),
          );
          added++;
        } on AppFailure catch (e) {
          if (!Get.testMode) {
            AppToast.error('Could not add participant', e.message);
          }
        }
      }
      await loadParticipants();
      await loadSampleSize();
      return added;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> _patchParticipant(
    AuditCycleParticipantOut p,
    Map<String, dynamic> body,
  ) async {
    final cycle = selected.value;
    if (cycle == null || !canManage) return false;
    isSaving.value = true;
    try {
      final updated = await _repository.patchAuditCycleParticipant(
        cycle.id,
        p.id,
        body,
      );
      final i = participants.indexWhere((x) => x.id == p.id);
      if (i >= 0) {
        // PATCH response often omits client_display_name — keep the label.
        final name = updated.clientName ?? p.clientName;
        participants[i] =
            name == updated.clientName
                ? updated
                : AuditCycleParticipantOut(
                  id: updated.id,
                  cycleId: updated.cycleId,
                  clientId: updated.clientId,
                  clientName: name,
                  notifiedAt: updated.notifiedAt,
                  method: updated.method,
                  optedOut: updated.optedOut,
                  optedOutAt: updated.optedOutAt,
                  selectedInSample: updated.selectedInSample,
                  auditPackId: updated.auditPackId,
                );
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> markNotified(AuditCycleParticipantOut p, {String? method}) =>
      _patchParticipant(
        p,
        AuditCycleRequests.participantPatch(notified: true, method: method),
      );

  /// Opt-out toggle. Opting out clears the sample selection server-side, so
  /// only `opted_out` is sent (never together with `selected_in_sample`).
  Future<bool> setOptedOut(AuditCycleParticipantOut p, bool optedOut) async {
    final ok = await _patchParticipant(
      p,
      AuditCycleRequests.participantPatch(optedOut: optedOut),
    );
    if (ok) await loadSampleSize();
    return ok;
  }

  Future<bool> setSelected(AuditCycleParticipantOut p, bool value) async {
    if (value && p.optedOut) {
      if (!Get.testMode) {
        AppToast.error(
          'Sample selection',
          'This participant has opted out and cannot be sampled',
        );
      }
      return false;
    }
    return _patchParticipant(
      p,
      AuditCycleRequests.participantPatch(selectedInSample: value),
    );
  }

  int get eligiblePopulation => participants.where((p) => !p.optedOut).length;

  int get optedOutCount => participants.where((p) => p.optedOut).length;

  int get notifiedCount => participants.where((p) => p.isNotified).length;

  List<AuditCycleParticipantOut> get sampledParticipants =>
      participants.where((p) => p.canGeneratePack).toList(growable: false);

  // --- sample size ----------------------------------------------------------

  /// `GET .../sample-size?population=` — defaults to the non-opted-out count.
  Future<void> loadSampleSize({int? population}) async {
    final id = selected.value?.id;
    if (id == null) return;
    final pop = population ?? eligiblePopulation;
    if (pop <= 0) {
      sampleSize.value = null;
      return;
    }
    isLoadingSampleSize.value = true;
    try {
      sampleSize.value = await _repository.getAuditCycleSampleSize(
        id,
        population: pop,
      );
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Sample size', e.message);
    } finally {
      isLoadingSampleSize.value = false;
    }
  }

  /// Disclaimer to show beside the number: the API text, else a fallback.
  String get sampleDisclaimer {
    final d = sampleSize.value?.disclaimer ?? '';
    return d.isNotEmpty ? d : fallbackSampleDisclaimer;
  }

  // --- evidence packs for sampled participants ------------------------------

  /// Creates one `scope_type=participant` pack per sampled, non-opted-out
  /// participant. Failures are collected per row; the batch never aborts.
  Future<List<CyclePackResult>> generatePacksForSelected({
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final cycle = selected.value;
    if (cycle == null || !canGeneratePacks) return const [];
    final from = dateFrom ?? cycle.samplePeriodFrom;
    final to = dateTo ?? cycle.samplePeriodTo;
    if (from == null || to == null) {
      if (!Get.testMode) {
        AppToast.error(
          'Evidence packs',
          'Set a sample period on the cycle (or pick dates) first',
        );
      }
      return const [];
    }
    final targets = sampledParticipants;
    if (targets.isEmpty) {
      if (!Get.testMode) {
        AppToast.error(
          'Evidence packs',
          'Select at least one participant in the sample first',
        );
      }
      return const [];
    }
    isGeneratingPacks.value = true;
    packResults.clear();
    try {
      for (final p in targets) {
        try {
          final pack = await _repository.createAuditPack(
            scopeType: AuditPackScopeType.participant.apiValue,
            scopeId: p.clientId,
            dateFrom: from,
            dateTo: to,
            idempotencyKey:
                'fe-cycle-${cycle.id}-${p.clientId}-'
                '${qjIsoDate(from)}-${qjIsoDate(to)}',
          );
          packResults.add(CyclePackResult(participant: p, pack: pack));
        } on AppFailure catch (e) {
          packResults.add(
            CyclePackResult(participant: p, errorMessage: e.message),
          );
        }
      }
      if (!Get.testMode) {
        final ok = packResults.where((r) => r.ok).length;
        AppToast.success(
          'Evidence packs',
          '$ok of ${packResults.length} pack(s) requested',
        );
      }
      return packResults.toList(growable: false);
    } finally {
      isGeneratingPacks.value = false;
    }
  }

  void openEvidencePacks() =>
      AppNavigator.go(AppRoutes.staffComplianceEvidencePacks);

  // --- CAPs -----------------------------------------------------------------

  Future<void> loadCaps() async {
    final id = selected.value?.id;
    if (id == null) return;
    try {
      caps.assignAll(await _repository.listCaps(id));
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('CAPs', e.message);
    }
  }

  String? get currentUserId => _currentUserId?.call();

  Future<CapOut?> createCap({
    required String findingRating,
    required String findingDescription,
    String? standardCode,
    String? rootCause,
    String? actionPlan,
    bool assignToMe = false,
    DateTime? dueDate,
    bool createCiAction = false,
  }) async {
    final cycle = selected.value;
    if (cycle == null || !canManage) return null;
    if (!CapFindingRating.all.contains(findingRating)) {
      if (!Get.testMode) AppToast.error('CAP', 'Choose a finding rating');
      return null;
    }
    if (findingDescription.trim().isEmpty) {
      if (!Get.testMode) AppToast.error('CAP', 'Describe the finding');
      return null;
    }
    isSaving.value = true;
    try {
      final created = await _repository.createCap(
        cycle.id,
        CapRequests.create(
          findingRating: findingRating,
          findingDescription: findingDescription,
          standardCode: standardCode,
          rootCause: rootCause,
          actionPlan: actionPlan,
          ownerUserId: assignToMe ? currentUserId : null,
          // Picker defaults from config; null → server applies its default.
          dueDate: dueDate,
          createCiAction: createCiAction,
        ),
      );
      await loadCaps();
      if (!Get.testMode) AppToast.success('CAPs', 'Finding logged');
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not log finding', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patchCap(CapOut cap, Map<String, dynamic> body) async {
    final cycle = selected.value;
    if (cycle == null || !canManage) return false;
    isSaving.value = true;
    try {
      final updated = await _repository.patchCap(cycle.id, cap.id, body);
      final i = caps.indexWhere((c) => c.id == cap.id);
      if (i >= 0) caps[i] = updated;
      if (!Get.testMode) AppToast.success('CAPs', 'CAP updated');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> updateCapDueDate(CapOut cap, DateTime dueDate) =>
      patchCap(cap, {'due_date': qjIsoDate(dueDate)});

  Future<bool> setCapStatus(CapOut cap, String status) =>
      patchCap(cap, {'status': status});

  /// Pick + upload closure evidence (`owner_type=cap`), link it, optionally
  /// closing the CAP in the same PATCH.
  Future<bool> uploadCapEvidence(CapOut cap, {bool close = false}) async {
    if (!canUploadDocument) return false;
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return false;
    return attachCapEvidence(cap, result.files.first, close: close);
  }

  Future<bool> attachCapEvidence(
    CapOut cap,
    PlatformFile file, {
    bool close = false,
  }) async {
    final pipeline = _documentPipeline;
    final bytes = file.bytes;
    if (pipeline == null || bytes == null || bytes.isEmpty) return false;
    final ext = (file.extension ?? '').toLowerCase();
    isSaving.value = true;
    try {
      final doc = await pipeline.uploadEvidence(
        request: UploadUrlRequest(
          ownerType: DocumentOwnerTypes.cap,
          ownerId: cap.id,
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
          category: 'cap_evidence',
        ),
        bytes: bytes,
      );
      final cycle = selected.value;
      if (cycle == null) return false;
      final updated = await _repository.patchCap(
        cycle.id,
        cap.id,
        close
            ? CapRequests.closeWithEvidence(evidenceDocumentId: doc.id)
            : CapRequests.evidence(doc.id),
      );
      final i = caps.indexWhere((c) => c.id == cap.id);
      if (i >= 0) caps[i] = updated;
      if (!Get.testMode) {
        AppToast.success('CAPs', close ? 'CAP closed' : 'Evidence uploaded');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> openCapEvidence(CapOut cap) async {
    final docId = cap.evidenceDocumentId;
    final pipeline = _documentPipeline;
    if (docId == null || pipeline == null) return;
    try {
      await pipeline.openDocument(docId, ownerType: DocumentOwnerTypes.cap);
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not open document', e.message);
    }
  }

  /// `format` = `csv` | `pdf`.
  Future<void> exportCaps({String format = 'csv'}) async {
    final id = selected.value?.id;
    if (id == null || !canRead) return;
    try {
      final bytes = await _repository.exportCaps(id, format: format);
      await downloadQualityFile(
        bytes: bytes,
        filename: 'audit-cycle-caps-$id.$format',
        kind:
            format == 'pdf' ? QualityDownloadKind.pdf : QualityDownloadKind.csv,
      );
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Export failed', e.message);
    }
  }

  /// Deep-link into Risk & CI with a prefilled create-CI intent.
  void openCreateCiAction(CapOut cap) {
    RiskCiController.pendingCreateCi = {
      'source_type': 'external_cap',
      'source_id': cap.id,
      'title':
          'CI from audit CAP ${cap.standardCode ?? cap.id.substring(0, 8)}',
      'description': cap.findingDescription ?? '',
    };
    AppNavigator.go(AppRoutes.staffComplianceRiskCi);
  }

  void openCiRegister() => AppNavigator.go(AppRoutes.staffComplianceRiskCi);

  // --- share links (feature-flagged) ----------------------------------------

  Future<void> loadShareLinks() async {
    final id = selected.value?.id;
    if (id == null || !canViewShareLinks) {
      shareLinks.clear();
      return;
    }
    try {
      shareLinks.assignAll(await _repository.listShareLinks(id));
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Share links', e.message);
    }
  }

  /// Mints a link. The returned token + passcode are shown once by the UI.
  Future<AuditorShareCreateResult?> mintShareLink({
    DateTime? expiresAt,
    int? maxUses,
    String? label,
  }) async {
    final cycle = selected.value;
    if (cycle == null || !canMintShare) return null;
    isSaving.value = true;
    try {
      final result = await _repository.createShareLink(
        cycle.id,
        ShareLinkRequests.create(
          expiresAt: expiresAt,
          maxUses: maxUses,
          label: label,
        ),
      );
      await loadShareLinks();
      return result;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not create link', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> revokeShareLink(AuditorShareLinkOut link) async {
    final cycle = selected.value;
    if (cycle == null || !canMintShare) return false;
    isSaving.value = true;
    try {
      await _repository.revokeShareLink(cycle.id, link.id);
      await loadShareLinks();
      if (!Get.testMode) AppToast.success('Share links', 'Link revoked');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not revoke', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
