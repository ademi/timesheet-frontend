import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../credentials/data/repositories/credentials_repository.dart';
import '../data/models/screening_register_models.dart';
import '../utils/quality_file_download.dart';

class ScreeningRegisterController extends GetxController {
  ScreeningRegisterController({
    required CredentialsRepository repository,
    required SessionService session,
  }) : _repository = repository,
       _session = session;

  final CredentialsRepository _repository;
  final SessionService _session;

  final rows = <ScreeningRegisterRowOut>[].obs;
  final isLoading = false.obs;
  final isExporting = false.obs;
  final errorMessage = RxnString();
  final asOfDate = Rxn<DateTime>();
  final includeEnded = false.obs;

  bool get canRead =>
      _session.hasPermission(AppPermissions.credentialsRead);

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final list = await _repository.getScreeningRegister(
        asOf: asOfDate.value,
        includeEnded: includeEnded.value,
      );
      rows.assignAll(list);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  void setIncludeEnded(bool value) {
    includeEnded.value = value;
    load();
  }

  Future<void> pickAsOf(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: asOfDate.value ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null) return;
    asOfDate.value = DateTime(picked.year, picked.month, picked.day);
    await load();
  }

  void clearAsOf() {
    asOfDate.value = null;
    load();
  }

  Future<void> exportCsv() async {
    isExporting.value = true;
    try {
      final bytes = await _repository.exportScreeningRegisterCsv(
        asOf: asOfDate.value,
        includeEnded: includeEnded.value,
      );
      final ok = await downloadQualityFile(
        bytes: bytes,
        filename: 'screening-register.csv',
        kind: QualityDownloadKind.csv,
      );
      if (!Get.testMode) {
        if (ok) {
          AppToast.success('Exported', 'Screening register CSV downloaded');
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
