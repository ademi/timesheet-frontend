import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/visit_datetime_format.dart';
import '../../../shared/widgets/app_toast.dart';
import '../controllers/key_personnel_controller.dart';
import '../data/models/key_personnel_models.dart';
import '../widgets/quality_form_helpers.dart';
import '../widgets/quality_read_only_banner.dart';

String _shortDate(DateTime? d) => d == null ? '—' : formatVisitDate(d);

/// Settings → Key personnel suitability register (FE-5.4c).
class KeyPersonnelView extends StatelessWidget {
  const KeyPersonnelView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<KeyPersonnelController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Key personnel'),
        actions: [
          Obx(
            () =>
                c.canManage
                    ? IconButton(
                      key: const Key('key-personnel-add'),
                      tooltip: 'Add person',
                      onPressed:
                          c.isSaving.value
                              ? null
                              : () => _showPersonDialog(context, c),
                      icon: const Icon(Icons.add),
                    )
                    : const SizedBox.shrink(),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: c.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Obx(() {
        final list = c.visible;
        return Column(
          children: [
            if (c.isLoading.value || c.isSaving.value)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PageContent(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Suitability register for key personnel: screening '
                          'reference, suitability check and conflict-of-interest '
                          'declaration dates. Helps maintain records commonly '
                          'sampled in NDIS audits.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        if (c.isReadOnly) ...[
                          const SizedBox(height: 8),
                          const QualityReadOnlyBanner(),
                        ],
                        if (c.errorMessage.value != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            c.errorMessage.value!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Show former key personnel'),
                          value: c.showFormer.value,
                          onChanged: (v) => c.showFormer.value = v,
                        ),
                        const SizedBox(height: 8),
                        if (list.isEmpty && !c.isLoading.value)
                          QualityCard(
                            child: Text(
                              c.canManage
                                  ? 'No key personnel recorded yet.'
                                  : 'No key personnel have been recorded.',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                              ),
                            ),
                          )
                        else
                          for (final p in list) ...[
                            _PersonTile(controller: c, person: p),
                            const SizedBox(height: 6),
                          ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.controller, required this.person});

  final KeyPersonnelController controller;
  final KeyPersonnelOut person;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = person;
    final busy = c.isSaving.value;
    return QualityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  p.fullName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (!p.isCurrent())
                const QualityPill(label: 'Former')
              else if (p.hasGaps)
                const QualityPill(
                  label: 'Checks outstanding',
                  fg: QualityPill.amberFg,
                  bg: QualityPill.amberBg,
                ),
            ],
          ),
          if (p.roleTitle != null)
            Text(
              p.roleTitle!,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          const SizedBox(height: 6),
          Text(
            'Role ${_shortDate(p.startDate)} – ${p.endDate == null ? 'present' : _shortDate(p.endDate)}'
            '${p.workerScreeningRef != null ? ' · Screening ${p.workerScreeningRef}' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          Text(
            'Suitability checked ${_shortDate(p.suitabilityCheckedAt)} · '
            'Conflicts declared ${_shortDate(p.conflictDeclaredAt)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (c.canManage) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed:
                      busy
                          ? null
                          : () => _showPersonDialog(context, c, existing: p),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
                if (p.suitabilityCheckedAt == null)
                  OutlinedButton(
                    onPressed: busy ? null : () => c.markSuitabilityChecked(p),
                    child: const Text('Mark suitability checked'),
                  ),
                if (p.conflictDeclaredAt == null)
                  OutlinedButton(
                    onPressed: busy ? null : () => c.markConflictDeclared(p),
                    child: const Text('Mark conflicts declared'),
                  ),
                if (p.isCurrent() && p.endDate == null)
                  TextButton(
                    onPressed: busy ? null : () => c.endRole(p),
                    child: const Text('End role today'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _showPersonDialog(
  BuildContext context,
  KeyPersonnelController c, {
  KeyPersonnelOut? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
  final roleCtrl = TextEditingController(text: existing?.roleTitle ?? '');
  final refCtrl = TextEditingController(
    text: existing?.workerScreeningRef ?? '',
  );
  DateTime? start = existing?.startDate?.toLocal();
  DateTime? end = existing?.endDate?.toLocal();
  DateTime? checked = existing?.suitabilityCheckedAt?.toLocal();
  DateTime? declared = existing?.conflictDeclaredAt?.toLocal();
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setState) {
              Widget dateField(
                String label,
                DateTime? value,
                ValueChanged<DateTime?> onChanged,
              ) => Padding(
                padding: const EdgeInsets.only(top: 12),
                child: QualityPickerField(
                  label: label,
                  valueText: value == null ? '' : _shortDate(value),
                  onTap: () async {
                    final d = await pickQualityDate(ctx, initial: value);
                    if (d != null) setState(() => onChanged(d));
                  },
                  onClear: () => setState(() => onChanged(null)),
                ),
              );
              return AlertDialog(
                title: Text(
                  existing == null ? 'Add key personnel' : 'Edit key personnel',
                ),
                content: SizedBox(
                  width: 480,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: roleCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Role / title',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: refCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Worker screening reference',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        dateField('Start date', start, (v) => start = v),
                        dateField('End date', end, (v) => end = v),
                        dateField(
                          'Suitability checked',
                          checked,
                          (v) => checked = v,
                        ),
                        dateField(
                          'Conflicts declared',
                          declared,
                          (v) => declared = v,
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
                      if (nameCtrl.text.trim().isEmpty) {
                        AppToast.error('Key personnel', 'Name is required');
                        return;
                      }
                      if (start != null &&
                          end != null &&
                          end!.isBefore(start!)) {
                        AppToast.error(
                          'Key personnel',
                          'End date must be after the start date',
                        );
                        return;
                      }
                      Navigator.pop(ctx, true);
                    },
                    child: Text(existing == null ? 'Add' : 'Save'),
                  ),
                ],
              );
            },
          ),
    );
    if (ok != true) return;
    if (existing == null) {
      await c.create(
        fullName: nameCtrl.text,
        roleTitle: roleCtrl.text,
        startDate: start,
        endDate: end,
        workerScreeningRef: refCtrl.text,
        suitabilityCheckedAt: checked,
        conflictDeclaredAt: declared,
      );
    } else {
      await c.patch(
        existing,
        KeyPersonnelRequests.patch(
          fullName: nameCtrl.text,
          roleTitle: roleCtrl.text,
          workerScreeningRef: refCtrl.text,
          startDate: start,
          endDate: end,
          suitabilityCheckedAt: checked,
          conflictDeclaredAt: declared,
          clearEndDate: end == null && existing.endDate != null,
        ),
      );
    }
  } finally {
    nameCtrl.dispose();
    roleCtrl.dispose();
    refCtrl.dispose();
  }
}
