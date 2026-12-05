import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/utils/client_search.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/searchable_client_field.dart';
import '../../clients/data/models/client_models.dart';
import '../../clients/data/repositories/clients_repository.dart';
import '../../engagements/data/models/engagement_models.dart';
import '../../engagements/data/repositories/engagements_repository.dart';
import '../../sil/data/models/sil_models.dart';
import '../../sil/data/repositories/sil_repository.dart';
import '../data/models/audit_pack_models.dart';
import '../data/repositories/quality_repository.dart';
import '../utils/quality_file_download.dart';

/// One-shot scope handed to [EvidencePackController] when another screen
/// (e.g. SIL house Module 5A) opens Evidence Packs with a record preselected.
class EvidencePackPreselect {
  const EvidencePackPreselect({
    required this.scopeType,
    required this.scopeId,
    required this.label,
  });

  final AuditPackScopeType scopeType;
  final String scopeId;
  final String label;
}

class EvidencePackController extends GetxController {
  /// Consumed (and cleared) by the next [EvidencePackController.onInit].
  static EvidencePackPreselect? pendingPreselect;

  EvidencePackController({
    required QualityRepository repository,
    required SessionService session,
    required ClientsRepository clientsRepository,
    required EngagementsRepository engagementsRepository,
    required SilRepository silRepository,
  }) : _repository = repository,
       _session = session,
       _clientsRepository = clientsRepository,
       _engagementsRepository = engagementsRepository,
       _silRepository = silRepository;

  final QualityRepository _repository;
  final SessionService _session;
  final ClientsRepository _clientsRepository;
  final EngagementsRepository _engagementsRepository;
  final SilRepository _silRepository;

  final packs = <AuditPackOut>[].obs;
  final clients = <ClientOut>[].obs;
  final engagements = <EngagementOut>[].obs;
  final houses = <SilHouseOut>[].obs;

  final isLoading = false.obs;
  final isGenerating = false.obs;
  final isDownloadingId = RxnString();
  final isLoadingPickers = false.obs;
  final errorMessage = RxnString();

  final scopeType = AuditPackScopeType.participant.obs;
  final selectedScopeId = RxnString();
  final selectedScopeLabel = RxnString();
  final dateRange = Rxn<DateTimeRange>();

  bool get canExport =>
      _session.hasPermission(AppPermissions.qualityAuditPacksExport);

  bool get canView => _session.hasAny([
    AppPermissions.qualityAuditPacksExport,
    AppPermissions.auditDomainView,
  ]);

  List<ClientSearchCandidate> get clientCandidates =>
      SearchableClientField.candidatesFromClients(clients);

  List<EngagementOut> get uniqueWorkers {
    final byContractor = <String, EngagementOut>{};
    for (final e in engagements) {
      byContractor.putIfAbsent(e.contractorId, () => e);
    }
    final list =
        byContractor.values.toList()
          ..sort((a, b) => a.displayName.compareTo(b.displayName));
    return list;
  }

  @override
  void onInit() {
    super.onInit();
    applyPresetMonths(3);
    final pending = pendingPreselect;
    if (pending != null) {
      pendingPreselect = null;
      scopeType.value = pending.scopeType;
      selectScope(id: pending.scopeId, label: pending.label);
    }
    loadHistory();
    loadPickers();
  }

  Future<void> loadHistory() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final list = await _repository.listAuditPacks(limit: 100);
      packs.assignAll(list);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadPickers() async {
    isLoadingPickers.value = true;
    try {
      await Future.wait([
        _clientsRepository.listClients().then((list) {
          clients.assignAll(
            list.where((c) => c.status != 'archived').toList(growable: false),
          );
        }),
        _engagementsRepository.listTenantEngagements().then(
          engagements.assignAll,
        ),
        _silRepository.listHouses().then(houses.assignAll),
      ]);
    } on AppFailure catch (e) {
      if (!Get.testMode) {
        AppToast.error('Could not load records', e.message);
      }
    } catch (_) {
      // Pickers stay empty; generate will validate selection.
    } finally {
      isLoadingPickers.value = false;
    }
  }

  void setScopeType(AuditPackScopeType type) {
    if (scopeType.value == type) return;
    scopeType.value = type;
    selectedScopeId.value = null;
    selectedScopeLabel.value = null;
  }

  void selectScope({required String id, required String label}) {
    selectedScopeId.value = id;
    selectedScopeLabel.value = label;
  }

  void clearScope() {
    selectedScopeId.value = null;
    selectedScopeLabel.value = null;
  }

  void applyPresetMonths(int months) {
    final end = DateTime.now();
    final start = end.subtract(Duration(days: months * 30));
    dateRange.value = DateTimeRange(
      start: DateTime(start.year, start.month, start.day),
      end: DateTime(end.year, end.month, end.day),
    );
  }

  Future<void> pickCustomRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          dateRange.value ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 90)),
            end: now,
          ),
    );
    if (picked == null) return;
    dateRange.value = picked;
  }

  Future<void> generate() async {
    if (!canExport) {
      if (!Get.testMode) {
        AppToast.error(
          'Permission required',
          'You need quality.audit_packs.export to generate packs.',
        );
      }
      return;
    }
    final scopeId = selectedScopeId.value;
    final range = dateRange.value;
    if (scopeId == null || scopeId.isEmpty) {
      if (!Get.testMode) {
        AppToast.error(
          'Select a record',
          'Choose a participant, worker, or SIL house.',
        );
      }
      return;
    }
    if (range == null) {
      if (!Get.testMode) {
        AppToast.error('Select dates', 'Choose a date range for the pack.');
      }
      return;
    }

    isGenerating.value = true;
    try {
      final pack = await _repository.createAuditPack(
        scopeType: scopeType.value.apiValue,
        scopeId: scopeId,
        dateFrom: range.start,
        dateTo: range.end,
      );
      await loadHistory();
      if (pack.isReady) {
        await downloadPack(pack);
      } else if (pack.isFailed) {
        if (!Get.testMode) {
          AppToast.error(
            'Pack failed',
            pack.errorDetail ?? 'Evidence pack generation failed.',
          );
        }
      } else if (!Get.testMode) {
        AppToast.success(
          'Pack queued',
          'Refresh history when status is ready.',
        );
      }
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Generate failed', e.message);
    } catch (e) {
      if (!Get.testMode) AppToast.error('Generate failed', e.toString());
    } finally {
      isGenerating.value = false;
    }
  }

  Future<void> downloadPack(AuditPackOut pack) async {
    if (!pack.isReady) {
      if (!Get.testMode) {
        AppToast.error('Not ready', 'Only ready packs can be downloaded.');
      }
      return;
    }
    isDownloadingId.value = pack.id;
    try {
      final bytes = await _repository.downloadAuditPack(pack.id);
      final ok = await downloadQualityFile(
        bytes: bytes,
        filename: 'evidence-pack-${pack.scopeType}-${pack.id}.zip',
        kind: QualityDownloadKind.zip,
      );
      if (!Get.testMode) {
        if (ok) {
          AppToast.success('Downloaded', 'Evidence pack ZIP saved.');
        } else {
          AppToast.error('Download failed', 'Could not save ZIP file.');
        }
      }
    } on AppFailure catch (e) {
      if (!Get.testMode) AppToast.error('Download failed', e.message);
    } catch (e) {
      if (!Get.testMode) AppToast.error('Download failed', e.toString());
    } finally {
      isDownloadingId.value = null;
    }
  }
}
