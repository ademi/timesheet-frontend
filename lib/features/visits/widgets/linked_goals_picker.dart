import 'package:flutter/material.dart';

import '../../../app/themes/app_colors.dart';
import '../../clients/data/models/support_plan_models.dart';
import '../../clients/utils/support_plan_keys.dart';

/// One selectable support plan goal (G12 — progress note ↔ goal linkage).
class LinkedGoalOption {
  const LinkedGoalOption({required this.id, required this.label});

  final String id;
  final String label;
}

/// Builds options from shift-brief goal maps (`id`, `ndis_goal`). Goals with
/// no id are skipped — they cannot be linked server-side.
List<LinkedGoalOption> goalOptionsFromMaps(Iterable<Map<String, dynamic>> goals) {
  final out = <LinkedGoalOption>[];
  for (final g in goals) {
    final id = g['id']?.toString().trim() ?? '';
    if (id.isEmpty) continue;
    final text = (g['ndis_goal']?.toString().trim() ?? '');
    out.add(LinkedGoalOption(id: id, label: text.isEmpty ? 'Goal' : text));
  }
  return out;
}

/// Builds options from the active (else most recent) support plan.
List<LinkedGoalOption> goalOptionsFromPlans(List<SupportPlanDto> plans) {
  if (plans.isEmpty) return const [];
  SupportPlanDto? chosen;
  for (final p in plans) {
    if (p.status == SupportPlanKeys.statusActive) {
      chosen = p;
      break;
    }
  }
  chosen ??= plans.first;
  return [
    for (final g in chosen.body.goals)
      if (g.id.trim().isNotEmpty)
        LinkedGoalOption(
          id: g.id.trim(),
          label: g.ndisGoal.trim().isEmpty ? 'Goal' : g.ndisGoal.trim(),
        ),
  ];
}

/// Optional multi-select of support plan goals for a progress note.
///
/// Renders nothing when [options] is empty (no client / no goals).
class LinkedGoalsPicker extends StatelessWidget {
  const LinkedGoalsPicker({
    super.key,
    required this.options,
    required this.selectedIds,
    required this.onChanged,
    this.enabled = true,
  });

  final List<LinkedGoalOption> options;
  final List<String> selectedIds;
  final ValueChanged<List<String>> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('linked-goals-picker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Link to Support Plan Goals (optional)',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final o in options)
              FilterChip(
                key: Key('linked-goal-chip-${o.id}'),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: Text(
                    o.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                selected: selectedIds.contains(o.id),
                onSelected: enabled
                    ? (on) {
                        final next = List<String>.of(selectedIds);
                        if (on) {
                          if (!next.contains(o.id)) next.add(o.id);
                        } else {
                          next.remove(o.id);
                        }
                        onChanged(next);
                      }
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}
