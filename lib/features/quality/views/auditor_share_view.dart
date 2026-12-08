import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../controllers/auditor_share_controller.dart';
import '../data/models/audit_cycle_models.dart';
import '../widgets/quality_form_helpers.dart';

/// Public, read-only external auditor viewer (`/auditor/:token`, no login).
class AuditorShareView extends StatelessWidget {
  const AuditorShareView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AuditorShareController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Auditor view'),
        automaticallyImplyLeading: false,
        actions: [
          Obx(
            () =>
                c.isLocked
                    ? const SizedBox.shrink()
                    : TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.onPrimary,
                      ),
                      onPressed: c.lock,
                      child: const Text('Lock'),
                    ),
          ),
        ],
      ),
      body: Obx(() {
        return Column(
          children: [
            if (c.isLoading.value || c.isDownloading.value)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PageContent(
                    width: PageContentWidth.narrow,
                    child:
                        c.isLocked
                            ? _PasscodeGate(controller: c)
                            : _ShareContent(controller: c),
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

class _PasscodeGate extends StatelessWidget {
  const _PasscodeGate({required this.controller});

  final AuditorShareController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Obx(() {
      final err = c.errorMessage.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Enter passcode', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'This is a read-only view shared with you by the provider. Enter '
            'the passcode you were sent separately from the link. Access is '
            'time-limited and every view is logged.',
            style: TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          if (!c.hasToken)
            const QualityCard(
              highlight: true,
              child: Text(
                'This link is incomplete. Ask the provider to resend it.',
              ),
            )
          else ...[
            TextField(
              key: const Key('auditor-passcode-field'),
              controller: c.passcodeCtrl,
              obscureText: true,
              autofocus: true,
              enableSuggestions: false,
              autocorrect: false,
              onSubmitted: (_) => c.unlock(),
              decoration: const InputDecoration(
                labelText: 'Passcode',
                border: OutlineInputBorder(),
              ),
            ),
            if (err != null) ...[
              const SizedBox(height: 8),
              Text(
                err,
                key: const Key('auditor-passcode-error'),
                style: const TextStyle(color: AppColors.error),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('auditor-passcode-submit'),
              onPressed: c.isLoading.value ? null : () => c.unlock(),
              child: const Text('View'),
            ),
          ],
        ],
      );
    });
  }
}

String _participantLabel(Map<String, dynamic> p) {
  for (final k in const [
    'display_name',
    'client_name',
    'full_name',
    'name',
    'client_id',
    'id',
  ]) {
    final v = p[k]?.toString();
    if (v != null && v.isNotEmpty) return v;
  }
  return 'Participant';
}

class _ShareContent extends StatelessWidget {
  const _ShareContent({required this.controller});

  final AuditorShareController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final d = c.data.value;
    if (d == null) return const SizedBox.shrink();
    final err = c.errorMessage.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          d.cycleTitle ?? 'Audit cycle',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        const Text(
          'Read-only. Helps maintain records commonly sampled in NDIS audits.',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        if (err != null) ...[
          const SizedBox(height: 8),
          Text(err, style: const TextStyle(color: AppColors.error)),
        ],
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const Key('auditor-download-zip'),
            onPressed: c.isDownloading.value ? null : c.downloadZip,
            icon: const Icon(Icons.download_outlined, size: 18),
            label: const Text('Download ZIP'),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Sampled participants (${d.participants.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (d.participants.isEmpty)
          const QualityCard(
            child: Text(
              'No participants in the sample.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          )
        else
          for (final p in d.participants) ...[
            QualityCard(child: Text(_participantLabel(p))),
            const SizedBox(height: 4),
          ],
        const SizedBox(height: 20),
        Text(
          'Corrective action plans (${d.caps.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (d.caps.isEmpty)
          const QualityCard(
            child: Text(
              'No corrective action plans.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          )
        else
          for (final raw in d.caps) ...[
            _CapSummaryTile(
              cap: CapOut.fromJson({'id': raw['id'] ?? '', ...raw}),
            ),
            const SizedBox(height: 4),
          ],
        if (d.disclaimer != null) ...[
          const SizedBox(height: 16),
          Text(
            d.disclaimer!,
            style: const TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _CapSummaryTile extends StatelessWidget {
  const _CapSummaryTile({required this.cap});

  final CapOut cap;

  @override
  Widget build(BuildContext context) {
    return QualityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            children: [
              QualityPill(label: CapFindingRating.label(cap.findingRating)),
              QualityPill(
                label: CapStatus.label(
                  cap.isClosed ? CapStatus.closed : cap.status,
                ),
              ),
              if (cap.standardCode != null)
                QualityPill(label: cap.standardCode!),
            ],
          ),
          if (cap.findingDescription != null) ...[
            const SizedBox(height: 6),
            Text(cap.findingDescription!),
          ],
        ],
      ),
    );
  }
}
