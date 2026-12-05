import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../../../shared/utils/humanize_label.dart';
import '../../../shared/widgets/async_action.dart';
import '../../subscription/billing_gate.dart';
import '../../credentials/widgets/credential_status_chip.dart';
import '../../engagements/data/models/engagement_models.dart';
import '../controllers/staff_compliance_controller.dart';
import '../data/models/notification_display.dart';
import '../widgets/notification_bell_button.dart';

/// Which privacy / OAIC panes to show under Quality & Compliance.
enum StaffComplianceMode {
  /// Rights, access history, and alerts.
  rightsAccess,

  /// OAIC notifiable data breaches only (not NDIS incidents).
  dataBreaches,
}

class StaffComplianceView extends GetView<StaffComplianceController> {
  const StaffComplianceView({
    super.key,
    this.mode = StaffComplianceMode.rightsAccess,
  });

  final StaffComplianceMode mode;

  @override
  Widget build(BuildContext context) {
    final isBreaches = mode == StaffComplianceMode.dataBreaches;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          isBreaches ? 'Data breaches (OAIC)' : 'Rights & access',
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => AppNavigator.go(AppRoutes.staffCompliance),
        ),
        actions: shellAppBarActions(
          leadingActions: [
            if (controller.canReviewCreds)
              TextButton(
                onPressed: () =>
                    AppNavigator.push(AppRoutes.staffCredentialReview),
                child: const Text('Credential review'),
              ),
          ],
        ),
      ),
      body: Obx(() {
        final tab = isBreaches ? 2 : controller.tabIndex.value;
        final err =
            isBreaches
                ? controller.incidentsError.value
                : controller.errorMessage.value;
        return Column(
          children: [
            if (err != null)
              Padding(padding: const EdgeInsets.all(12), child: _ErrorBox(err)),
            if (!isBreaches)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    if (controller.canRights)
                      ChoiceChip(
                        label: const Text('Rights'),
                        selected: tab == 0,
                        onSelected: (_) => controller.tabIndex.value = 0,
                      ),
                    if (controller.canAudit)
                      ChoiceChip(
                        label: const Text('Access history'),
                        selected: tab == 1,
                        onSelected: (_) => controller.openAccessHistory(),
                      ),
                    ChoiceChip(
                      label: const Text('Alerts'),
                      selected: tab == 3,
                      onSelected: (_) => controller.tabIndex.value = 3,
                    ),
                  ],
                ),
              ),
            if (isBreaches)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  'OAIC notifiable data breaches. NDIS participant incidents '
                  'live under Quality & Compliance → NDIS incidents.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ),
            Expanded(
              child:
                  controller.isLoading.value
                      ? const Center(child: CircularProgressIndicator())
                      : RefreshIndicator(
                        onRefresh:
                            tab == 1
                                ? () async {
                                  await controller.load();
                                  await controller.refreshAccessHistory();
                                }
                                : controller.load,
                        child:
                            isBreaches
                                ? _IncidentsTab(controller: controller)
                                : tab == 0
                                ? _RightsTab(controller: controller)
                                : tab == 1
                                ? _AccessTab(controller: controller)
                                : _AlertsTab(controller: controller),
                      ),
            ),
          ],
        );
      }),
    );
  }
}

class _RightsTab extends StatelessWidget {
  const _RightsTab({required this.controller});
  final StaffComplianceController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (controller.rights.isEmpty)
                  const Text('No rights requests.'),
                for (final r in controller.rights)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        '${humanizeLabel(r.requestType)} · ${humanizeLabel(r.status)}',
                      ),
                      subtitle: Text(
                        '${r.createdAt.toLocal()}'
                        '${r.notes != null ? '\n${r.notes}' : ''}',
                      ),
                      isThreeLine: r.notes != null,
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _AccessTab extends StatelessWidget {
  const _AccessTab({required this.controller});
  final StaffComplianceController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final selectedId = controller.selectedCredentialId.value;
      final selectedContractorId = controller.selectedContractorId.value;
      final err = controller.accessHistoryError.value;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Autocomplete<EngagementOut>(
                  displayStringForOption: controller.contractorLabel,
                  optionsBuilder: (textEditingValue) {
                    final query = textEditingValue.text.trim().toLowerCase();
                    if (query.isEmpty) return controller.contractorOptions;
                    return controller.contractorOptions.where(
                      (contractor) => controller
                          .contractorLabel(contractor)
                          .toLowerCase()
                          .contains(query),
                    );
                  },
                  onSelected: controller.selectContractor,
                  fieldViewBuilder: (
                    context,
                    textController,
                    focusNode,
                    onFieldSubmitted,
                  ) {
                    return TextField(
                      controller: textController,
                      focusNode: focusNode,
                      onChanged: (_) => controller.clearSelectedContractor(),
                      decoration: InputDecoration(
                        labelText: 'Support worker',
                        hintText:
                            controller.isLoadingContractors.value
                                ? 'Loading support workers…'
                                : 'Search by name',
                        border: const OutlineInputBorder(),
                        suffixIcon:
                            controller.isLoadingContractors.value
                                ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                                : null,
                      ),
                    );
                  },
                  optionsViewBuilder: (context, onSelected, options) {
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 4,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 240),
                          child: ListView(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            children: options
                                .map(
                                  (contractor) => ListTile(
                                    title: Text(
                                      controller.contractorLabel(contractor),
                                    ),
                                    onTap: () => onSelected(contractor),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (selectedContractorId != null) ...[
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed:
                        controller.isLoadingCredentials.value
                            ? null
                            : controller.loadContractorCredentials,
                    child:
                        controller.isLoadingCredentials.value
                            ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Text('Load credentials'),
                  ),
                ],
                if (controller.credentialOptions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String?>(selectedId),
                    value: selectedId,
                    decoration: const InputDecoration(
                      labelText: 'Credential',
                      border: OutlineInputBorder(),
                    ),
                    hint: const Text('Select credential'),
                    items: controller.credentialOptions
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(
                              '${c.displayLabel} · ${credentialStatusLabel(c.status)}',
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: controller.selectCredential,
                  ),
                ],
                if (err != null) ...[
                  const SizedBox(height: 12),
                  _ErrorBox(err),
                ],
                const SizedBox(height: 12),
                if (controller.isLoadingAccessHistory.value)
                  const Center(child: CircularProgressIndicator())
                else if (selectedId == null)
                  const Text('Select a credential to view access history.')
                else if (controller.accessHistory.isEmpty)
                  const Text('No access history entries.')
                else
                  for (final e in controller.accessHistory)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(
                          e.action != null
                              ? humanizeLabel(e.action!)
                              : 'Event',
                        ),
                        subtitle: Text(
                          '${e.createdAt.toLocal()}'
                          '${e.actorLabel != null ? ' · ${e.actorLabel}' : ''}'
                          '${e.detail != null ? '\n${e.detail}' : ''}',
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _IncidentsTab extends StatelessWidget {
  const _IncidentsTab({required this.controller});
  final StaffComplianceController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final selected = controller.selectedIncident.value;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Dates below come from the API (including any assessment due). '
                  'This screen does not provide legal advice.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                if (controller.canIncidents) ...[
                  TextField(
                    controller: controller.incidentTitleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'New data breach title *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller.incidentDescCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  AsyncElevatedButton(
                    onPressed: controller.createIncident,
                    isLoading: controller.isSaving.value,
                    child: const Text('Create data breach'),
                  ),
                  const Divider(height: 32),
                ],
                if (controller.incidents.isEmpty)
                  const Text('No data breaches recorded.'),
                for (final i in controller.incidents)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(i.title),
                      subtitle: Text(
                        '${humanizeLabel(i.status)}'
                        '${i.assessmentClockLabel != null ? '\n${i.assessmentClockLabel}' : ''}',
                      ),
                      isThreeLine: i.assessmentClockLabel != null,
                      trailing:
                          controller.isSaving.value &&
                                  controller.selectedIncident.value?.id == i.id
                              ? const ButtonLoadingIndicator()
                              : null,
                      onTap:
                          controller.isSaving.value
                              ? null
                              : () => controller.openIncident(i),
                    ),
                  ),
                if (selected != null) ...[
                  const Divider(height: 24),
                  Text('Detail', style: Get.textTheme.titleMedium),
                  Text(selected.description ?? 'No description'),
                  if (selected.assessmentClockLabel != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(selected.assessmentClockLabel!),
                    ),
                  if (controller.canIncidents && selected.status != 'closed')
                    AsyncTextButton(
                      onPressed: () => controller.closeIncident(selected),
                      isLoading: controller.isSaving.value,
                      child: const Text('Mark closed'),
                    ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _AlertsTab extends StatelessWidget {
  const _AlertsTab({required this.controller});
  final StaffComplianceController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Recent notification events (credentials / visits / engagement).',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                if (controller.events.isEmpty) const Text('No events.'),
                for (final e in controller.events)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(notificationTitle(e.eventType, e.payload)),
                      subtitle: Text(formatNotificationTime(e.createdAt)),
                    ),
                  ),
                TextButton(
                  onPressed: BillingGate.openBillingUrl,
                  child: const Text('Open billing URL'),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.error)),
    );
  }
}
