import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../app/routes/middlewares/auth_route_utils.dart';
import '../../../core/errors/app_failure.dart';
import '../data/models/audit_cycle_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';

/// FE-5.3 — public `/auditor/:token` viewer (no login).
///
/// The passcode is held in memory only: it is never persisted, logged or put
/// in the URL (it travels in the `X-Auditor-Passcode` header).
class AuditorShareController extends GetxController {
  AuditorShareController({required QualityRepository repository, String? token})
    : _repository = repository,
      _tokenOverride = token;

  final QualityRepository _repository;
  final String? _tokenOverride;

  final passcodeCtrl = TextEditingController();

  final data = Rxn<PublicAuditorShareOut>();
  final isLoading = false.obs;
  final isDownloading = false.obs;
  final errorMessage = RxnString();

  String? _passcode;

  String? get token => _tokenOverride ?? routeParam('token');

  /// The passcode gate is shown until a payload has been loaded.
  bool get isLocked => data.value == null;

  bool get hasToken => (token ?? '').isNotEmpty;

  @override
  void onClose() {
    passcodeCtrl.dispose();
    super.onClose();
  }

  /// Validates the passcode by loading the JSON view.
  Future<bool> unlock([String? passcode]) async {
    final pass = (passcode ?? passcodeCtrl.text).trim();
    final t = token;
    if (t == null || t.isEmpty) {
      errorMessage.value = 'This link is missing its token.';
      return false;
    }
    if (pass.isEmpty) {
      errorMessage.value = 'Enter the passcode you were given.';
      return false;
    }
    isLoading.value = true;
    errorMessage.value = null;
    try {
      data.value = await _repository.getPublicAuditorShare(t, passcode: pass);
      _passcode = pass;
      return true;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return false;
    } catch (e) {
      errorMessage.value = e.toString();
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// `GET ...?format=zip` using the passcode already accepted.
  Future<bool> downloadZip() async {
    final t = token;
    final pass = _passcode;
    if (t == null || pass == null || isDownloading.value) return false;
    isDownloading.value = true;
    try {
      final bytes = await _repository.downloadPublicAuditorShareZip(
        t,
        passcode: pass,
      );
      return await downloadQualityFile(
        bytes: bytes,
        filename: 'auditor-share',
        kind: QualityDownloadKind.zip,
      );
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return false;
    } finally {
      isDownloading.value = false;
    }
  }

  /// Forget the passcode and loaded data (back to the gate).
  void lock() {
    _passcode = null;
    data.value = null;
    passcodeCtrl.clear();
  }
}
