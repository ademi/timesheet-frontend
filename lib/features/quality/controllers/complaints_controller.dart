import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/models/complaint_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';
import 'risk_ci_controller.dart';

class ComplaintsController extends GetxController {
  ComplaintsController({
    required QualityRepository repository,
    required SessionService session,
  }) : _repository = repository,
       _session = session;

  final QualityRepository _repository;
  final SessionService _session;

  final complaints = <ComplaintOut>[].obs;
  final selected = Rxn<ComplaintOut>();
  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final statusFilter = RxnString();

  bool get canManage =>
      _session.hasPermission(AppPermissions.qualityComplaintsManage);

  bool get canRead => _session.hasAny([
    AppPermissions.qualityComplaintsRead,
    AppPermissions.qualityComplaintsManage,
  ]);

  bool get isReadOnly => canRead && !canManage;

  bool get canCreateCi =>
      _session.hasPermission(AppPermissions.qualityRiskManage);

  @override
  void onInit() {
    super.onInit();
    loadComplaints();
  }

  Future<void> loadComplaints() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final list = await _repository.listComplaints(
        status: statusFilter.value,
        limit: 100,
      );
      complaints.assignAll(list);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  void setStatusFilter(String? status) {
    statusFilter.value = status;
    loadComplaints();
  }

  Future<void> openComplaint(String id) async {
    try {
      selected.value = await _repository.getComplaint(id);
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Complaint', e.message);
    }
  }

  void clearSelection() => selected.value = null;

  Future<ComplaintOut?> createComplaint({
    required String description,
    String category = 'other',
    bool isAnonymous = false,
    bool isThirdParty = false,
    String? complainantName,
    String? complainantContact,
    String? clientId,
    String? visitId,
  }) async {
    if (!canManage) return null;
    isSaving.value = true;
    try {
      final created = await _repository.createComplaint({
        'description': description.trim(),
        'category': category,
        'is_anonymous': isAnonymous,
        'is_third_party': isThirdParty,
        if (!isAnonymous &&
            complainantName != null &&
            complainantName.trim().isNotEmpty)
          'complainant_name': complainantName.trim(),
        if (complainantContact != null && complainantContact.trim().isNotEmpty)
          'complainant_contact': complainantContact.trim(),
        if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
        if (visitId != null && visitId.isNotEmpty) 'visit_id': visitId,
      });
      await loadComplaints();
      selected.value = created;
      if (!Get.testMode) {
        AppToast.success('Complaint', 'Complaint logged');
      }
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Could not create complaint', e.message);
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
      selected.value = await _repository.patchComplaint(id, body);
      await loadComplaints();
      if (!Get.testMode) {
        AppToast.success('Complaint', 'Complaint updated');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> exportRegister({String format = 'csv'}) async {
    try {
      final bytes = await _repository.exportComplaints(format: format);
      await downloadQualityFile(
        bytes: bytes,
        filename: 'ndis-complaints.$format',
        kind: format == 'pdf'
            ? QualityDownloadKind.pdf
            : QualityDownloadKind.csv,
      );
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Export failed', e.message);
    }
  }

  /// Deep-link into Risk & CI with a prefilled create-CI intent.
  void openCreateCiAction(ComplaintOut complaint) {
    RiskCiController.pendingCreateCi = {
      'source_type': 'complaint',
      'source_id': complaint.id,
      'title': 'CI from complaint ${complaint.id.substring(0, 8)}',
      'description': complaint.description,
    };
    AppNavigator.go(AppRoutes.staffComplianceRiskCi);
  }
}
