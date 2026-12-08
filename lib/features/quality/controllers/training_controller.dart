import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/data/models/document/document_models.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/utils/download_bytes.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../credentials/data/repositories/credentials_repository.dart';
import '../../documents/data/document_pipeline.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../data/models/document_owner_types.dart';
import '../data/models/risk_assessed_role_models.dart';
import '../data/models/training_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';

/// Minimal worker option for pickers (derived from tenant engagements).
class TrainingWorkerOption {
  const TrainingWorkerOption({required this.id, required this.name});

  final String id;
  final String name;
}

/// FE-4.2 — Training matrix, worker records, gap report, supervision log.
class TrainingController extends GetxController {
  TrainingController({
    required QualityRepository repository,
    required CredentialsRepository credentialsRepository,
    required EngagementsRepository engagementsRepository,
    required SessionService session,
    DocumentPipeline? documentPipeline,
  }) : _repository = repository,
       _credentialsRepository = credentialsRepository,
       _engagementsRepository = engagementsRepository,
       _session = session,
       _documentPipeline = documentPipeline;

  /// Days before expiry at which a refresher alert is raised.
  static const refresherAlertDays = 60;

  static const supervisionSessionTypes = <String>[
    'individual',
    'group',
    'observation',
    'review',
  ];

  final QualityRepository _repository;
  final CredentialsRepository _credentialsRepository;
  final EngagementsRepository _engagementsRepository;
  final SessionService _session;
  final DocumentPipeline? _documentPipeline;

  final tabIndex = 0.obs;

  final matrix = <TrainingMatrixRowOut>[].obs;
  final records = <TrainingRecordOut>[].obs;
  final gaps = <TrainingGapOut>[].obs;
  final sessions = <SupervisionSessionOut>[].obs;
  final roles = <RiskAssessedRoleOut>[].obs;
  final workers = <TrainingWorkerOption>[].obs;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final isExporting = false.obs;
  final errorMessage = RxnString();

  // Filters
  final recordsWorkerFilter = ''.obs;
  final refresherAlertsOnly = false.obs;
  final gapWorkerFilter = ''.obs;
  final gapRoleFilter = ''.obs;
  final gapTopicFilter = ''.obs;
  final gapReasonFilter = ''.obs;
  final sessionsWorkerFilter = ''.obs;

  bool get canManage =>
      _session.hasPermission(AppPermissions.workforceTrainingManage);

  bool get canRead => _session.hasAny([
    AppPermissions.workforceTrainingRead,
    AppPermissions.workforceTrainingManage,
  ]);

  bool get isReadOnly => canRead && !canManage;

  String? get currentUserId => _session.claims?.sub;

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  // --- Loading --------------------------------------------------------------

  Future<void> refreshAll() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      await Future.wait([
        loadMatrix(),
        loadRecords(),
        loadGaps(),
        loadSessions(),
        _loadLookups(),
      ]);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadLookups() async {
    try {
      final list = await _credentialsRepository.listRiskAssessedRoles();
      roles.assignAll(list);
    } catch (_) {
      // Role names fall back to those embedded in matrix rows.
    }
    try {
      final engagements = await _engagementsRepository.listTenantEngagements();
      final seen = <String>{};
      final options = <TrainingWorkerOption>[];
      for (final e in engagements) {
        if (e.contractorId.isEmpty || !seen.add(e.contractorId)) continue;
        options.add(
          TrainingWorkerOption(id: e.contractorId, name: e.displayName),
        );
      }
      workers.assignAll(options);
    } catch (_) {
      // Worker names fall back to those embedded in API rows.
    }
  }

  Future<T?> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    }
    return null;
  }

  Future<void> loadMatrix() async {
    final list = await _guard(() => _repository.listTrainingMatrix());
    if (list != null) matrix.assignAll(list);
  }

  Future<void> loadRecords() async {
    final worker = recordsWorkerFilter.value;
    final list = await _guard(
      () => _repository.listTrainingRecords(
        contractorId: worker.isEmpty ? null : worker,
      ),
    );
    if (list != null) records.assignAll(list);
  }

  Future<void> loadGaps() async {
    final list = await _guard(
      () => _repository.listTrainingGaps(
        contractorId: _nullIfEmpty(gapWorkerFilter.value),
        roleId: _nullIfEmpty(gapRoleFilter.value),
        topic: _nullIfEmpty(gapTopicFilter.value),
      ),
    );
    if (list != null) gaps.assignAll(list);
  }

  Future<void> loadSessions() async {
    final worker = sessionsWorkerFilter.value;
    final list = await _guard(
      () => _repository.listSupervisionSessions(
        contractorId: worker.isEmpty ? null : worker,
      ),
    );
    if (list != null) sessions.assignAll(list);
  }

  static String? _nullIfEmpty(String v) {
    final t = v.trim();
    return t.isEmpty ? null : t;
  }

  // --- Filters --------------------------------------------------------------

  void setRecordsWorker(String id) {
    recordsWorkerFilter.value = id;
    loadRecords();
  }

  void setRefresherAlertsOnly(bool v) => refresherAlertsOnly.value = v;

  void setGapWorker(String id) {
    gapWorkerFilter.value = id;
    loadGaps();
  }

  void setGapRole(String id) {
    gapRoleFilter.value = id;
    loadGaps();
  }

  void setGapTopic(String topic) {
    gapTopicFilter.value = topic;
    loadGaps();
  }

  void setGapReason(String reason) => gapReasonFilter.value = reason;

  void clearGapFilters() {
    gapWorkerFilter.value = '';
    gapRoleFilter.value = '';
    gapTopicFilter.value = '';
    gapReasonFilter.value = '';
    loadGaps();
  }

  void setSessionsWorker(String id) {
    sessionsWorkerFilter.value = id;
    loadSessions();
  }

  // --- Derived --------------------------------------------------------------

  String roleLabel(String? roleId, {String? fallback}) {
    if (roleId == null || roleId.isEmpty) return fallback ?? 'All roles';
    for (final r in roles) {
      if (r.id == roleId) return r.roleName;
    }
    return fallback ?? roleId;
  }

  String workerLabel(String contractorId, {String? fallback}) {
    if (fallback != null && fallback.trim().isNotEmpty) return fallback;
    for (final w in workers) {
      if (w.id == contractorId) return w.name;
    }
    return contractorId;
  }

  /// Distinct topics across the matrix (sorted).
  List<String> get matrixTopics {
    final topics = <String>{for (final m in matrix) m.topic};
    return topics.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  /// Role ids present in the matrix (null id => "All roles"), ordered by label.
  List<String?> get matrixRoleIds {
    final ids = <String?>{for (final m in matrix) m.roleId};
    final list = ids.toList();
    String label(String? id) {
      final row = matrix.firstWhereOrNull((m) => m.roleId == id);
      return roleLabel(id, fallback: row?.roleName).toLowerCase();
    }

    list.sort((a, b) => label(a).compareTo(label(b)));
    return list;
  }

  TrainingMatrixRowOut? matrixCell(String? roleId, String topic) {
    return matrix.firstWhereOrNull(
      (m) => m.roleId == roleId && m.topic.toLowerCase() == topic.toLowerCase(),
    );
  }

  /// Latest record per (worker, topic) that is expired or nearing expiry.
  List<TrainingRecordOut> get refresherAlerts {
    final latest = <String, TrainingRecordOut>{};
    for (final r in records) {
      final key = '${r.contractorId}|${r.topic.toLowerCase()}';
      final existing = latest[key];
      if (existing == null || _isNewer(r, existing)) latest[key] = r;
    }
    final alerts =
        latest.values
            .where(
              (r) =>
                  r.isExpired() ||
                  r.isRefresherDue(withinDays: refresherAlertDays),
            )
            .toList();
    alerts.sort(
      (a, b) => (a.daysUntilExpiry() ?? 0).compareTo(b.daysUntilExpiry() ?? 0),
    );
    return alerts;
  }

  static bool _isNewer(TrainingRecordOut a, TrainingRecordOut b) {
    final ad = a.completedOn;
    final bd = b.completedOn;
    if (ad == null) return false;
    if (bd == null) return true;
    return ad.isAfter(bd);
  }

  List<TrainingRecordOut> get visibleRecords {
    if (!refresherAlertsOnly.value) return records.toList(growable: false);
    final alertIds = {for (final r in refresherAlerts) r.id};
    return records
        .where((r) => alertIds.contains(r.id))
        .toList(growable: false);
  }

  List<String> get gapReasons {
    final reasons = <String>{for (final g in gaps) g.gapReason};
    return reasons.toList()..sort();
  }

  List<TrainingGapOut> get visibleGaps {
    // Role/topic are not filterable on the BE gaps endpoint — apply locally.
    final role = gapRoleFilter.value.trim();
    final topic = gapTopicFilter.value.trim().toLowerCase();
    final reason = gapReasonFilter.value.trim();
    return gaps
        .where((g) {
          if (role.isNotEmpty && g.roleId != role) return false;
          if (topic.isNotEmpty && g.topic.toLowerCase() != topic) return false;
          if (reason.isNotEmpty && g.gapReason != reason) return false;
          return true;
        })
        .toList(growable: false);
  }

  // --- Matrix CRUD ----------------------------------------------------------

  Future<bool> saveMatrixItem({
    TrainingMatrixRowOut? existing,
    String? roleId,
    required String topic,
    bool isMandatory = true,
    int? refresherMonths,
    bool enforceRosterGate = false,
  }) async {
    if (!canManage) return false;
    final body = <String, dynamic>{
      'topic': topic.trim(),
      'is_mandatory': isMandatory,
      'refresher_months': refresherMonths,
      'enforce_roster_gate': enforceRosterGate,
    };
    isSaving.value = true;
    try {
      if (existing == null) {
        await _repository.createTrainingMatrixItem({
          ...body,
          if (roleId != null && roleId.isNotEmpty)
            'risk_assessed_role_id': roleId,
        });
      } else {
        await _repository.patchTrainingMatrixItem(existing.id, body);
      }
      await Future.wait([loadMatrix(), loadGaps()]);
      if (!Get.testMode) AppToast.success('Training matrix', 'Saved');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Save failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteMatrixItem(TrainingMatrixRowOut row) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.deleteTrainingMatrixItem(row.id);
      await Future.wait([loadMatrix(), loadGaps()]);
      if (!Get.testMode) AppToast.success('Training matrix', 'Removed');
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Remove failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // --- Records --------------------------------------------------------------

  Future<TrainingRecordOut?> createRecord({
    required String contractorId,
    required String topic,
    String? trainingProvider,
    DateTime? completedOn,
    DateTime? expiresOn,
    int? refresherMonths,
    String? notes,
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    try {
      final created = await _repository.createTrainingRecord({
        'contractor_id': contractorId,
        'topic': topic.trim(),
        if (trainingProvider != null && trainingProvider.trim().isNotEmpty)
          'training_provider': trainingProvider.trim(),
        if (completedOn != null) 'completed_on': _isoDate(completedOn),
        if (expiresOn != null) 'expires_on': _isoDate(expiresOn),
        if (refresherMonths != null) 'refresher_months': refresherMonths,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });
      await Future.wait([loadRecords(), loadGaps()]);
      if (!Get.testMode) AppToast.success('Training', 'Record added');
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not add record', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patchRecord(String id, Map<String, dynamic> body) async {
    if (!canManage) return false;
    isSaving.value = true;
    try {
      await _repository.patchTrainingRecord(id, body);
      await Future.wait([loadRecords(), loadGaps()]);
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Picks a file then uploads it as the certificate for [recordId].
  Future<String?> pickAndUploadCertificate(String recordId) async {
    if (_documentPipeline == null || !canManage) return null;
    final picked = await FilePicker.platform.pickFiles(withData: true);
    if (picked == null || picked.files.isEmpty) return null;
    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) return null;
    return uploadCertificate(
      recordId: recordId,
      filename: file.name,
      bytes: bytes,
    );
  }

  /// Uploads via DocumentPipeline (`owner_type=training_record`) and links the
  /// resulting document as the record's `certificate_document_id`.
  Future<String?> uploadCertificate({
    required String recordId,
    required String filename,
    required Uint8List bytes,
  }) async {
    final pipeline = _documentPipeline;
    if (pipeline == null || !canManage) return null;
    isSaving.value = true;
    try {
      final doc = await pipeline.uploadEvidence(
        request: UploadUrlRequest(
          ownerType: DocumentOwnerTypes.trainingRecord,
          ownerId: recordId,
          filename: filename,
          contentType: contentTypeFor(filename),
          sizeBytes: bytes.length,
          category: 'training_certificate',
        ),
        bytes: bytes,
      );
      await _repository.patchTrainingRecord(recordId, {
        'certificate_document_id': doc.id,
      });
      await loadRecords();
      if (!Get.testMode) AppToast.success('Training', 'Certificate uploaded');
      return doc.id;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Downloads a linked document (certificate / supervision attachment).
  Future<void> openDocument(String documentId, String ownerType) async {
    final pipeline = _documentPipeline;
    if (pipeline == null) return;
    try {
      final result = await pipeline.openDocument(
        documentId,
        ownerType: ownerType,
      );
      final bytes = result.bytes;
      if (result.usedProxy && bytes != null) {
        await downloadBytesAsFile(
          bytes: bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
          filename:
              ownerType == DocumentOwnerTypes.trainingRecord
                  ? 'training-certificate-$documentId'
                  : 'supervision-attachment-$documentId',
          mimeType: 'application/octet-stream',
        );
      }
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not open document', e.message);
    }
  }

  // --- Gap CSV --------------------------------------------------------------

  Future<void> exportGapsCsv() async {
    isExporting.value = true;
    try {
      final bytes = await _repository.exportTrainingGapsCsv(
        contractorId: _nullIfEmpty(gapWorkerFilter.value),
        roleId: _nullIfEmpty(gapRoleFilter.value),
        topic: _nullIfEmpty(gapTopicFilter.value),
      );
      final ok = await downloadQualityFile(
        bytes: bytes,
        filename: 'training-gaps.csv',
        kind: QualityDownloadKind.csv,
      );
      if (!Get.testMode) {
        if (ok) {
          AppToast.success('Exported', 'Training gap CSV downloaded');
        } else {
          AppToast.error('Export failed', 'Could not save CSV');
        }
      }
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Export failed', e.message);
    } catch (e) {
      if (!Get.testMode) AppToast.error('Export failed', e.toString());
    } finally {
      isExporting.value = false;
    }
  }

  // --- Supervision ----------------------------------------------------------

  Future<SupervisionSessionOut?> createSession({
    required String contractorId,
    required DateTime sessionDate,
    String sessionType = 'individual',
    String? notes,
    bool competencySignoff = false,
    DateTime? nextDueDate,
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    try {
      final supervisor = currentUserId;
      final created = await _repository.createSupervisionSession({
        'contractor_id': contractorId,
        if (supervisor != null && supervisor.isNotEmpty)
          'supervisor_user_id': supervisor,
        'session_date': _isoDate(sessionDate),
        'session_type': sessionType,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'competency_signoff': competencySignoff,
        if (nextDueDate != null) 'next_due_date': _isoDate(nextDueDate),
      });
      await loadSessions();
      if (!Get.testMode) AppToast.success('Supervision', 'Session logged');
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not log session', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<String?> pickAndUploadSessionDocument(String sessionId) async {
    if (_documentPipeline == null || !canManage) return null;
    final picked = await FilePicker.platform.pickFiles(withData: true);
    if (picked == null || picked.files.isEmpty) return null;
    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) return null;
    return uploadSessionDocument(
      sessionId: sessionId,
      filename: file.name,
      bytes: bytes,
    );
  }

  Future<String?> uploadSessionDocument({
    required String sessionId,
    required String filename,
    required Uint8List bytes,
  }) async {
    final pipeline = _documentPipeline;
    if (pipeline == null || !canManage) return null;
    isSaving.value = true;
    try {
      final doc = await pipeline.uploadEvidence(
        request: UploadUrlRequest(
          ownerType: DocumentOwnerTypes.supervisionLog,
          ownerId: sessionId,
          filename: filename,
          contentType: contentTypeFor(filename),
          sizeBytes: bytes.length,
          category: 'supervision_record',
        ),
        bytes: bytes,
      );
      await _repository.patchSupervisionSession(sessionId, {
        'document_id': doc.id,
      });
      await loadSessions();
      if (!Get.testMode) AppToast.success('Supervision', 'Document attached');
      return doc.id;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Upload failed', e.message);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  // --- Helpers --------------------------------------------------------------

  static String contentTypeFor(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return 'application/octet-stream';
  }

  static String _isoDate(DateTime d) {
    final local = DateTime(d.year, d.month, d.day);
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}
