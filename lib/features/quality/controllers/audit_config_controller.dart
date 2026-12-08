import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/widgets/app_toast.dart';
import '../data/models/quality_config_models.dart';
import '../data/repositories/quality_repository.dart';

/// Settings → Audit constants & Practice Standards (FE-4.1).
class AuditConfigController extends GetxController {
  AuditConfigController({
    required QualityRepository repository,
    required SessionService session,
  }) : _repository = repository,
       _session = session;

  final QualityRepository _repository;
  final SessionService _session;

  // --- permissions ----------------------------------------------------------

  bool get canReadConfig =>
      _session.hasAny(AppPermissions.auditConfigReadAnyOf);

  bool get canManageConfig =>
      _session.hasPermission(AppPermissions.tenantsManage);

  bool get canManageStandards => _session.hasAny(const [
    AppPermissions.qualityPoliciesManage,
    AppPermissions.tenantsManage,
  ]);

  // --- state ----------------------------------------------------------------

  final config = Rxn<QualityConfigOut>();
  final isLoadingConfig = false.obs;
  final isSavingConfig = false.obs;
  final configError = RxnString();

  final standards = <PracticeStandardOut>[].obs;
  final mappings = <EvidenceMappingOut>[].obs;
  final isLoadingCatalog = false.obs;
  final isSavingCatalog = false.obs;
  final catalogError = RxnString();
  final standardSearch = ''.obs;
  final activeOnly = false.obs;

  // --- constants form -------------------------------------------------------

  final p1HoursCtrl = TextEditingController();
  final p2DaysCtrl = TextEditingController();
  final capDueDaysCtrl = TextEditingController();
  final credentialBandsCtrl = TextEditingController();
  final noteGraceCtrl = TextEditingController();
  final gateMode = 'off'.obs;
  final module2aEnabled = false.obs;
  final auditExternalShare = false.obs;

  /// Keys the user has switched to a tenant override (vs platform default).
  final overrideOn = <String>{}.obs;
  final fieldErrors = <String, String>{}.obs;

  TextEditingController? _ctrlFor(String key) {
    switch (key) {
      case QualityConfigKeys.p1IncidentHours:
        return p1HoursCtrl;
      case QualityConfigKeys.p2IncidentBusinessDays:
        return p2DaysCtrl;
      case QualityConfigKeys.capDefaultDueDays:
        return capDueDaysCtrl;
      case QualityConfigKeys.credentialAlertLeadDays:
        return credentialBandsCtrl;
      case QualityConfigKeys.noteLateGraceMinutes:
        return noteGraceCtrl;
    }
    return null;
  }

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  @override
  void onClose() {
    p1HoursCtrl.dispose();
    p2DaysCtrl.dispose();
    capDueDaysCtrl.dispose();
    credentialBandsCtrl.dispose();
    noteGraceCtrl.dispose();
    super.onClose();
  }

  Future<void> refreshAll() async {
    await Future.wait([loadConfig(), loadCatalog()]);
  }

  // --- config ---------------------------------------------------------------

  Future<void> loadConfig() async {
    isLoadingConfig.value = true;
    configError.value = null;
    try {
      final cfg = await _repository.getQualityConfig();
      config.value = cfg;
      _hydrate(cfg);
    } on AppFailure catch (e) {
      configError.value = e.message;
    } catch (e) {
      configError.value = e.toString();
    } finally {
      isLoadingConfig.value = false;
    }
  }

  /// Value to show for [key]: tenant override when set, otherwise effective.
  dynamic _currentValue(QualityConfigOut cfg, String key) {
    final e = cfg.effective;
    switch (key) {
      case QualityConfigKeys.p1IncidentHours:
        return e.p1IncidentHours;
      case QualityConfigKeys.p2IncidentBusinessDays:
        return e.p2IncidentBusinessDays;
      case QualityConfigKeys.capDefaultDueDays:
        return e.capDefaultDueDays;
      case QualityConfigKeys.credentialAlertLeadDays:
        return e.credentialAlertLeadDays;
      case QualityConfigKeys.noteLateGraceMinutes:
        return e.noteLateGraceMinutes;
      case QualityConfigKeys.saRosterGateMode:
        return e.saRosterGateMode;
      case QualityConfigKeys.module2aEnabled:
        return e.module2aEnabled;
      case QualityConfigKeys.auditExternalShare:
        return e.auditExternalShareEnabled;
    }
    return null;
  }

  String _fmt(dynamic v) {
    if (v == null) return '';
    if (v is List) return v.join(', ');
    return v.toString();
  }

  void _hydrate(QualityConfigOut cfg) {
    final on = <String>{
      for (final k in QualityConfigKeys.editable)
        if (cfg.isOverridden(k)) k,
    };
    overrideOn.assignAll(on);
    fieldErrors.clear();
    for (final k in QualityConfigKeys.editable) {
      final ctrl = _ctrlFor(k);
      if (ctrl != null) ctrl.text = _fmt(_currentValue(cfg, k));
    }
    final mode = cfg.effective.saRosterGateMode;
    gateMode.value = kSaRosterGateModes.contains(mode) ? mode! : 'off';
    module2aEnabled.value = cfg.effective.module2aEnabled ?? false;
    auditExternalShare.value = cfg.effective.auditExternalShareEnabled;
  }

  /// Platform default for [key], formatted for display.
  String platformDefaultLabel(String key) {
    final cfg = config.value;
    if (cfg == null) return '—';
    final v =
        cfg.platformDefaults.containsKey(key)
            ? cfg.platformDefaults[key]
            : null;
    if (v == null) return '—';
    return _fmt(v);
  }

  void setOverride(String key, bool on) {
    final cfg = config.value;
    if (on) {
      overrideOn.add(key);
    } else {
      overrideOn.remove(key);
      fieldErrors.remove(key);
      // Show the platform default again while inheriting.
      if (cfg != null) {
        final def = cfg.platformDefaults[key];
        final ctrl = _ctrlFor(key);
        if (ctrl != null) {
          ctrl.text = def == null ? _fmt(_currentValue(cfg, key)) : _fmt(def);
        } else if (key == QualityConfigKeys.saRosterGateMode) {
          final d = def?.toString();
          gateMode.value = kSaRosterGateModes.contains(d) ? d! : gateMode.value;
        } else if (key == QualityConfigKeys.module2aEnabled) {
          if (def is bool) module2aEnabled.value = def;
        } else if (key == QualityConfigKeys.auditExternalShare) {
          if (def is bool) {
            auditExternalShare.value = def;
          } else if (def is Map) {
            auditExternalShare.value = def['enabled'] == true;
          } else {
            auditExternalShare.value = false;
          }
        }
      }
    }
    overrideOn.refresh();
  }

  void resetForm() {
    final cfg = config.value;
    if (cfg != null) _hydrate(cfg);
  }

  int? _parsePositiveInt(String key, String raw, {required int min, int? max}) {
    final n = int.tryParse(raw.trim());
    if (n == null) {
      fieldErrors[key] = 'Enter a whole number';
      return null;
    }
    if (n < min) {
      fieldErrors[key] = 'Must be at least $min';
      return null;
    }
    if (max != null && n > max) {
      fieldErrors[key] = 'Must be at most $max';
      return null;
    }
    return n;
  }

  List<int>? _parseBands(String raw) {
    final parts =
        raw.split(RegExp(r'[,\s]+')).where((s) => s.trim().isNotEmpty).toList();
    if (parts.isEmpty) {
      fieldErrors[QualityConfigKeys.credentialAlertLeadDays] =
          'Enter at least one number of days';
      return null;
    }
    final out = <int>{};
    for (final p in parts) {
      final n = int.tryParse(p);
      if (n == null || n < 1 || n > 3650) {
        fieldErrors[QualityConfigKeys.credentialAlertLeadDays] =
            'Use whole days between 1 and 3650, separated by commas';
        return null;
      }
      out.add(n);
    }
    return out.toList()..sort((a, b) => b.compareTo(a));
  }

  /// Builds the PATCH body from the form. Returns null on validation failure.
  Map<String, dynamic>? buildPatchBody() {
    final cfg = config.value;
    if (cfg == null) return null;
    fieldErrors.clear();
    final body = <String, dynamic>{};

    void handle(String key, dynamic Function() read) {
      final was = cfg.isOverridden(key);
      if (overrideOn.contains(key)) {
        final v = read();
        if (v == null) return; // validation error recorded
        final prev = cfg.tenantOverrides[key];
        final same = prev != null && _fmt(prev) == _fmt(v);
        if (!was || !same) body[key] = v;
      } else if (was) {
        body[key] = null; // clear → inherit platform default
      }
    }

    handle(
      QualityConfigKeys.p1IncidentHours,
      () => _parsePositiveInt(
        QualityConfigKeys.p1IncidentHours,
        p1HoursCtrl.text,
        min: 1,
        max: 720,
      ),
    );
    handle(
      QualityConfigKeys.p2IncidentBusinessDays,
      () => _parsePositiveInt(
        QualityConfigKeys.p2IncidentBusinessDays,
        p2DaysCtrl.text,
        min: 1,
        max: 90,
      ),
    );
    handle(
      QualityConfigKeys.capDefaultDueDays,
      () => _parsePositiveInt(
        QualityConfigKeys.capDefaultDueDays,
        capDueDaysCtrl.text,
        min: 1,
        max: 730,
      ),
    );
    handle(
      QualityConfigKeys.credentialAlertLeadDays,
      () => _parseBands(credentialBandsCtrl.text),
    );
    handle(
      QualityConfigKeys.noteLateGraceMinutes,
      () => _parsePositiveInt(
        QualityConfigKeys.noteLateGraceMinutes,
        noteGraceCtrl.text,
        min: 0,
        max: 10080,
      ),
    );
    handle(QualityConfigKeys.saRosterGateMode, () => gateMode.value);
    handle(QualityConfigKeys.module2aEnabled, () => module2aEnabled.value);
    handle(
      QualityConfigKeys.auditExternalShare,
      () => auditExternalShare.value,
    );

    if (fieldErrors.isNotEmpty) return null;
    return body;
  }

  Future<bool> saveConfig() async {
    if (!canManageConfig) return false;
    final body = buildPatchBody();
    if (body == null) {
      AppToast.error('Audit constants', 'Fix the highlighted fields.');
      return false;
    }
    if (body.isEmpty) {
      AppToast.success('Audit constants', 'No changes to save');
      return true;
    }
    isSavingConfig.value = true;
    try {
      var next = await _repository.patchQualityConfig(body);
      if (next.tenantId.isEmpty && next.effective.p1IncidentHours == null) {
        // Response did not echo the full config — reload it.
        next = await _repository.getQualityConfig();
      }
      config.value = next;
      _hydrate(next);
      AppToast.success('Audit constants', 'Saved');
      return true;
    } on AppFailure catch (e) {
      AppToast.error('Audit constants', e.message);
      return false;
    } catch (e) {
      AppToast.error('Audit constants', e.toString());
      return false;
    } finally {
      isSavingConfig.value = false;
    }
  }

  // --- catalogue ------------------------------------------------------------

  List<PracticeStandardOut> get filteredStandards {
    final q = standardSearch.value.trim().toLowerCase();
    return standards
        .where((s) {
          if (activeOnly.value && !s.active) return false;
          if (q.isEmpty) return true;
          return s.code.toLowerCase().contains(q) ||
              s.frameworkCode.toLowerCase().contains(q) ||
              (s.domain ?? '').toLowerCase().contains(q) ||
              (s.module ?? '').toLowerCase().contains(q) ||
              s.indicatorText.toLowerCase().contains(q);
        })
        .toList(growable: false);
  }

  PracticeStandardOut? standardById(String id) {
    for (final s in standards) {
      if (s.id == id) return s;
    }
    return null;
  }

  Future<void> loadCatalog() async {
    isLoadingCatalog.value = true;
    catalogError.value = null;
    try {
      final results = await Future.wait([
        _repository.listStandards(),
        _repository.listStandardMappings(),
      ]);
      standards.assignAll(results[0] as List<PracticeStandardOut>);
      mappings.assignAll(results[1] as List<EvidenceMappingOut>);
    } on AppFailure catch (e) {
      catalogError.value = e.message;
    } catch (e) {
      catalogError.value = e.toString();
    } finally {
      isLoadingCatalog.value = false;
    }
  }

  Future<bool> _runCatalogWrite(
    String title,
    Future<void> Function() action,
  ) async {
    if (!canManageStandards) return false;
    isSavingCatalog.value = true;
    try {
      await action();
      AppToast.success(title, 'Saved');
      await loadCatalog();
      return true;
    } on AppFailure catch (e) {
      AppToast.error(title, e.message);
      return false;
    } catch (e) {
      AppToast.error(title, e.toString());
      return false;
    } finally {
      isSavingCatalog.value = false;
    }
  }

  Future<bool> createStandard({
    required String frameworkCode,
    required String code,
    required String indicatorText,
    String? domain,
    String? module,
    bool active = true,
  }) => _runCatalogWrite('Practice standard', () async {
    await _repository.createStandard({
      'framework_code': frameworkCode,
      'code': code,
      'indicator_text': indicatorText,
      if (domain != null && domain.isNotEmpty) 'domain': domain,
      if (module != null && module.isNotEmpty) 'module': module,
      'active': active,
    });
  });

  Future<bool> patchStandard(String id, Map<String, dynamic> body) {
    if (body.isEmpty) return Future.value(true);
    return _runCatalogWrite('Practice standard', () async {
      await _repository.patchStandard(id, body);
    });
  }

  Future<bool> createMapping({
    required String standardId,
    String? recordType,
    String? docCategory,
    String? entityType,
    bool active = true,
  }) => _runCatalogWrite('Evidence mapping', () async {
    await _repository.createStandardMapping({
      'standard_id': standardId,
      if (recordType != null && recordType.isNotEmpty)
        'record_type': recordType,
      if (docCategory != null && docCategory.isNotEmpty)
        'doc_category': docCategory,
      if (entityType != null && entityType.isNotEmpty)
        'entity_type': entityType,
      'active': active,
    });
  });

  Future<bool> patchMapping(String id, Map<String, dynamic> body) {
    if (body.isEmpty) return Future.value(true);
    return _runCatalogWrite('Evidence mapping', () async {
      await _repository.patchStandardMapping(id, body);
    });
  }
}
