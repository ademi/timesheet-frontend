import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/utils/abn_utils.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../clients/data/models/client_profile_models.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../compliance_ops/data/models/compliance_ops_models.dart';
import '../../compliance_ops/data/repositories/compliance_ops_repository.dart';
import '../../subscription/billing_gate.dart';
import '../data/models/payroll_models.dart';
import '../data/repositories/payroll_repository.dart';

class StaffTenantSettingsController extends GetxController {
  StaffTenantSettingsController({
    required PayrollRepository payroll,
    required ComplianceOpsRepository complianceOps,
    required SessionService session,
    required ClientsRepository clients,
  }) : _payroll = payroll,
       _complianceOps = complianceOps,
       _session = session,
       _clients = clients;

  final PayrollRepository _payroll;
  final ComplianceOpsRepository _complianceOps;
  final SessionService _session;
  final ClientsRepository _clients;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final tenant = Rxn<TenantSettingsOut>();
  final subscription = Rxn<SubscriptionStatusOut>();
  final formTemplates = <FormTemplateSummary>[].obs;

  final timezoneCtrl = TextEditingController();
  final jurisdictionCtrl = TextEditingController();
  final providerAbnCtrl = TextEditingController();
  final geofenceOutsidePolicy = 'soft'.obs;
  final ndisProviderRegistrationStatus = 'registered'.obs;
  final defaultProgressNoteTemplateId = RxnString();

  final ndisRegistrationNumberCtrl = TextEditingController();
  final ndisAuditType = RxnString();
  final registrationStartDate = Rxn<DateTime>();
  final registrationExpiryDate = Rxn<DateTime>();
  final midtermAuditDueDate = Rxn<DateTime>();
  final recertificationDueDate = Rxn<DateTime>();
  final approvedAuditorNameCtrl = TextEditingController();
  final registeredGroupsCtrl = TextEditingController();

  bool get canManage => _session.hasPermission(AppPermissions.tenantsManage);
  bool get canViewBilling =>
      _session.hasPermission(AppPermissions.subscriptionView) ||
      _session.hasPermission(AppPermissions.billingView) ||
      canManage;

  static String? _isoDate(DateTime? d) {
    if (d == null) return null;
    final local = DateTime(d.year, d.month, d.day);
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Tier-2 shell re-enter: reload tenant settings (refills form from server).
  void onScreenReenter() {
    errorMessage.value = null;
    // ignore: discarded_futures
    load();
  }

  @override
  void onClose() {
    timezoneCtrl.dispose();
    jurisdictionCtrl.dispose();
    providerAbnCtrl.dispose();
    ndisRegistrationNumberCtrl.dispose();
    approvedAuditorNameCtrl.dispose();
    registeredGroupsCtrl.dispose();
    super.onClose();
  }

  Future<void> load() async {
    final id = _session.tenantId.value;
    if (id == null || id.isEmpty) {
      errorMessage.value = 'No tenant in session.';
      return;
    }
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final t = await _payroll.getTenant(id);
      tenant.value = t;
      timezoneCtrl.text = t.timezone ?? '';
      jurisdictionCtrl.text = t.publicHolidayJurisdiction ?? '';
      providerAbnCtrl.text = t.providerAbn ?? '';
      geofenceOutsidePolicy.value = t.geofenceOutsidePolicy;
      ndisProviderRegistrationStatus.value = t.ndisProviderRegistrationStatus;
      defaultProgressNoteTemplateId.value = t.defaultProgressNoteTemplateId;
      ndisRegistrationNumberCtrl.text = t.ndisRegistrationNumber ?? '';
      ndisAuditType.value = t.ndisAuditType;
      registrationStartDate.value = t.registrationStartDate;
      registrationExpiryDate.value = t.registrationExpiryDate;
      midtermAuditDueDate.value = t.midtermAuditDueDate;
      recertificationDueDate.value = t.recertificationDueDate;
      approvedAuditorNameCtrl.text = t.approvedAuditorName ?? '';
      registeredGroupsCtrl.text = t.registeredGroups.join(', ');
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    }
    try {
      final templates = await _clients.listFormTemplates(tenantLevel: true);
      formTemplates.assignAll([
        for (final t in templates)
          if (t.isActive) t,
      ]);
    } on AppFailure catch (_) {
      formTemplates.clear();
    }
    if (canViewBilling) {
      try {
        subscription.value = await _complianceOps.getSubscription();
      } on AppFailure catch (_) {}
    }
    isLoading.value = false;
  }

  Future<void> pickDate(
    BuildContext context,
    Rxn<DateTime> target,
  ) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: target.value ?? now,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 15),
    );
    if (picked == null) return;
    target.value = DateTime(picked.year, picked.month, picked.day);
  }

  Future<void> save() async {
    if (!canManage) {
      errorMessage.value = 'Missing tenants.manage permission.';
      return;
    }
    final id = _session.tenantId.value;
    if (id == null) return;
    final abnErr = AbnUtils.formValidator(providerAbnCtrl.text);
    if (abnErr != null) {
      errorMessage.value = abnErr;
      return;
    }
    final normalizedAbn = AbnUtils.normalizeOrNull(
      providerAbnCtrl.text.trim().isEmpty ? null : providerAbnCtrl.text,
    );
    final groups = registeredGroupsCtrl.text
        .split(RegExp(r'[,;\n]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);

    isSaving.value = true;
    errorMessage.value = null;
    try {
      final updated = await _payroll.patchTenant(
        id,
        timezone:
            timezoneCtrl.text.trim().isEmpty ? null : timezoneCtrl.text.trim(),
        publicHolidayJurisdiction:
            jurisdictionCtrl.text.trim().isEmpty
                ? null
                : jurisdictionCtrl.text.trim(),
        geofenceOutsidePolicy: geofenceOutsidePolicy.value,
        providerAbn: normalizedAbn,
        ndisProviderRegistrationStatus: ndisProviderRegistrationStatus.value,
        defaultProgressNoteTemplateId: defaultProgressNoteTemplateId.value,
        setDefaultProgressNoteTemplate: true,
        ndisRegistrationNumber:
            ndisRegistrationNumberCtrl.text.trim().isEmpty
                ? null
                : ndisRegistrationNumberCtrl.text.trim(),
        setNdisRegistrationNumber: true,
        ndisAuditType: ndisAuditType.value,
        setNdisAuditType: true,
        registrationStartDate: _isoDate(registrationStartDate.value),
        setRegistrationStartDate: true,
        registrationExpiryDate: _isoDate(registrationExpiryDate.value),
        setRegistrationExpiryDate: true,
        midtermAuditDueDate: _isoDate(midtermAuditDueDate.value),
        setMidtermAuditDueDate: true,
        recertificationDueDate: _isoDate(recertificationDueDate.value),
        setRecertificationDueDate: true,
        approvedAuditorName:
            approvedAuditorNameCtrl.text.trim().isEmpty
                ? null
                : approvedAuditorNameCtrl.text.trim(),
        setApprovedAuditorName: true,
        registeredGroups: groups,
        setRegisteredGroups: true,
      );
      tenant.value = updated;
      geofenceOutsidePolicy.value = updated.geofenceOutsidePolicy;
      ndisProviderRegistrationStatus.value =
          updated.ndisProviderRegistrationStatus;
      defaultProgressNoteTemplateId.value =
          updated.defaultProgressNoteTemplateId;
      ndisRegistrationNumberCtrl.text = updated.ndisRegistrationNumber ?? '';
      ndisAuditType.value = updated.ndisAuditType;
      registrationStartDate.value = updated.registrationStartDate;
      registrationExpiryDate.value = updated.registrationExpiryDate;
      midtermAuditDueDate.value = updated.midtermAuditDueDate;
      recertificationDueDate.value = updated.recertificationDueDate;
      approvedAuditorNameCtrl.text = updated.approvedAuditorName ?? '';
      registeredGroupsCtrl.text = updated.registeredGroups.join(', ');
      AppToast.success(
        'Saved',
        'Tenant settings updated.',
      );
    } on AppFailure catch (e) {
      await BillingGate.showIfNeeded(e);
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> openBilling() => BillingGate.openBillingUrl();
}
