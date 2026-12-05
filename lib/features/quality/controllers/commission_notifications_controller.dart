import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/models/commission_notification_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';

/// FE-5.4(b) — central log of lodgements to the NDIS Commission.
class CommissionNotificationsController extends GetxController {
  CommissionNotificationsController({
    required QualityRepository repository,
    required SessionService session,
  }) : _repository = repository,
       _session = session;

  final QualityRepository _repository;
  final SessionService _session;

  final items = <CommissionNotificationOut>[].obs;
  final selected = Rxn<CommissionNotificationOut>();
  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final typeFilter = RxnString();

  bool get canManage =>
      _session.hasPermission(AppPermissions.qualityPoliciesManage);

  bool get canRead => _session.hasAny(const [
    AppPermissions.qualityPoliciesRead,
    AppPermissions.qualityPoliciesManage,
  ]);

  bool get isReadOnly => canRead && !canManage;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      items.assignAll(
        await _repository.listCommissionNotifications(
          notificationType: typeFilter.value,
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

  void setTypeFilter(String? type) {
    typeFilter.value = type;
    load();
  }

  void open(CommissionNotificationOut item) => selected.value = item;

  void clearSelection() => selected.value = null;

  Future<CommissionNotificationOut?> create({
    required String notificationType,
    DateTime? eventDate,
    DateTime? notifiedAt,
    String? commissionReference,
    String? summary,
    String? linkedEntityType,
    String? linkedEntityId,
  }) async {
    if (!canManage) return null;
    if (!CommissionNotificationType.all.contains(notificationType)) {
      if (!Get.testMode) {
        AppToast.error('Commission notification', 'Choose a notification type');
      }
      return null;
    }
    isSaving.value = true;
    try {
      final created = await _repository.createCommissionNotification(
        CommissionNotificationRequests.create(
          notificationType: notificationType,
          eventDate: eventDate,
          notifiedAt: notifiedAt,
          commissionReference: commissionReference,
          summary: summary,
          linkedEntityType: linkedEntityType,
          linkedEntityId: linkedEntityId,
        ),
      );
      await load();
      if (!Get.testMode) {
        AppToast.success('Commission notifications', 'Notification logged');
      }
      return created;
    } on AppFailure catch (e) {
      if (!Get.testMode) {
        AppToast.error('Could not log notification', e.message);
      }
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> patchSelected(Map<String, dynamic> body) async {
    final item = selected.value;
    if (item == null || !canManage) return false;
    isSaving.value = true;
    try {
      selected.value = await _repository.patchCommissionNotification(
        item.id,
        body,
      );
      await load();
      if (!Get.testMode) {
        AppToast.success('Commission notifications', 'Notification updated');
      }
      return true;
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Update failed', e.message);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> markLodged({DateTime? notifiedAt, String? commissionReference}) {
    return patchSelected(
      CommissionNotificationRequests.markNotified(
        notifiedAt: notifiedAt ?? DateTime.now(),
        commissionReference: commissionReference,
      ),
    );
  }

  /// `format` = `csv` | `pdf`.
  Future<void> exportRegister({String format = 'csv'}) async {
    try {
      final bytes = await _repository.exportCommissionNotifications(
        format: format,
      );
      await downloadQualityFile(
        bytes: bytes,
        filename: 'ndis-commission-notifications.$format',
        kind:
            format == 'pdf' ? QualityDownloadKind.pdf : QualityDownloadKind.csv,
      );
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Export failed', e.message);
    }
  }
}
