import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/async_action.dart';
import '../../compliance_ops/widgets/notification_bell_button.dart';
import '../../feature_flags/views/coming_next_view.dart';
import '../../feedback/views/feedback_list_view.dart';
import '../../feedback/widgets/feedback_sheet.dart';
import '../../platform_info/widgets/data_residency_footnote.dart';
import '../controllers/staff_tenant_settings_controller.dart';
import 'staff_legal_document_view.dart';

bool _canManageXero() {
  if (!Get.isRegistered<SessionService>()) return false;
  return Get.find<SessionService>().hasPermission(
    AppPermissions.integrationsXeroManage,
  );
}

bool _canViewAuditConfig() {
  if (!Get.isRegistered<SessionService>()) return false;
  return Get.find<SessionService>().hasAny(const [
    AppPermissions.tenantsRead,
    AppPermissions.tenantsManage,
  ]);
}

bool _canViewKeyPersonnel() {
  if (!Get.isRegistered<SessionService>()) return false;
  return Get.find<SessionService>().hasAny(
    AppPermissions.keyPersonnelReadAnyOf,
  );
}

class StaffTenantSettingsView extends GetView<StaffTenantSettingsController> {
  const StaffTenantSettingsView({super.key});

  void _openLegalDoc(
    BuildContext context, {
    required String docKey,
    required String title,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StaffLegalDocumentView(docKey: docKey, title: title),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Settings'),
        actions: shellAppBarActions(),
      ),
      body: Obx(() {
        final err = controller.errorMessage.value;
        if (controller.isLoading.value && controller.tenant.value == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final sub = controller.subscription.value;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            PageContent(
              width: PageContentWidth.narrow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (err != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.errorBackground,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        err,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    controller.tenant.value?.name ?? 'Tenant',
                    style: Get.textTheme.titleMedium,
                  ),
                  if (sub != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Subscription: ${humanizeLabel(sub.status)}'
                              '${sub.planName != null ? ' · ${sub.planName}' : ''}',
                            ),
                          ),
                          TextButton(
                            onPressed: controller.openBilling,
                            child: const Text('Billing'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ListTile(
                    leading: const Icon(Icons.work_outline),
                    title: const Text('Supports'),
                    subtitle: const Text('Advanced list of ongoing support'),
                    onTap: () => AppNavigator.push(AppRoutes.staffJobs),
                  ),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: const Text('Privacy policy'),
                    subtitle: const Text('Current platform privacy notice'),
                    onTap: () => _openLegalDoc(
                      context,
                      docKey: 'privacy_policy',
                      title: 'Privacy policy',
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: const Text('Platform terms'),
                    subtitle: const Text('Current terms of use'),
                    onTap: () => _openLegalDoc(
                      context,
                      docKey: 'platform_terms',
                      title: 'Platform terms',
                    ),
                  ),
                  if (canReadFeedback())
                    ListTile(
                      leading: const Icon(Icons.forum_outlined),
                      title: const Text('Pilot feedback'),
                      subtitle: const Text('Messages sent from this workspace'),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const FeedbackListView(),
                          ),
                        );
                      },
                    ),
                  if (_canManageXero())
                    ListTile(
                      leading: const Icon(Icons.account_balance_outlined),
                      title: const Text('Integrations · Xero'),
                      subtitle: const Text(
                        'Optional — hours go as drafts; finish pay in Xero',
                      ),
                      onTap:
                          () => AppNavigator.push(AppRoutes.staffXeroSettings),
                    ),
                  if (_canViewAuditConfig())
                    ListTile(
                      key: const Key('settings-audit-config-tile'),
                      leading: const Icon(Icons.fact_check_outlined),
                      title: const Text('Audit constants & standards'),
                      subtitle: const Text(
                        'Alert timings, practice standards and evidence mappings',
                      ),
                      onTap: () => AppNavigator.push(AppRoutes.staffAuditConfig),
                    ),
                  if (_canViewKeyPersonnel())
                    ListTile(
                      key: const Key('settings-key-personnel-tile'),
                      leading: const Icon(Icons.badge_outlined),
                      title: const Text('Key personnel'),
                      subtitle: const Text(
                        'Suitability and conflict-declaration register',
                      ),
                      onTap: () =>
                          AppNavigator.push(AppRoutes.staffKeyPersonnel),
                    ),
                  ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: const Text('Coming next'),
                    subtitle: const Text('Roadmap flags for this environment'),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ComingNextView(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 32),
                  const Text(
                    'Timezone and public holiday jurisdiction (when API exposes them).',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller.timezoneCtrl,
                    enabled: controller.canManage,
                    decoration: const InputDecoration(
                      labelText: 'Timezone (e.g. Australia/Sydney)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller.jurisdictionCtrl,
                    enabled: controller.canManage,
                    decoration: const InputDecoration(
                      labelText: 'Public holiday jurisdiction',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller.providerAbnCtrl,
                    enabled: controller.canManage,
                    decoration: const InputDecoration(
                      labelText: 'Provider ABN (11 digits)',
                      helperText:
                          'Required before plan-managed claim exports. '
                          '11 digits, ABR checksum.',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Unregistered providers use 90% of catalogue price limits '
                    'from 1 Jan 2027 (snapshotted at publish).',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: controller.ndisProviderRegistrationStatus.value,
                    decoration: const InputDecoration(
                      labelText: 'NDIS provider registration',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'registered',
                        child: Text('Registered'),
                      ),
                      DropdownMenuItem(
                        value: 'unregistered',
                        child: Text('Unregistered (−10% from 2027)'),
                      ),
                    ],
                    onChanged:
                        controller.canManage
                            ? (v) {
                              if (v != null) {
                                controller
                                    .ndisProviderRegistrationStatus
                                    .value = v;
                              }
                            }
                            : null,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'NDIS registration & audit dates',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Planning dates commonly sampled during NDIS audits. '
                    'For certification, mid-term defaults to start + 18 months '
                    'when left blank.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller.ndisRegistrationNumberCtrl,
                    enabled: controller.canManage,
                    decoration: const InputDecoration(
                      labelText: 'NDIS registration number',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    value: controller.ndisAuditType.value,
                    decoration: const InputDecoration(
                      labelText: 'Audit type',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Not set'),
                      ),
                      DropdownMenuItem(
                        value: 'verification',
                        child: Text('Verification'),
                      ),
                      DropdownMenuItem(
                        value: 'certification',
                        child: Text('Certification'),
                      ),
                    ],
                    onChanged: controller.canManage
                        ? (v) => controller.ndisAuditType.value = v
                        : null,
                  ),
                  const SizedBox(height: 12),
                  _AuditDateField(
                    label: 'Registration start',
                    value: controller.registrationStartDate.value,
                    enabled: controller.canManage,
                    onPick: () => controller.pickDate(
                      context,
                      controller.registrationStartDate,
                    ),
                    onClear: () =>
                        controller.registrationStartDate.value = null,
                  ),
                  const SizedBox(height: 8),
                  _AuditDateField(
                    label: 'Registration expiry',
                    value: controller.registrationExpiryDate.value,
                    enabled: controller.canManage,
                    onPick: () => controller.pickDate(
                      context,
                      controller.registrationExpiryDate,
                    ),
                    onClear: () =>
                        controller.registrationExpiryDate.value = null,
                  ),
                  const SizedBox(height: 8),
                  _AuditDateField(
                    label: 'Mid-term audit due',
                    value: controller.midtermAuditDueDate.value,
                    enabled: controller.canManage,
                    onPick: () => controller.pickDate(
                      context,
                      controller.midtermAuditDueDate,
                    ),
                    onClear: () => controller.midtermAuditDueDate.value = null,
                  ),
                  const SizedBox(height: 8),
                  _AuditDateField(
                    label: 'Recertification due',
                    value: controller.recertificationDueDate.value,
                    enabled: controller.canManage,
                    onPick: () => controller.pickDate(
                      context,
                      controller.recertificationDueDate,
                    ),
                    onClear: () =>
                        controller.recertificationDueDate.value = null,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller.approvedAuditorNameCtrl,
                    enabled: controller.canManage,
                    decoration: const InputDecoration(
                      labelText: 'Approved auditor name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller.registeredGroupsCtrl,
                    enabled: controller.canManage,
                    decoration: const InputDecoration(
                      labelText: 'Registered groups',
                      helperText: 'Comma-separated registration groups',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Default progress-note template for visits when a client '
                    'has no form defaults of their own.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    key: const Key('tenant-default-progress-note'),
                    value: () {
                      final id = controller.defaultProgressNoteTemplateId.value;
                      final ids = {
                        for (final t in controller.formTemplates) t.id,
                      };
                      return id != null && ids.contains(id) ? id : null;
                    }(),
                    decoration: const InputDecoration(
                      labelText: 'Org default progress note',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('None'),
                      ),
                      for (final t in controller.formTemplates)
                        DropdownMenuItem<String?>(
                          value: t.id,
                          child: Text(t.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged:
                        controller.canManage
                            ? (v) =>
                                controller.defaultProgressNoteTemplateId.value =
                                    v
                            : null,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'When a visit uses enforce geofence: soft allows the punch '
                    'and opens a variance for review; hard blocks with '
                    'geofence_rejected.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: controller.geofenceOutsidePolicy.value,
                    decoration: const InputDecoration(
                      labelText: 'Outside geofence policy',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'soft',
                        child: Text('Soft (allow + variance)'),
                      ),
                      DropdownMenuItem(
                        value: 'hard',
                        child: Text('Hard (reject punch)'),
                      ),
                    ],
                    onChanged:
                        controller.canManage
                            ? (v) {
                              if (v != null) {
                                controller.geofenceOutsidePolicy.value = v;
                              }
                            }
                            : null,
                  ),
                  const SizedBox(height: 16),
                  if (controller.canManage)
                    AsyncElevatedButton(
                      onPressed: controller.save,
                      isLoading: controller.isSaving.value,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cta,
                        foregroundColor: AppColors.onPrimary,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Save'),
                    ),
                  const DataResidencyFootnote(),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _AuditDateField extends StatelessWidget {
  const _AuditDateField({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final DateTime? value;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixIcon: value != null && enabled
            ? IconButton(
                tooltip: 'Clear',
                onPressed: onClear,
                icon: const Icon(Icons.clear),
              )
            : null,
      ),
      child: InkWell(
        onTap: enabled ? onPick : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            value == null ? 'Not set' : formatVisitDate(value!),
            style: TextStyle(
              color: enabled ? null : Theme.of(context).disabledColor,
            ),
          ),
        ),
      ),
    );
  }
}
