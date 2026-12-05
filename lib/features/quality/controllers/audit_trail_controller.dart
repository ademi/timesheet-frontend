import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/models/domain_audit_event_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';

class AuditTrailController extends GetxController {
  AuditTrailController({
    required QualityRepository repository,
    required SessionService session,
  }) : _repository = repository,
       _session = session;

  final QualityRepository _repository;
  final SessionService _session;

  final events = <DomainAuditEventOut>[].obs;
  final isLoading = false.obs;
  final isExporting = false.obs;
  final errorMessage = RxnString();
  final total = 0.obs;

  final entityType = ''.obs;
  final entityId = ''.obs;
  final actorUserId = ''.obs;
  final backfilledOnly = false.obs;
  final dateRange = Rxn<DateTimeRange>();

  static const pageSize = 50;

  bool get canView => _session.hasPermission(AppPermissions.auditDomainView);

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load({int offset = 0}) async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final range = dateRange.value;
      final page = await _repository.listDomainEvents(
        entityType: entityType.value.trim().isEmpty ? null : entityType.value,
        entityId: entityId.value.trim().isEmpty ? null : entityId.value,
        actorUserId:
            actorUserId.value.trim().isEmpty ? null : actorUserId.value,
        from: range?.start,
        to:
            range == null
                ? null
                : DateTime(
                  range.end.year,
                  range.end.month,
                  range.end.day,
                  23,
                  59,
                  59,
                ),
        isBackfilled: backfilledOnly.value ? true : null,
        limit: pageSize,
        offset: offset,
      );
      if (offset == 0) {
        events.assignAll(page.items);
      } else {
        events.addAll(page.items);
      }
      total.value = page.total;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> applyFilters() => load();

  void setBackfilledOnly(bool value) {
    backfilledOnly.value = value;
    load();
  }

  Future<void> pickDateRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          dateRange.value ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
    );
    if (picked == null) return;
    dateRange.value = picked;
    await load();
  }

  void clearDateRange() {
    dateRange.value = null;
    load();
  }

  Future<void> exportCsv() async {
    isExporting.value = true;
    try {
      final range = dateRange.value;
      final bytes = await _repository.exportDomainEventsCsv(
        entityType: entityType.value.trim().isEmpty ? null : entityType.value,
        entityId: entityId.value.trim().isEmpty ? null : entityId.value,
        actorUserId:
            actorUserId.value.trim().isEmpty ? null : actorUserId.value,
        from: range?.start,
        to:
            range == null
                ? null
                : DateTime(
                  range.end.year,
                  range.end.month,
                  range.end.day,
                  23,
                  59,
                  59,
                ),
        isBackfilled: backfilledOnly.value ? true : null,
      );
      final ok = await downloadQualityFile(
        bytes: bytes,
        filename: 'domain-audit-events.csv',
        kind: QualityDownloadKind.csv,
      );
      if (!Get.testMode) {
        if (ok) {
          AppToast.success('Exported', 'CSV downloaded');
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
}
