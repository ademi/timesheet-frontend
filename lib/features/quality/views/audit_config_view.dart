import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../controllers/audit_config_controller.dart';
import '../data/models/quality_config_models.dart';
import '../widgets/quality_read_only_banner.dart';

/// Shown when the API returns no disclaimer text.
const String _kFallbackDisclaimer =
    'These values are configuration aids for your own workflows. '
    'Confirm your regulatory obligations with your registration authority '
    'or professional adviser.';

/// Settings → Audit constants & Practice Standards (FE-4.1).
class AuditConfigView extends GetView<AuditConfigController> {
  const AuditConfigView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Audit constants & standards'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: c.refreshAll,
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Constants'),
              Tab(text: 'Standards'),
              Tab(text: 'Mappings'),
            ],
          ),
        ),
        body: Column(
          children: [
            Obx(() {
              final loading =
                  c.isLoadingConfig.value || c.isLoadingCatalog.value;
              return loading
                  ? const LinearProgressIndicator(minHeight: 2)
                  : const SizedBox(height: 2);
            }),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: PageContent(
                child: Obx(() {
                  final d = c.config.value?.disclaimer ?? '';
                  return _DisclaimerCard(
                    text: d.isEmpty ? _kFallbackDisclaimer : d,
                  );
                }),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _ConstantsTab(controller: c),
                  _StandardsTab(controller: c),
                  _MappingsTab(controller: c),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('audit-config-disclaimer'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.error)),
    );
  }
}

// ---------------------------------------------------------------------------
// Constants tab
// ---------------------------------------------------------------------------

class _ConstantsTab extends StatelessWidget {
  const _ConstantsTab({required this.controller});

  final AuditConfigController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final cfg = c.config.value;
      final err = c.configError.value;
      if (cfg == null && c.isLoadingConfig.value) {
        return const Center(child: CircularProgressIndicator());
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tenant regulatory constants',
                  style: Get.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Leave a value on the platform default, or override it for '
                  'this workspace. Overrides apply to new alerts and due dates.',
                  style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                ),
                if (!c.canManageConfig) ...[
                  const SizedBox(height: 8),
                  const QualityReadOnlyBanner(),
                ],
                if (err != null) ...[
                  const SizedBox(height: 12),
                  _ErrorText(err),
                ],
                if (cfg != null) ...[
                  const SizedBox(height: 16),
                  _OverrideCard(
                    controller: c,
                    configKey: QualityConfigKeys.p1IncidentHours,
                    title: 'P1 incident alert lead',
                    helper: 'Hours allowed before a priority 1 incident alert.',
                    child: _IntField(
                      controller: c,
                      configKey: QualityConfigKeys.p1IncidentHours,
                      ctrl: c.p1HoursCtrl,
                      label: 'Hours',
                    ),
                  ),
                  _OverrideCard(
                    controller: c,
                    configKey: QualityConfigKeys.p2IncidentBusinessDays,
                    title: 'P2 incident alert lead',
                    helper:
                        'Business days allowed before a priority 2 incident alert.',
                    child: _IntField(
                      controller: c,
                      configKey: QualityConfigKeys.p2IncidentBusinessDays,
                      ctrl: c.p2DaysCtrl,
                      label: 'Business days',
                    ),
                  ),
                  _OverrideCard(
                    controller: c,
                    configKey: QualityConfigKeys.capDefaultDueDays,
                    title: 'Corrective action plan (CAP) default due',
                    helper: 'Default number of days to complete a new CAP.',
                    child: _IntField(
                      controller: c,
                      configKey: QualityConfigKeys.capDefaultDueDays,
                      ctrl: c.capDueDaysCtrl,
                      label: 'Days',
                    ),
                  ),
                  _OverrideCard(
                    controller: c,
                    configKey: QualityConfigKeys.credentialAlertLeadDays,
                    title: 'Credential alert bands',
                    helper:
                        'Days before expiry to raise credential alerts, '
                        'comma-separated (e.g. 60, 30, 14, 7).',
                    child: _IntField(
                      controller: c,
                      configKey: QualityConfigKeys.credentialAlertLeadDays,
                      ctrl: c.credentialBandsCtrl,
                      label: 'Days before expiry',
                      numeric: false,
                    ),
                  ),
                  _OverrideCard(
                    controller: c,
                    configKey: QualityConfigKeys.noteLateGraceMinutes,
                    title: 'Progress note late grace',
                    helper:
                        'Minutes after visit end before a note is flagged late.',
                    child: _IntField(
                      controller: c,
                      configKey: QualityConfigKeys.noteLateGraceMinutes,
                      ctrl: c.noteGraceCtrl,
                      label: 'Minutes',
                    ),
                  ),
                  _OverrideCard(
                    controller: c,
                    configKey: QualityConfigKeys.saRosterGateMode,
                    title: 'SA roster gate',
                    helper:
                        'How rostering handles workers with missing or '
                        'expired checks: off, warn only, or hard block.',
                    child: _GateModeField(controller: c),
                  ),
                  _OverrideCard(
                    controller: c,
                    configKey: QualityConfigKeys.module2aEnabled,
                    title: 'Module 2A',
                    helper:
                        'Enable restrictive practices (Module 2A) registers '
                        'and reporting for this workspace.',
                    child: Obx(() {
                      final on = c.overrideOn.contains(
                        QualityConfigKeys.module2aEnabled,
                      );
                      return SwitchListTile(
                        key: const Key('audit-config-module2a'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Module 2A enabled'),
                        value: c.module2aEnabled.value,
                        onChanged:
                            c.canManageConfig && on
                                ? (v) => c.module2aEnabled.value = v
                                : null,
                      );
                    }),
                  ),
                  _OverrideCard(
                    controller: c,
                    configKey: QualityConfigKeys.auditExternalShare,
                    title: 'External audit sharing',
                    helper:
                        'audit_external_share — allow minting passcode-gated '
                        'external auditor share links for audit cycles.',
                    child: Obx(() {
                      final on = c.overrideOn.contains(
                        QualityConfigKeys.auditExternalShare,
                      );
                      return SwitchListTile(
                        key: const Key('audit-config-external-share'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('audit_external_share enabled'),
                        value: c.auditExternalShare.value,
                        onChanged:
                            c.canManageConfig && on
                                ? (v) => c.auditExternalShare.value = v
                                : null,
                      );
                    }),
                  ),
                  const SizedBox(height: 4),
                  _InEffectCard(config: cfg),
                  const SizedBox(height: 16),
                  if (c.canManageConfig)
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            key: const Key('audit-config-save'),
                            onPressed:
                                c.isSavingConfig.value ? null : c.saveConfig,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.cta,
                              foregroundColor: AppColors.onPrimary,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            child:
                                c.isSavingConfig.value
                                    ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : const Text('Save constants'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed:
                              c.isSavingConfig.value ? null : c.resetForm,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                  if (cfg.updatedAt != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Last updated ${formatVisitDateTime(cfg.updatedAt!)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _OverrideCard extends StatelessWidget {
  const _OverrideCard({
    required this.controller,
    required this.configKey,
    required this.title,
    required this.helper,
    required this.child,
  });

  final AuditConfigController controller;
  final String configKey;
  final String title;
  final String helper;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            helper,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          Obx(() {
            final on = c.overrideOn.contains(configKey);
            return SwitchListTile(
              key: Key('audit-config-override-$configKey'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                on
                    ? 'Workspace override'
                    : 'Platform default (${c.platformDefaultLabel(configKey)})',
                style: const TextStyle(fontSize: 13),
              ),
              value: on,
              onChanged:
                  c.canManageConfig ? (v) => c.setOverride(configKey, v) : null,
            );
          }),
          child,
        ],
      ),
    );
  }
}

class _IntField extends StatelessWidget {
  const _IntField({
    required this.controller,
    required this.configKey,
    required this.ctrl,
    required this.label,
    this.numeric = true,
  });

  final AuditConfigController controller;
  final String configKey;
  final TextEditingController ctrl;
  final String label;
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final on = c.overrideOn.contains(configKey);
      return TextField(
        key: Key('audit-config-field-$configKey'),
        controller: ctrl,
        enabled: c.canManageConfig && on,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          errorText: c.fieldErrors[configKey],
        ),
      );
    });
  }
}

class _GateModeField extends StatelessWidget {
  const _GateModeField({required this.controller});

  final AuditConfigController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final on = c.overrideOn.contains(QualityConfigKeys.saRosterGateMode);
      final enabled = c.canManageConfig && on;
      return SizedBox(
        width: double.infinity,
        child: SegmentedButton<String>(
          key: const Key('audit-config-gate-mode'),
          segments: const [
            ButtonSegment(value: 'off', label: Text('Off')),
            ButtonSegment(value: 'warn', label: Text('Warn')),
            ButtonSegment(value: 'hard', label: Text('Hard block')),
          ],
          selected: {c.gateMode.value},
          onSelectionChanged:
              enabled
                  ? (s) {
                    if (s.isNotEmpty) c.gateMode.value = s.first;
                  }
                  : null,
        ),
      );
    });
  }
}

class _InEffectCard extends StatelessWidget {
  const _InEffectCard({required this.config});

  final QualityConfigOut config;

  @override
  Widget build(BuildContext context) {
    final e = config.effective;
    final rows = <MapEntry<String, String>>[
      if (e.riskRoleUpdateBusinessDays != null)
        MapEntry(
          'Risk role update window',
          '${e.riskRoleUpdateBusinessDays} business days',
        ),
      if (e.retentionYears != null)
        MapEntry('Retention', '${e.retentionYears} years'),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Also in effect (read-only)',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      r.key,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  Text(r.value, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Standards tab
// ---------------------------------------------------------------------------

class _StandardsTab extends StatelessWidget {
  const _StandardsTab({required this.controller});

  final AuditConfigController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final items = c.filteredStandards;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Practice Standards catalogue',
                        style: Get.textTheme.titleMedium,
                      ),
                    ),
                    if (c.canManageStandards)
                      TextButton.icon(
                        key: const Key('audit-config-add-standard'),
                        onPressed:
                            c.isSavingCatalog.value
                                ? null
                                : () => _showStandardDialog(context, c),
                        icon: const Icon(Icons.add),
                        label: const Text('Add standard'),
                      ),
                  ],
                ),
                if (!c.canManageStandards) ...[
                  const SizedBox(height: 8),
                  const QualityReadOnlyBanner(),
                ],
                if (c.catalogError.value != null) ...[
                  const SizedBox(height: 12),
                  _ErrorText(c.catalogError.value!),
                ],
                const SizedBox(height: 12),
                TextField(
                  key: const Key('audit-config-standard-search'),
                  decoration: const InputDecoration(
                    labelText: 'Search code, domain, indicator',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => c.standardSearch.value = v,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    label: const Text('Active only'),
                    selected: c.activeOnly.value,
                    onSelected: (v) => c.activeOnly.value = v,
                  ),
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  Text(
                    c.isLoadingCatalog.value
                        ? 'Loading…'
                        : 'No practice standards found.',
                  )
                else
                  for (final s in items) ...[
                    _StandardTile(standard: s, controller: c),
                    const SizedBox(height: 6),
                  ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _StandardTile extends StatelessWidget {
  const _StandardTile({required this.standard, required this.controller});

  final PracticeStandardOut standard;
  final AuditConfigController controller;

  @override
  Widget build(BuildContext context) {
    final s = standard;
    final meta = [
      if (s.frameworkCode.isNotEmpty) s.frameworkCode,
      if (s.domain != null) humanizeLabel(s.domain!),
      if (s.module != null) s.module!,
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        s.code,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (!s.active) ...[
                      const SizedBox(width: 8),
                      const Chip(
                        label: Text('Inactive'),
                        visualDensity: VisualDensity.compact,
                        labelStyle: TextStyle(fontSize: 11),
                      ),
                    ],
                  ],
                ),
                if (meta.isNotEmpty)
                  Text(
                    meta,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                if (s.indicatorText.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(s.indicatorText, style: const TextStyle(fontSize: 13)),
                ],
              ],
            ),
          ),
          if (controller.canManageStandards)
            IconButton(
              tooltip: 'Edit standard',
              onPressed:
                  controller.isSavingCatalog.value
                      ? null
                      : () =>
                          _showStandardDialog(context, controller, existing: s),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
    );
  }
}

Future<void> _showStandardDialog(
  BuildContext context,
  AuditConfigController c, {
  PracticeStandardOut? existing,
}) async {
  final frameworkCtrl = TextEditingController(
    text: existing?.frameworkCode ?? '',
  );
  final domainCtrl = TextEditingController(text: existing?.domain ?? '');
  final moduleCtrl = TextEditingController(text: existing?.module ?? '');
  final codeCtrl = TextEditingController(text: existing?.code ?? '');
  final indicatorCtrl = TextEditingController(
    text: existing?.indicatorText ?? '',
  );
  var active = existing?.active ?? true;
  String? error;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: Text(
                    existing == null
                        ? 'Add practice standard'
                        : 'Edit practice standard',
                  ),
                  content: SizedBox(
                    width: 460,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: frameworkCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Framework code',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: domainCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Domain (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: moduleCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Module (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: codeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Code',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: indicatorCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Indicator text',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Active'),
                            value: active,
                            onChanged: (v) => setState(() => active = v),
                          ),
                          if (error != null)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                error!,
                                style: const TextStyle(color: AppColors.error),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (frameworkCtrl.text.trim().isEmpty ||
                            codeCtrl.text.trim().isEmpty ||
                            indicatorCtrl.text.trim().isEmpty) {
                          setState(
                            () =>
                                error =
                                    'Framework code, code and indicator text are required.',
                          );
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: Text(existing == null ? 'Create' : 'Save'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true) return;

    final framework = frameworkCtrl.text.trim();
    final domain = domainCtrl.text.trim();
    final module = moduleCtrl.text.trim();
    final code = codeCtrl.text.trim();
    final indicator = indicatorCtrl.text.trim();

    if (existing == null) {
      await c.createStandard(
        frameworkCode: framework,
        code: code,
        indicatorText: indicator,
        domain: domain,
        module: module,
        active: active,
      );
    } else {
      final body = <String, dynamic>{
        if (framework != existing.frameworkCode) 'framework_code': framework,
        if (code != existing.code) 'code': code,
        if (indicator != existing.indicatorText) 'indicator_text': indicator,
        if (domain != (existing.domain ?? '')) 'domain': domain,
        if (module != (existing.module ?? '')) 'module': module,
        if (active != existing.active) 'active': active,
      };
      await c.patchStandard(existing.id, body);
    }
  } finally {
    frameworkCtrl.dispose();
    domainCtrl.dispose();
    moduleCtrl.dispose();
    codeCtrl.dispose();
    indicatorCtrl.dispose();
  }
}

// ---------------------------------------------------------------------------
// Mappings tab
// ---------------------------------------------------------------------------

class _MappingsTab extends StatelessWidget {
  const _MappingsTab({required this.controller});

  final AuditConfigController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final items = c.mappings.toList(growable: false);
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Evidence mappings',
                        style: Get.textTheme.titleMedium,
                      ),
                    ),
                    if (c.canManageStandards)
                      TextButton.icon(
                        key: const Key('audit-config-add-mapping'),
                        onPressed:
                            c.isSavingCatalog.value || c.standards.isEmpty
                                ? null
                                : () => _showMappingDialog(context, c),
                        icon: const Icon(Icons.add),
                        label: const Text('Add mapping'),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Link record types, document categories and entity types to '
                  'the practice standards they can evidence.',
                  style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                ),
                if (!c.canManageStandards) ...[
                  const SizedBox(height: 8),
                  const QualityReadOnlyBanner(),
                ],
                if (c.catalogError.value != null) ...[
                  const SizedBox(height: 12),
                  _ErrorText(c.catalogError.value!),
                ],
                const SizedBox(height: 12),
                if (items.isEmpty)
                  Text(
                    c.isLoadingCatalog.value
                        ? 'Loading…'
                        : 'No evidence mappings found.',
                  )
                else
                  for (final m in items) ...[
                    _MappingTile(mapping: m, controller: c),
                    const SizedBox(height: 6),
                  ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _MappingTile extends StatelessWidget {
  const _MappingTile({required this.mapping, required this.controller});

  final EvidenceMappingOut mapping;
  final AuditConfigController controller;

  @override
  Widget build(BuildContext context) {
    final m = mapping;
    final std = controller.standardById(m.standardId);
    final code = std?.code ?? m.standardCode ?? m.standardId;
    final chips = <String>[
      if (m.recordType != null) 'Record: ${humanizeLabel(m.recordType!)}',
      if (m.docCategory != null) 'Document: ${humanizeLabel(m.docCategory!)}',
      if (m.entityType != null) 'Entity: ${humanizeLabel(m.entityType!)}',
    ];
    final canManage = controller.canManageStandards;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(code, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (std != null && std.indicatorText.isNotEmpty)
                  Text(
                    std.indicatorText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final t in chips)
                      Chip(
                        label: Text(t),
                        visualDensity: VisualDensity.compact,
                        labelStyle: const TextStyle(fontSize: 11),
                      ),
                    if (chips.isEmpty)
                      const Text(
                        'No criteria set',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            children: [
              Switch(
                value: m.active,
                onChanged:
                    canManage && !controller.isSavingCatalog.value
                        ? (v) => controller.patchMapping(m.id, {'active': v})
                        : null,
              ),
              if (canManage)
                IconButton(
                  tooltip: 'Edit mapping',
                  onPressed:
                      controller.isSavingCatalog.value
                          ? null
                          : () => _showMappingDialog(
                            context,
                            controller,
                            existing: m,
                          ),
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showMappingDialog(
  BuildContext context,
  AuditConfigController c, {
  EvidenceMappingOut? existing,
}) async {
  final recordCtrl = TextEditingController(text: existing?.recordType ?? '');
  final docCtrl = TextEditingController(text: existing?.docCategory ?? '');
  final entityCtrl = TextEditingController(text: existing?.entityType ?? '');
  final standards = c.standards.toList(growable: false);
  String? standardId =
      standards.any((s) => s.id == existing?.standardId)
          ? existing!.standardId
          : null;
  var active = existing?.active ?? true;
  String? error;
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setState) => AlertDialog(
                  title: Text(
                    existing == null ? 'Add evidence mapping' : 'Edit mapping',
                  ),
                  content: SizedBox(
                    width: 460,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: standardId,
                            decoration: const InputDecoration(
                              labelText: 'Practice standard',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final s in standards)
                                DropdownMenuItem(
                                  value: s.id,
                                  child: Text(
                                    '${s.code}${s.active ? '' : ' (inactive)'}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() => standardId = v),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: recordCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Record type (optional)',
                              helperText: 'e.g. incident, complaint, risk',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: docCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Document category (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: entityCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Entity type (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Active'),
                            value: active,
                            onChanged: (v) => setState(() => active = v),
                          ),
                          if (error != null)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                error!,
                                style: const TextStyle(color: AppColors.error),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (standardId == null) {
                          setState(() => error = 'Choose a practice standard.');
                          return;
                        }
                        if (recordCtrl.text.trim().isEmpty &&
                            docCtrl.text.trim().isEmpty &&
                            entityCtrl.text.trim().isEmpty) {
                          setState(
                            () =>
                                error =
                                    'Set at least one of record type, document category or entity type.',
                          );
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: Text(existing == null ? 'Create' : 'Save'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true || standardId == null) return;

    final record = recordCtrl.text.trim();
    final doc = docCtrl.text.trim();
    final entity = entityCtrl.text.trim();

    if (existing == null) {
      await c.createMapping(
        standardId: standardId!,
        recordType: record,
        docCategory: doc,
        entityType: entity,
        active: active,
      );
    } else {
      final body = <String, dynamic>{
        if (standardId != existing.standardId) 'standard_id': standardId,
        if (record != (existing.recordType ?? ''))
          'record_type': record.isEmpty ? null : record,
        if (doc != (existing.docCategory ?? ''))
          'doc_category': doc.isEmpty ? null : doc,
        if (entity != (existing.entityType ?? ''))
          'entity_type': entity.isEmpty ? null : entity,
        if (active != existing.active) 'active': active,
      };
      await c.patchMapping(existing.id, body);
    }
  } finally {
    recordCtrl.dispose();
    docCtrl.dispose();
    entityCtrl.dispose();
  }
}
