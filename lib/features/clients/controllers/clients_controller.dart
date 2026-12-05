import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/constants/app_permissions.dart';
import '../../../app/data/models/document/document_models.dart';
import '../../../app/routes/app_navigator.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/routes/middlewares/auth_route_utils.dart';
import '../../../core/constants/australian_states.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/models/profile_photo_models.dart';
import '../../../shared/utils/client_search.dart';
import '../../../shared/utils/name_sort.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../documents/data/document_pipeline.dart';
import '../../jobs/controllers/jobs_controller.dart';
import '../../jobs/data/models/job_models.dart';
import '../../jobs/data/repositories/jobs_repository.dart';
import '../../rostering/domain/occurrence_draft.dart';
import '../../rostering/domain/roster_composer_args.dart';
import '../../visits/data/models/visit_models.dart';
import '../../visits/data/repositories/visits_repository.dart';
import '../data/models/client_models.dart';
import '../data/models/client_profile_models.dart';
import '../data/models/participant_file_models.dart';
import '../data/models/support_plan_models.dart';
import '../data/repositories/clients_repository.dart';
import '../utils/client_quick_facts.dart';
import '../utils/client_visit_windows.dart';
import '../utils/clinical_keys.dart';
import '../utils/onboarding_keys.dart';
import '../utils/site_geocode_apply.dart';
import '../utils/support_plan_keys.dart';
import '../widgets/contact_form_host.dart';
import '../widgets/site_form_host.dart';
import 'participant_file_controller.dart';
import 'requirement_draft.dart';
import 'support_plan_controller.dart';

class ClientsController extends GetxController
    implements SiteFormHost, ContactFormHost {
  ClientsController({
    required ClientsRepository repository,
    required SessionService session,
    DocumentPipeline? documentPipeline,
    VisitsRepository? visitsRepository,
    JobsRepository? jobsRepository,
  }) : _repository = repository,
       _session = session,
       _pipeline = documentPipeline,
       _visits = visitsRepository,
       _jobs = jobsRepository;

  final ClientsRepository _repository;
  final SessionService _session;
  final DocumentPipeline? _pipeline;
  final VisitsRepository? _visits;
  final JobsRepository? _jobs;

  final items = <ClientOut>[].obs;

  /// When false (default), hide clients still mid-wizard (D19).
  final showIncompleteOnboarding = false.obs;

  /// Manage-only: include archived clients in the list fetch.
  final showArchived = false.obs;

  /// Name / email / phone filter for the directory list.
  final listSearchQuery = ''.obs;
  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final profileSaveProgress = RxnString();

  // Create / edit form
  final clientFormKey = GlobalKey<FormState>();
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  final status = 'active'.obs;
  ClientOut? editing;

  // Profile photo (create / edit form)
  final formPhoto = Rxn<ProfilePhotoOut>();
  final formLocalPhotoBytes = Rxn<List<int>>();
  final formPendingPhoto = Rxn<PickedProfilePhoto>();
  final isFormPhotoLoading = false.obs;
  final formPhotoCleared = false.obs;

  // Profile photo (detail page, read-only)
  final detailPhoto = Rxn<ProfilePhotoOut>();
  final isDetailPhotoLoading = false.obs;
  final photosByClient = <String, ProfilePhotoOut>{}.obs;

  /// Soft list re-enter TTL. GoRouter rebuilds the tab builder on browser
  /// focus/visibility as well as real tab switches — keep this long enough
  /// that alt-tab / switching Chrome windows does not refetch.
  static const softLoadTtl = Duration(seconds: 45);

  /// Coalesce stacked post-frame [onScreenReenter] callbacks from one focus.
  static const softReenterDebounce = Duration(milliseconds: 400);
  Future<void>? _loadInFlight;
  DateTime? _lastLoadedAt;
  DateTime? _lastSoftReenterAt;

  /// Avoid re-fetching avatars we already tried (incl. failures → null).
  final _photoFetchAttempted = <String>{};
  final _photoFetchInFlight = <String>{};

  // Client types / dynamic requirements
  final clientTypes = <ClientTypeOut>[].obs;
  final selectedClientTypeId = RxnString();
  final isLoadingTypes = false.obs;
  final isLoadingRequirements = false.obs;
  final requirementDrafts = <RequirementDraft>[].obs;

  // Detail
  final selected = Rxn<ClientOut>();
  final sites = <ClientSiteOut>[].obs;
  /// Extra geofence stops keyed by site id (B5 multi-stop).
  final siteStopsBySiteId = <String, List<ClientSiteStopOut>>{}.obs;
  final contacts = <ClientContactOut>[].obs;
  final lastInvite = Rxn<ClientInviteCreateResponse>();
  final invites = <ClientInviteOut>[].obs;
  final tabIndex = 0.obs;
  final upcomingVisits = <VisitOut>[].obs;
  final pastVisits = <VisitOut>[].obs;
  final isLoadingVisits = false.obs;
  final visitsError = RxnString();
  final visitsTruncated = false.obs;
  final profileFacts = <ClientProfileFactOut>[].obs;
  final standingJob = Rxn<JobOut>();
  final isLoadingStandingJob = false.obs;
  final supportPlan = Rxn<SupportPlanDto>();
  final isLoadingSupportPlan = false.obs;

  /// FE-4.4 — digest rows (review overdue / expiring) for the selected client.
  final documentExpiryItems = <DocumentExpiryDigestItem>[].obs;

  /// A8-X1 — per-client form defaults (visit form resolver input).
  final formDefaults = <ClientFormDefaultOut>[].obs;
  final formDefaultsCatalog = <FormTemplateSummary>[].obs;
  final formDefaultsSelectedIds = <String>[].obs;
  final formDefaultsLoading = false.obs;
  final formDefaultsSaving = false.obs;
  final formDefaultsError = RxnString();

  String? get ndisNumber =>
      ndisFromFacts(profileFacts) ?? ndisFromDrafts(requirementDrafts);

  bool get isPatientType {
    final typeId = selectedClientTypeId.value ?? selected.value?.clientTypeId;
    for (final type in clientTypes) {
      if (type.id == typeId) {
        return isPatientClientType(typeName: type.name, typeCode: type.code);
      }
    }
    return isPatientClientType(typeName: quickFacts?.clientTypeName);
  }

  /// Hide Type when only one type exists (typical NDIS Patient) or every
  /// type is Patient. Show the picker only when a non-Patient type exists.
  bool get showClientTypePicker {
    if (clientTypes.length <= 1) return false;
    return clientTypes.any(
      (t) => !isPatientClientType(typeName: t.name, typeCode: t.code),
    );
  }

  bool get showNdisCapturePrompt =>
      isPatientType && (ndisNumber == null || ndisNumber!.trim().isEmpty);

  ClientQuickFacts? get quickFacts {
    final c = selected.value;
    if (c == null) return null;
    final typeName = clientTypes
        .where((t) => t.id == (selectedClientTypeId.value ?? c.clientTypeId))
        .map((t) => t.name)
        .cast<String?>()
        .firstWhere((_) => true, orElse: () => null);
    return buildQuickFacts(
      client: c,
      ndisNumber: ndisNumber,
      clientTypeName: typeName,
    );
  }

  // Site form
  final siteNameCtrl = TextEditingController();
  final siteAddressCtrl = TextEditingController();
  final siteCityCtrl = TextEditingController();
  final siteStateCtrl = TextEditingController();
  final siteCountryCtrl = TextEditingController();
  final sitePostalCtrl = TextEditingController();
  final siteAccessNotesCtrl = TextEditingController();

  /// Held after geocode / edit hydrate; not shown on the site form.
  final siteLatCtrl = TextEditingController();
  final siteLngCtrl = TextEditingController();
  final siteIsPrimary = false.obs;
  final isGeocoding = false.obs;
  final geocodeHint = RxnString();

  /// Formatted address from last successful lookup (pending or confirmed).
  final geocodeFormattedAddress = RxnString();

  /// True after user confirms the geocode result (or edit hydrate with coords).
  final addressConfirmed = false.obs;

  /// Observable country/state for dropdowns (defaults AU / NSW).
  final siteCountry = 'AU'.obs;
  final siteState = kDefaultAustralianState.obs;
  ClientSiteOut? editingSite;

  // Contact form
  final contactNameCtrl = TextEditingController();
  final contactEmailCtrl = TextEditingController();
  final contactPhoneCtrl = TextEditingController();
  final contactRelationshipOtherCtrl = TextEditingController();

  /// Preset key (kinship / legal role) or `_other` for free-text.
  final contactRelationshipPreset = RxnString();
  final contactIsPrimary = false.obs;
  final contactIsEmergency = false.obs;

  /// Kept for API; UI toggle removed (D15). Defaults false on create.
  final contactNotify = false.obs;
  ClientContactOut? editingContact;

  // Overview draft fields (dedicated — not AppBar Edit nameCtrl).
  final overviewNameCtrl = TextEditingController();
  final overviewEmailCtrl = TextEditingController();
  final overviewPhoneCtrl = TextEditingController();
  final overviewNdisCtrl = TextEditingController();
  final overviewStatus = 'active'.obs;
  final overviewDob = Rxn<DateTime>();
  final overviewClientTypeId = RxnString();
  final overviewEditing = false.obs;

  /// Client id last written into Overview text controllers via [hydrateOverviewDrafts].
  String? _overviewHydratedForId;

  static const overviewOwnedRequirementKeys = {'dob', 'ndis'};

  static bool isOverviewOwnedRequirement(String key) =>
      overviewOwnedRequirementKeys.contains(key);

  static bool isCarePlanOwnedFundingRequirement(String key) =>
      OnboardingKeys.carePlanOwnedFundingKeys.contains(key);

  static bool isCarePlanOwnedClinicalRequirement(String key) =>
      ClinicalKeys.carePlanOwnedClinicalKeys.contains(key);

  /// Clients for the list UI — incomplete onboarding excluded unless toggled;
  /// optional name/email/phone search via [listSearchQuery].
  List<ClientOut> get visibleItems {
    var list = items.toList();
    if (!showIncompleteOnboarding.value) {
      list = list.where((c) => !isOnboardingIncomplete(c)).toList();
    }
    final q = listSearchQuery.value.trim();
    if (q.isEmpty) return list;
    final ranked = searchClients(
      candidates: [for (final c in list) ClientSearchCandidate.fromClient(c)],
      query: q,
      limit: list.isEmpty ? 20 : list.length,
    );
    final byId = {for (final c in list) c.id: c};
    return [
      for (final row in ranked.items)
        if (byId.containsKey(row.id)) byId[row.id]!,
    ];
  }

  static bool isOnboardingIncomplete(ClientOut client) =>
      client.metadata['onboarding_incomplete'] == true;

  bool get canManage => _session.hasPermission(AppPermissions.clientsManage);
  bool get canRead => _session.hasPermission(AppPermissions.clientsRead);
  bool get canReadTypes =>
      _session.hasPermission(AppPermissions.clientsTypesRead) || canManage;
  bool get canManageProfile =>
      _session.hasPermission(AppPermissions.clientsProfileManage) || canManage;
  bool get canUploadDocs =>
      _session.hasPermission(AppPermissions.documentsUpload) ||
      _session.hasPermission(AppPermissions.clientsDocsManage);
  bool get canViewVisits =>
      _session.hasPermission(AppPermissions.visitsRead) ||
      _session.hasPermission(AppPermissions.visitsManage) ||
      _session.hasPermission(AppPermissions.jobsManage);
  bool get canManageSupport =>
      _session.hasPermission(AppPermissions.jobsManage) ||
      _session.hasPermission(AppPermissions.shiftsManage);
  bool get hasOngoing => standingJob.value != null;

  @override
  void onInit() {
    super.onInit();
    ever<int>(tabIndex, (i) {
      if (i == tabCarePlan) ensureCarePlanController();
      if (i == tabAgreements || i == tabRiskAssessments) {
        ensureParticipantFileController();
      }
    });
    // Hydrate detail from route id/args before list load so a fresh
    // ClientsBinding after onboarding never lands on "Client not found."
    // Set isLoading immediately when route implies a client so the first
    // frame shows a spinner, not the empty "Client not found." state.
    if (_routeImpliesClientDetail()) {
      isLoading.value = true;
    }
    Future.microtask(() async {
      await ensureDetailHydratedFromRoute();
      await load();
    });
  }

  /// Tier-2 shell re-enter: soft list refresh only on the directory tab.
  ///
  /// GoRouter rebuilds shell tabs under pushed siblings (onboarding, detail,
  /// visit detail, …) and again when the browser window regains focus.
  /// A broad `/staff/clients/*` match used to treat those as list re-enter →
  /// [load] stampedes. Soft reload is TTL + debounce gated.
  void onScreenReenter() {
    final path = locationPath(AppNavigator.currentLocation);

    // Directory tab only: soft list refresh + clear abandoned create drafts.
    if (isClientsListSurface(path)) {
      errorMessage.value = null;
      nameCtrl.clear();
      emailCtrl.clear();
      phoneCtrl.clear();
      notesCtrl.clear();
      _resetFormPhoto();

      final now = DateTime.now();
      if (_lastSoftReenterAt != null &&
          now.difference(_lastSoftReenterAt!) < softReenterDebounce) {
        return;
      }
      _lastSoftReenterAt = now;
      // ignore: discarded_futures
      load(soft: true);
      return;
    }

    // Detail/form still share this controller — hydrate only, no list reload.
    if (_isClientsSharedSurface(path)) {
      if (_routeImpliesClientDetail() || routeParam('id') != null) {
        // ignore: discarded_futures
        ensureDetailHydratedFromRoute();
      }
    }
  }

  /// True only for the clients directory (`/staff/clients`), not onboarding /
  /// detail / form / site / contact / support-plan, etc.
  @visibleForTesting
  static bool isClientsListSurface(String path) {
    final p = locationPath(path);
    if (p.length > 1 && p.endsWith('/')) {
      return p.substring(0, p.length - 1) == AppRoutes.staffClients;
    }
    return p == AppRoutes.staffClients;
  }

  static bool _isClientsSharedSurface(String path) {
    final p = locationPath(path);
    return p == AppRoutes.staffClientDetail ||
        p == AppRoutes.staffClientForm ||
        p == AppRoutes.staffClientSiteForm ||
        p == AppRoutes.staffClientContactForm;
  }

  bool _routeImpliesClientDetail() {
    if (selected.value != null) return false;
    if (routeArguments() is ClientOut) return true;
    final id = routeParam('id');
    return id != null && id.isNotEmpty;
  }

  @override
  void onClose() {
    releaseCarePlanController();
    releaseParticipantFileController();
    _disposeRequirementDrafts();
    nameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    notesCtrl.dispose();
    siteNameCtrl.dispose();
    siteAddressCtrl.dispose();
    siteCityCtrl.dispose();
    siteStateCtrl.dispose();
    siteCountryCtrl.dispose();
    sitePostalCtrl.dispose();
    siteAccessNotesCtrl.dispose();
    siteLatCtrl.dispose();
    siteLngCtrl.dispose();
    contactNameCtrl.dispose();
    contactEmailCtrl.dispose();
    contactPhoneCtrl.dispose();
    contactRelationshipOtherCtrl.dispose();
    overviewNameCtrl.dispose();
    overviewEmailCtrl.dispose();
    overviewPhoneCtrl.dispose();
    overviewNdisCtrl.dispose();
    super.onClose();
  }

  /// Reloads the clients directory.
  ///
  /// [soft] (shell re-enter): coalesce in-flight calls, skip if freshly loaded,
  /// and keep the avatar cache (fetch only missing ids). Hard loads still prune
  /// stale ids rather than wiping the cache (avoids avatar stampedes).
  Future<void> load({bool soft = false}) {
    if (!canRead) {
      errorMessage.value = 'Missing clients.read permission.';
      return Future<void>.value();
    }
    if (_loadInFlight != null) return _loadInFlight!;
    if (soft &&
        _lastLoadedAt != null &&
        DateTime.now().difference(_lastLoadedAt!) < softLoadTtl) {
      return Future<void>.value();
    }

    late final Future<void> future;
    future = _loadBody().whenComplete(() {
      if (identical(_loadInFlight, future)) {
        _loadInFlight = null;
      }
    });
    _loadInFlight = future;
    return future;
  }

  Future<void> _loadBody() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      // Only pass include_archived from the clients list (never job/shift pickers).
      final includeArchived = showArchived.value && canManage;
      items.assignAll(
        includeArchived
            ? await _repository.listClients(includeArchived: true)
            : await _repository.listClients(),
      );
      final ids = items.map((c) => c.id).where((id) => id.isNotEmpty).toSet();
      photosByClient.removeWhere((id, _) => !ids.contains(id));
      _photoFetchAttempted.removeWhere((id) => !ids.contains(id));
      // ignore: discarded_futures
      _ensureListPhotosLoaded();
      _lastLoadedAt = DateTime.now();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> setShowArchived(bool value) async {
    if (!canManage) return;
    showArchived.value = value;
    await load();
  }

  Future<void> openCreate() async {
    if (!canManage) {
      AppToast.error(
        'Permission required',
        'You don’t have access to create clients.',
      );
      return;
    }
    selected.value = null;
    _overviewHydratedForId = null;
    editing = null;
    nameCtrl.clear();
    emailCtrl.clear();
    phoneCtrl.clear();
    notesCtrl.clear();
    status.value = 'active';
    errorMessage.value = null;
    profileSaveProgress.value = null;
    _resetFormPhoto();
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffClientOnboarding,
        query: {'step': '0'},
      ),
    );
  }

  Future<void> openResumeOnboarding(ClientOut c) async {
    if (!canManage) {
      AppToast.error(
        'Permission required',
        'You don’t have access to edit clients.',
      );
      return;
    }
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffClientOnboarding,
        query: {'id': c.id, 'step': '0'},
      ),
      extra: c,
    );
  }

  Future<void> openEdit(ClientOut client) async {
    editing = client;
    // I5: prefer dirty Overview drafts when editing the selected client
    if (selected.value?.id == client.id && isOverviewDirty) {
      syncFormDraftsFromOverview();
    } else {
      nameCtrl.text = client.fullName;
      emailCtrl.text = client.email ?? '';
      phoneCtrl.text = client.phone ?? '';
      status.value = client.status;
    }
    notesCtrl.text = client.serviceAgreementNotes ?? '';
    errorMessage.value = null;
    profileSaveProgress.value = null;
    _resetFormPhoto();
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffClientForm,
        query: {'id': client.id},
      ),
      extra: client,
    );
    await loadFormProfilePhoto(client.id);
  }

  /// Copies Overview identity drafts into AppBar Edit form controllers (I5).
  void syncFormDraftsFromOverview() {
    nameCtrl.text = overviewNameCtrl.text;
    emailCtrl.text = overviewEmailCtrl.text;
    phoneCtrl.text = overviewPhoneCtrl.text;
    status.value = overviewStatus.value;
  }

  /// Copies AppBar Edit form controllers into Overview drafts (I5).
  void syncOverviewDraftsFromForm() {
    overviewNameCtrl.text = nameCtrl.text;
    overviewEmailCtrl.text = emailCtrl.text;
    overviewPhoneCtrl.text = phoneCtrl.text;
    overviewStatus.value = status.value;
  }

  void _resetFormPhoto() {
    formPhoto.value = null;
    formLocalPhotoBytes.value = null;
    formPendingPhoto.value = null;
    formPhotoCleared.value = false;
    isFormPhotoLoading.value = false;
  }

  Future<void> loadFormProfilePhoto(String clientId) async {
    isFormPhotoLoading.value = true;
    try {
      final photo = await _repository.getClientProfilePhoto(clientId);
      formPhoto.value = photo;
      formLocalPhotoBytes.value = null;
      formPendingPhoto.value = null;
      formPhotoCleared.value = false;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (_) {
    } finally {
      isFormPhotoLoading.value = false;
    }
  }

  Future<void> _ensureListPhotosLoaded() async {
    if (!canRead) return;
    final ids = items.map((c) => c.id).where((id) => id.isNotEmpty).toSet();
    final pending =
        ids
            .where(
              (id) =>
                  !photosByClient.containsKey(id) &&
                  !_photoFetchAttempted.contains(id) &&
                  !_photoFetchInFlight.contains(id),
            )
            .toList();
    if (pending.isEmpty) return;
    _photoFetchInFlight.addAll(pending);
    try {
      final results = await Future.wait(
        pending.map((id) async {
          try {
            return MapEntry(id, await _repository.getClientProfilePhoto(id));
          } on AppFailure {
            return MapEntry(id, null);
          } catch (_) {
            return MapEntry(id, null);
          }
        }),
      );
      for (final entry in results) {
        _photoFetchAttempted.add(entry.key);
        final photo = entry.value;
        if (photo != null) {
          photosByClient[entry.key] = photo;
        }
      }
    } finally {
      _photoFetchInFlight.removeAll(pending);
    }
  }

  Future<void> openExistingRequirementDocument(RequirementDraft draft) async {
    final id = draft.existingDocumentId.value;
    if (id == null) return;
    await openClientDocument(id);
  }

  /// Opens / downloads a client document by id (Profile & docs rows).
  Future<void> openClientDocument(String documentId) async {
    final id = documentId.trim();
    if (id.isEmpty || _pipeline == null) return;
    try {
      await _pipeline!.openDocument(id);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    }
  }

  void onFormPhotoPicked(PickedProfilePhoto picked) {
    formPendingPhoto.value = picked;
    formLocalPhotoBytes.value = picked.bytes;
    formPhotoCleared.value = false;
  }

  void clearFormPhoto() {
    formPendingPhoto.value = null;
    formLocalPhotoBytes.value = null;
    formPhotoCleared.value = true;
    if (editing == null) {
      formPhoto.value = null;
    }
  }

  Future<void> _persistFormPhoto(String clientId) async {
    final pending = formPendingPhoto.value;
    if (pending != null) {
      profileSaveProgress.value = 'Uploading profile photo…';
      final docId = await _uploadClientFiles(
        clientId: clientId,
        category: 'client_photo',
        files: [
          PickedClientFile(
            name: pending.name,
            contentType: pending.contentType,
            bytes: pending.bytes,
          ),
        ],
      );
      if (docId == null) {
        throw const AppFailure(
          code: 'unknown',
          message: 'Profile photo upload failed.',
          presentation: AppFailurePresentation.inline,
        );
      }
      formPhoto.value = await _repository.setClientProfilePhoto(
        clientId,
        docId,
      );
      formPendingPhoto.value = null;
      formPhotoCleared.value = false;
      return;
    }

    if (formPhotoCleared.value && editing != null) {
      formPhoto.value = await _repository.clearClientProfilePhoto(clientId);
      formPhotoCleared.value = false;
    }
  }

  Future<void> loadClientTypes() async {
    if (!canReadTypes) return;
    isLoadingTypes.value = true;
    try {
      final types = await _repository.listClientTypes();
      clientTypes.assignAll(
        sortedByName(types.where((t) => t.isActive), (t) => t.name),
      );
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoadingTypes.value = false;
    }
  }

  Future<void> onClientTypeChanged(String? typeId) async {
    if (typeId == null || typeId.isEmpty) {
      selectedClientTypeId.value = null;
      _disposeRequirementDrafts();
      requirementDrafts.clear();
      return;
    }
    if (selectedClientTypeId.value == typeId && requirementDrafts.isNotEmpty) {
      return;
    }
    selectedClientTypeId.value = typeId;
    await _loadRequirementsForType(typeId);
  }

  Future<void> _loadRequirementsForType(String typeId) async {
    isLoadingRequirements.value = true;
    errorMessage.value = null;
    try {
      final reqs = await _repository.listTypeRequirements(typeId);
      _disposeRequirementDrafts();
      final drafts =
          reqs
              .where(
                (r) =>
                    !isOverviewOwnedRequirement(r.requirementKey) &&
                    !isCarePlanOwnedFundingRequirement(r.requirementKey) &&
                    !isCarePlanOwnedClinicalRequirement(r.requirementKey),
              )
              .map(RequirementDraft.new)
              .toList();
      requirementDrafts.assignAll(drafts);
      for (final draft in drafts) {
        if (draft.requirement.isLegal &&
            draft.requirement.legalDocKey != null) {
          _loadLegalDoc(draft);
        }
      }
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      _disposeRequirementDrafts();
      requirementDrafts.clear();
    } catch (e) {
      errorMessage.value = e.toString();
      _disposeRequirementDrafts();
      requirementDrafts.clear();
    } finally {
      isLoadingRequirements.value = false;
    }
  }

  Future<void> _prefillFromProfile(String clientId) async {
    if (!canManageProfile && !canRead) return;
    try {
      final bundle = await _repository.getClientProfile(clientId);
      profileFacts.assignAll(bundle.facts);
      if (bundle.requirements.isNotEmpty && requirementDrafts.isEmpty) {
        _disposeRequirementDrafts();
        requirementDrafts.assignAll(
          bundle.requirements
              .where(
                (r) =>
                    !isOverviewOwnedRequirement(r.requirementKey) &&
                    !isCarePlanOwnedFundingRequirement(r.requirementKey) &&
                    !isCarePlanOwnedClinicalRequirement(r.requirementKey),
              )
              .map(RequirementDraft.new)
              .toList(),
        );
      }
      if (bundle.clientType != null) {
        selectedClientTypeId.value = bundle.clientType!.id;
      }
      final factByKey = {for (final f in bundle.facts) f.requirementKey: f};
      final formByKey = {
        for (final f in bundle.formSubmissions) f.requirementKey: f,
      };
      final legalByKey = {
        for (final f in bundle.legalAcceptances) f.requirementKey: f,
      };
      for (final draft in requirementDrafts) {
        final key = draft.requirement.requirementKey;
        final fact = factByKey[key];
        if (fact != null) draft.applyFact(fact);
        final form = formByKey[key];
        if (form != null) draft.applyForm(form);
        final legal = legalByKey[key];
        if (legal != null) draft.applyLegal(legal);
        if (draft.requirement.isLegal &&
            draft.requirement.legalDocKey != null &&
            draft.legalDoc.value == null) {
          _loadLegalDoc(draft);
        }
      }
      // Prefill DOB from core client if requirement empty.
      for (final draft in requirementDrafts) {
        if (draft.requirement.requirementKey != 'dob') continue;
        final coreDob = selected.value?.dob ?? editing?.dob;
        if (draft.dateValue.value == null && coreDob != null) {
          draft.dateValue.value = DateTime.tryParse(coreDob);
        }
        break;
      }
    } on AppFailure catch (e) {
      // Soft: edit still works with core fields.
      errorMessage.value ??= e.message;
    } catch (_) {}
  }

  Future<void> _loadLegalDoc(RequirementDraft draft) async {
    final key = draft.requirement.legalDocKey;
    if (key == null || key.isEmpty) return;
    draft.legalLoading.value = true;
    try {
      draft.legalDoc.value = await _repository.getLegalDocumentCurrent(key);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      draft.legalLoading.value = false;
    }
  }

  Future<void> pickFilesForRequirement(RequirementDraft draft) async {
    final accept = draft.requirement.acceptMimeTypes;
    final extensions = _extensionsFromAccept(accept);
    final allowMultiple = draft.requirement.maxFiles > 1;
    final remaining = draft.requirement.maxFiles - draft.localFiles.length;
    if (remaining <= 0) {
      errorMessage.value =
          'Maximum ${draft.requirement.maxFiles} file(s) for this field.';
      return;
    }

    final picked = <PickedClientFile>[];
    if (_acceptIsImagesOnly(accept, extensions)) {
      final galleryFiles = await _pickImagesFromGallery(
        allowMultiple: allowMultiple && remaining > 1,
        maxCount: remaining,
      );
      picked.addAll(galleryFiles);
    } else {
      final result = await FilePicker.platform.pickFiles(
        withData: true,
        allowMultiple: allowMultiple && remaining > 1,
        type: extensions.isEmpty ? FileType.any : FileType.custom,
        allowedExtensions: extensions.isEmpty ? null : extensions,
      );
      if (result == null || result.files.isEmpty) return;

      for (final file in result.files) {
        final bytes = file.bytes;
        if (bytes == null || bytes.isEmpty) continue;
        picked.add(
          PickedClientFile(
            name: file.name,
            contentType: _guessContentType(file.extension, file.name),
            bytes: bytes,
          ),
        );
        if (draft.localFiles.length + picked.length >=
            draft.requirement.maxFiles) {
          break;
        }
      }
    }
    if (picked.isEmpty) {
      errorMessage.value = 'Could not read file bytes.';
      return;
    }
    draft.localFiles.addAll(picked);
    if (draft.requirement.isLegal && picked.isNotEmpty) {
      draft.method.value = 'uploaded_scan';
    }
  }

  static bool _acceptIsImagesOnly(
    List<String> accept,
    List<String> extensions,
  ) {
    const imageExts = {'png', 'jpg', 'jpeg', 'webp', 'heic', 'heif', 'gif'};
    if (accept.isNotEmpty) {
      final lower = accept.map((e) => e.toLowerCase()).toList();
      final hasNonImage = lower.any(
        (m) =>
            m.contains('pdf') ||
            m.contains('msword') ||
            m.contains('officedocument') ||
            m.contains('application/'),
      );
      if (hasNonImage) return false;
      return lower.every(
        (m) =>
            m.startsWith('image/') ||
            m == 'image/*' ||
            imageExts.any((e) => m.contains(e)),
      );
    }
    return extensions.isNotEmpty &&
        extensions.every((e) => imageExts.contains(e.toLowerCase()));
  }

  Future<List<PickedClientFile>> _pickImagesFromGallery({
    required bool allowMultiple,
    required int maxCount,
  }) async {
    final picker = ImagePicker();
    final out = <PickedClientFile>[];
    if (allowMultiple && maxCount > 1) {
      final files = await picker.pickMultiImage(
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 88,
      );
      for (final file in files.take(maxCount)) {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        final name = file.name.trim().isEmpty ? 'image.jpg' : file.name;
        out.add(
          PickedClientFile(
            name: name,
            contentType: _guessContentType(null, name),
            bytes: bytes,
          ),
        );
      }
      return out;
    }
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 88,
    );
    if (file == null) return out;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return out;
    final name = file.name.trim().isEmpty ? 'image.jpg' : file.name;
    out.add(
      PickedClientFile(
        name: name,
        contentType: _guessContentType(null, name),
        bytes: bytes,
      ),
    );
    return out;
  }

  void removePickedFile(RequirementDraft draft, int index) {
    if (index < 0 || index >= draft.localFiles.length) return;
    draft.localFiles.removeAt(index);
  }

  Future<void> pickDateForRequirement(RequirementDraft draft) async {
    final now = DateTime.now();
    final initial = draft.dateValue.value ?? DateTime(now.year - 30);
    final picked = await showDatePicker(
      context: Get.context!,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null) {
      draft.dateValue.value = picked;
    }
  }

  Future<void> saveClient() async {
    final form = clientFormKey.currentState;
    if (form == null || !form.validate()) {
      errorMessage.value =
          'Please complete the required client details before saving.';
      return;
    }

    final name = nameCtrl.text.trim();
    final email = emailCtrl.text.trim();
    final phone = phoneCtrl.text.trim();
    if (name.isEmpty) {
      errorMessage.value = 'Full name is required.';
      return;
    }
    if (email.isEmpty && phone.isEmpty) {
      errorMessage.value = 'Provide an email and/or phone number.';
      return;
    }

    isSaving.value = true;
    errorMessage.value = null;
    profileSaveProgress.value = null;
    try {
      if (editing == null) {
        final patientTypeId = await _resolveDefaultPatientTypeId();
        final created = await _repository.createClient(
          ClientCreateRequest(
            fullName: name,
            status: status.value,
            email: email.isEmpty ? null : email,
            phone: phone.isEmpty ? null : phone,
            clientTypeId: patientTypeId,
          ),
        );
        if (formPendingPhoto.value != null) {
          try {
            await _persistFormPhoto(created.id);
          } on AppFailure catch (e) {
            Get.back();
            await load();
            openDetail(created, initialTab: ClientsController.tabOverview);
            AppToast.info(
              'Participant saved',
              'Profile photo failed: ${e.message}',
              duration: const Duration(seconds: 6),
            );
            return;
          }
        }
        Get.back();
        await load();
        openDetail(created, initialTab: ClientsController.tabDetails);
      } else {
        await _repository.patchClient(
          editing!.id,
          ClientUpdateRequest(
            fullName: name,
            status: status.value,
            email: email,
            phone: phone,
            serviceAgreementNotes: notesCtrl.text.trim(),
          ),
        );
        if (formPendingPhoto.value != null || formPhotoCleared.value) {
          await _persistFormPhoto(editing!.id);
        }
        // I5: keep Overview drafts aligned with AppBar Edit after save
        syncOverviewDraftsFromForm();
        Get.back();
        await load();
        if (selected.value?.id == editing!.id) {
          await openDetailById(editing!.id);
        }
      }
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isSaving.value = false;
      profileSaveProgress.value = null;
    }
  }

  Future<String?> _resolveDefaultPatientTypeId() async {
    if (!canReadTypes) return null;
    if (clientTypes.isEmpty) {
      await loadClientTypes();
    }
    for (final type in clientTypes) {
      final code = type.code.trim().toLowerCase();
      final name = type.name.trim().toLowerCase();
      if (code == 'patient' || name == 'patient') {
        selectedClientTypeId.value = type.id;
        return type.id;
      }
    }
    return null;
  }

  /// Reloads type + profile drafts from the server, dropping unsaved edits.
  Future<void> discardProfileDrafts() async {
    errorMessage.value = null;
    await loadTypeTabForSelected();
  }

  /// Reloads Overview identity drafts from the current client + profile facts.
  void hydrateOverviewDrafts() {
    final client = selected.value;
    if (client == null) return;
    overviewNameCtrl.text = client.fullName;
    overviewEmailCtrl.text = client.email ?? '';
    overviewPhoneCtrl.text = client.phone ?? '';
    overviewStatus.value = client.status;
    final rawDob = client.dob?.trim();
    overviewDob.value =
        rawDob == null || rawDob.isEmpty ? null : DateTime.tryParse(rawDob);
    overviewClientTypeId.value =
        client.clientTypeId ?? selectedClientTypeId.value;
    overviewNdisCtrl.text = ndisFromFacts(profileFacts) ?? '';
    _overviewHydratedForId = client.id;
  }

  /// True when Overview draft fields differ from persisted client + profile facts.
  bool get isOverviewDirty {
    final client = selected.value;
    if (client == null) return false;
    if (overviewNameCtrl.text.trim() != client.fullName) return true;
    if (overviewEmailCtrl.text.trim() != (client.email ?? '')) return true;
    if (overviewPhoneCtrl.text.trim() != (client.phone ?? '')) return true;
    if (overviewStatus.value != client.status) return true;
    final rawDob = client.dob?.trim();
    final savedDob =
        rawDob == null || rawDob.isEmpty ? null : DateTime.tryParse(rawDob);
    if (!_sameCalendarDate(overviewDob.value, savedDob)) return true;
    final savedTypeId = client.clientTypeId ?? selectedClientTypeId.value;
    if (overviewClientTypeId.value != savedTypeId) return true;
    if (overviewNdisCtrl.text.trim() != (ndisFromFacts(profileFacts) ?? '')) {
      return true;
    }
    return false;
  }

  static bool _sameCalendarDate(DateTime? a, DateTime? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Drops unsaved Overview edits.
  Future<void> discardOverviewDrafts() async {
    errorMessage.value = null;
    overviewEditing.value = false;
    hydrateOverviewDrafts();
  }

  Future<void> pickOverviewDob(BuildContext context) async {
    final now = DateTime.now();
    final initial = overviewDob.value ?? DateTime(now.year - 30);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null) {
      overviewDob.value = picked;
    }
  }

  void onOverviewClientTypeChanged(String? typeId) {
    overviewClientTypeId.value = typeId;
  }

  /// Saves Overview identity fields (CR1 — never saveClient / saveClientTypeProfile).
  /// Email/phone/DOB: blank fields keep the persisted value (I2/I3 — not wipeable).
  Future<void> saveOverviewProfile() async {
    final client = selected.value;
    if (client == null) return;

    final name = overviewNameCtrl.text.trim();
    var email = overviewEmailCtrl.text.trim();
    var phone = overviewPhoneCtrl.text.trim();
    if (name.isEmpty) {
      errorMessage.value = 'Full name is required.';
      return;
    }
    // I2: empty field keeps existing — restore into drafts so UI matches persist
    if (email.isEmpty) {
      email = client.email?.trim() ?? '';
      overviewEmailCtrl.text = email;
    }
    if (phone.isEmpty) {
      phone = client.phone?.trim() ?? '';
      overviewPhoneCtrl.text = phone;
    }
    if (email.isEmpty && phone.isEmpty) {
      errorMessage.value = 'Provide an email and/or phone number.';
      return;
    }
    // I3: DOB not wipeable — null overviewDob keeps client.dob
    final dob =
        overviewDob.value != null
            ? RequirementDraft.formatDate(overviewDob.value!)
            : client.dob;

    isSaving.value = true;
    errorMessage.value = null;
    profileSaveProgress.value = null;
    try {
      final typeId = overviewClientTypeId.value;
      final patched = await _repository.patchClient(
        client.id,
        ClientUpdateRequest(
          fullName: name,
          status: overviewStatus.value,
          email: email.isEmpty ? null : email,
          phone: phone.isEmpty ? null : phone,
          clientTypeId: typeId,
          dob: dob,
        ),
      );
      selected.value = patched;

      final ndis = overviewNdisCtrl.text.trim();
      final existingNdis = ndisFromFacts(profileFacts) ?? '';
      if (ndis != existingNdis) {
        if (ndis.isNotEmpty) {
          await _repository.upsertProfileFact(
            client.id,
            OnboardingKeys.ndis,
            ProfileFactUpsert(valueJson: ndis),
          );
        } else if (existingNdis.isNotEmpty) {
          await _repository.upsertProfileFact(
            client.id,
            OnboardingKeys.ndis,
            const ProfileFactUpsert(clearValue: true),
          );
        }
      }

      final refreshed = await _repository.getClient(client.id);
      selected.value = refreshed;
      if (canManageProfile || canRead) {
        try {
          final bundle = await _repository.getClientProfile(client.id);
          profileFacts.assignAll(bundle.facts);
        } on AppFailure catch (e) {
          errorMessage.value ??= e.message;
        }
      }

      final typeChanged = typeId != null && typeId != client.clientTypeId;
      if (typeChanged) {
        selectedClientTypeId.value = typeId;
        await loadTypeTabForSelected();
      }

      hydrateOverviewDrafts();
      syncFormDraftsFromOverview();
      overviewEditing.value = false;
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isSaving.value = false;
      profileSaveProgress.value = null;
    }
  }

  /// Saves client type + profile requirements from the Types tab.
  Future<void> saveClientTypeProfile() async {
    final client = selected.value;
    if (client == null) return;

    for (final draft in requirementDrafts) {
      if (!draft.requirement.isRequired) continue;
      if (draft.hasAnyContent) continue;
      errorMessage.value = '${draft.requirement.label} is required.';
      return;
    }

    isSaving.value = true;
    errorMessage.value = null;
    profileSaveProgress.value = null;
    try {
      final typeId = selectedClientTypeId.value;
      await _repository.patchClient(
        client.id,
        ClientUpdateRequest(clientTypeId: typeId),
      );
      final profileErrors =
          typeId == null || typeId.isEmpty
              ? <String>[]
              : await _saveDynamicAnswers(client.id);
      await openDetailById(client.id);
      tabIndex.value = tabDetails;
      if (profileErrors.isNotEmpty) {
        AppToast.info(
          'Saved with warnings',
          profileErrors.take(3).join('\n'),
          duration: const Duration(seconds: 6),
        );
      } else {
        AppToast.success(
          'Saved',
          'Participant type and profile updated. Create an invite next.',
        );
      }
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isSaving.value = false;
      profileSaveProgress.value = null;
    }
  }

  Future<List<String>> _saveDynamicAnswers(String clientId) async {
    final drafts =
        requirementDrafts.where((draft) {
          if (isOverviewOwnedRequirement(draft.requirement.requirementKey) ||
              isCarePlanOwnedFundingRequirement(
                draft.requirement.requirementKey,
              ) ||
              isCarePlanOwnedClinicalRequirement(
                draft.requirement.requirementKey,
              )) {
            return false;
          }
          return draft.hasAnyContent;
        }).toList();

    final total = drafts.length;
    if (total == 0) return const [];

    var done = 0;
    profileSaveProgress.value = 'Saving profile (0/$total)…';

    final results = await Future.wait(
      drafts.map((draft) async {
        try {
          await _saveOneRequirement(clientId, draft);
          done++;
          profileSaveProgress.value =
              'Saving profile ($done/$total): ${draft.requirement.label}';
          return null;
        } on AppFailure catch (e) {
          done++;
          profileSaveProgress.value =
              'Saving profile ($done/$total): ${draft.requirement.label}';
          return '${draft.requirement.label}: ${e.message}';
        } catch (e) {
          done++;
          profileSaveProgress.value =
              'Saving profile ($done/$total): ${draft.requirement.label}';
          return '${draft.requirement.label}: $e';
        }
      }),
    );
    return results.whereType<String>().toList(growable: false);
  }

  Future<void> _saveOneRequirement(
    String clientId,
    RequirementDraft draft,
  ) async {
    final req = draft.requirement;

    if (req.isForm) {
      final payload = draft.formPayload;
      if (payload == null) return;
      await _repository.submitClientForm(
        clientId,
        req.requirementKey,
        ClientFormSubmitRequest(status: 'submitted', payloadJson: payload),
      );
      return;
    }

    if (req.isLegal) {
      if (!draft.legalAccepted.value) return;
      final name = draft.participantNameCtrl.text.trim();
      if (name.isEmpty) {
        throw const AppFailure(
          code: 'attestation_required',
          message: 'Consent requires participant name and method.',
          presentation: AppFailurePresentation.inline,
        );
      }
      final doc = draft.legalDoc.value;
      if (doc == null || doc.id.isEmpty) {
        throw const AppFailure(
          code: 'legal_version_unavailable',
          message: 'Legal document text is unavailable.',
          presentation: AppFailurePresentation.inline,
        );
      }
      final method = draft.method.value;
      final note = draft.noteCtrl.text.trim();
      String? scanDocId;
      if (method == 'uploaded_scan') {
        if (draft.localFiles.isNotEmpty) {
          scanDocId = await _uploadClientFiles(
            clientId: clientId,
            category: req.documentCategory ?? 'consent_scan',
            files: draft.localFiles,
          );
          if (scanDocId == null || scanDocId.isEmpty) {
            throw const AppFailure(
              code: 'scan_upload_failed',
              message: 'Could not upload the consent scan.',
              presentation: AppFailurePresentation.inline,
            );
          }
        } else {
          final existing = draft.existingDocumentId.value?.trim();
          if (existing == null || existing.isEmpty) {
            throw const AppFailure(
              code: 'scan_required',
              message: 'Upload a scanned consent document for this method.',
              presentation: AppFailurePresentation.inline,
            );
          }
          scanDocId = existing;
        }
      }
      await _repository.acceptClientLegal(
        clientId,
        req.requirementKey,
        ClientLegalAcceptRequest(
          eventType: 'consented',
          legalDocumentVersionId: doc.id,
          participantOrRepName: name,
          relationship: draft.relationshipCtrl.text.trim().nullIfEmpty,
          method: method,
          note: note.nullIfEmpty,
          documentId: scanDocId,
        ),
      );
      return;
    }

    String? uploadedDocId;
    if (draft.capturesDocument && draft.localFiles.isNotEmpty) {
      uploadedDocId = await _uploadClientFiles(
        clientId: clientId,
        category: req.documentCategory ?? req.requirementKey,
        files: draft.localFiles,
      );
    }

    if (draft.capturesField || req.isSharingFlag) {
      final value = draft.fieldValueJson;
      final shouldPutValue = draft.hasFieldContent && value != null;
      final shouldLinkDoc = uploadedDocId != null && draft.capturesField;
      if (shouldPutValue || shouldLinkDoc) {
        await _repository.upsertProfileFact(
          clientId,
          req.requirementKey,
          ProfileFactUpsert(
            valueJson: shouldPutValue ? value : null,
            documentId: shouldLinkDoc ? uploadedDocId : null,
          ),
        );
      }
    } else if (uploadedDocId != null && draft.capturesDocument) {
      // Document-only: upload with category is enough; link for UX.
      await _repository.upsertProfileFact(
        clientId,
        req.requirementKey,
        ProfileFactUpsert(documentId: uploadedDocId),
      );
    }
  }

  Future<String?> _uploadClientFiles({
    required String clientId,
    required String category,
    required List<PickedClientFile> files,
  }) async {
    final pipeline = _pipeline;
    if (pipeline == null) {
      throw const AppFailure(
        code: 'unknown',
        message: 'Document upload is not configured.',
        presentation: AppFailurePresentation.inline,
      );
    }
    if (!canUploadDocs) {
      throw const AppFailure(
        code: 'forbidden',
        message: 'Missing documents.upload / clients.docs.manage permission.',
        presentation: AppFailurePresentation.inline,
      );
    }

    if (files.isEmpty) return null;
    final docs = await Future.wait(
      files.map(
        (file) => pipeline.uploadEvidence(
          request: UploadUrlRequest(
            ownerType: 'client',
            ownerId: clientId,
            filename: file.name,
            contentType: file.contentType,
            sizeBytes: file.bytes.length,
            category: category,
          ),
          bytes: file.bytes,
        ),
      ),
    );
    final lastId = docs.isEmpty ? null : docs.last.id;
    return lastId;
  }

  void _disposeRequirementDrafts() {
    for (final d in requirementDrafts) {
      d.dispose();
    }
  }

  Future<void> deleteClient(ClientOut client) async {
    if (client.status == 'archived') return;
    final ok =
        await Get.dialog<bool>(
          AlertDialog(
            title: const Text('Archive participant?'),
            content: Text(
              'Archive ${client.fullName}? They will be hidden from normal '
              'workflows. Records and documents are kept for legal and audit '
              'requirements.',
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Get.back(result: true),
                child: const Text('Archive'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    isSaving.value = true;
    try {
      await _repository.deleteClient(client.id);
      await load();
      if (Get.currentRoute.startsWith(AppRoutes.staffClientDetail)) {
        Get.back();
      }
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  /// Default restore target: prior inactive if known from metadata, else active.
  static String defaultRestoreTargetStatus(ClientOut client) {
    final prior = client.metadata['status_before_archive'] ??
        client.metadata['previous_status'];
    if (prior == 'inactive') return 'inactive';
    return 'active';
  }

  Future<void> restoreClient(ClientOut client) async {
    if (!canManage) return;
    if (client.status != 'archived') return;
    final target = await Get.dialog<String>(
      _RestoreClientDialog(
        clientName: client.fullName,
        initialTarget: defaultRestoreTargetStatus(client),
      ),
    );
    if (target == null) return;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final restored = await _repository.restoreClient(
        client.id,
        targetStatus: target,
      );
      await openDetailById(restored.id);
      await load();
      if (!Get.testMode) {
        AppToast.success(
          'Participant restored',
          '${restored.fullName} is ${restored.status} again.',
        );
      }
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      if (!Get.testMode) {
        AppToast.error('Could not restore', e.message);
      }
    } catch (e) {
      errorMessage.value = e.toString();
      if (!Get.testMode) {
        AppToast.error('Could not restore', e.toString());
      }
    } finally {
      isSaving.value = false;
    }
  }

  /// Tab indices on client detail (Option B).
  static const tabOverview = 0;
  static const tabCarePlan = 1;
  static const tabProfile = 2; // was tabDetails (=4)
  static const tabPeople = 3; // was tabContacts
  static const tabPlaces = 4; // was tabLocations / tabSites (=2)
  static const tabVisits = 5;
  // FE-4.4 — appended so existing indices stay stable.
  static const tabAgreements = 6;
  static const tabRiskAssessments = 7;
  // Name aliases ONLY (same ints as above — never old numbers):
  static const tabSupport = tabCarePlan;
  static const tabDetails = tabProfile;
  static const tabContacts = tabPeople;
  static const tabLocations = tabPlaces;
  static const tabSites = tabPlaces;

  void _prepareDetailState(ClientOut client, {int initialTab = tabOverview}) {
    selected.value = client;
    overviewEditing.value = false;
    lastInvite.value = null;
    invites.clear();
    tabIndex.value = initialTab;
    selectedClientTypeId.value = client.clientTypeId;
    detailPhoto.value = null;
    upcomingVisits.clear();
    pastVisits.clear();
    visitsError.value = null;
    visitsTruncated.value = false;
    profileFacts.clear();
    standingJob.value = null;
    supportPlan.value = null;
    documentExpiryItems.clear();
    _disposeRequirementDrafts();
    requirementDrafts.clear();
    // Sync Overview text controllers immediately. openDetailById used to skip
    // hydrate when selected was already this id while controllers still held
    // empty / previous-client values (read-only Identity looked blank / stale).
    hydrateOverviewDrafts();
  }

  Future<void> openDetail(
    ClientOut client, {
    int initialTab = tabOverview,
  }) async {
    _prepareDetailState(client, initialTab: initialTab);
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffClientDetail,
        query: {'id': client.id},
      ),
      extra: client,
    );
    await openDetailById(client.id);
  }

  /// Opens client detail after onboarding (replaces current route).
  Future<void> openDetailReplacing(ClientOut client) async {
    _prepareDetailState(client);
    AppNavigator.go(
      AppNavigator.location(
        AppRoutes.staffClientDetail,
        query: {'id': client.id},
      ),
      extra: client,
    );
    await openDetailById(client.id);
  }

  /// Call from [onInit] (or detail view) so a fresh controller still loads the
  /// client when navigation only passed route id / arguments.
  Future<void> ensureDetailHydratedFromRoute() async {
    final fromArgs = routeArguments();
    final idFromArgs = fromArgs is ClientOut ? fromArgs.id : null;
    final id = routeParam('id') ?? idFromArgs;

    if (id == null || id.isEmpty) return;

    // Shared controller: switching clients (or cold URL) must re-load even when
    // [selected] is already set to a different client.
    if (selected.value?.id == id) {
      if (_overviewHydratedForId != id) {
        await openDetailById(id);
      }
      return;
    }

    if (fromArgs is ClientOut && fromArgs.id == id) {
      selected.value = fromArgs;
      hydrateOverviewDrafts();
    }
    await openDetailById(id);
  }

  Future<void> openDetailById(String id) async {
    final previousId = selected.value?.id;
    if (previousId != null && previousId != id) {
      releaseCarePlanController();
      releaseParticipantFileController();
    }
    isLoading.value = true;
    try {
      final client = await _repository.getClient(id);
      // Preserve in-progress Overview edits only when we already hydrated
      // this same client (not when selected was pre-set with stale controllers).
      final preserveDirty =
          _overviewHydratedForId == id && isOverviewDirty;
      selected.value = client;
      await Future.wait([
        refreshDetailExtras(),
        loadTypeTabForSelected(),
        loadDetailProfilePhoto(id),
        loadFormDefaults(id),
      ]);
      if (!preserveDirty) {
        hydrateOverviewDrafts();
      }
      if (tabIndex.value == tabCarePlan) {
        ensureCarePlanController();
      }
      if (tabIndex.value == tabAgreements ||
          tabIndex.value == tabRiskAssessments) {
        ensureParticipantFileController();
      }
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadDetailProfilePhoto(String clientId) async {
    isDetailPhotoLoading.value = true;
    try {
      detailPhoto.value = await _repository.getClientProfilePhoto(clientId);
    } on AppFailure {
      detailPhoto.value = null;
    } catch (_) {
      detailPhoto.value = null;
    } finally {
      isDetailPhotoLoading.value = false;
    }
  }

  Future<void> loadFormDefaults(String clientId) async {
    formDefaultsLoading.value = true;
    formDefaultsError.value = null;
    try {
      final results = await Future.wait([
        _repository.listClientFormDefaults(clientId),
        _repository.listFormTemplates(tenantLevel: true),
      ]);
      final defaults = results[0] as List<ClientFormDefaultOut>;
      final catalog = results[1] as List<FormTemplateSummary>;
      formDefaults.assignAll(defaults);
      formDefaultsCatalog.assignAll([
        for (final t in catalog)
          if (t.isActive) t,
      ]);
      formDefaultsSelectedIds.assignAll([
        for (final d in defaults) d.formTemplateId,
      ]);
    } on AppFailure catch (e) {
      formDefaultsError.value = e.message;
      formDefaults.clear();
      formDefaultsSelectedIds.clear();
    } finally {
      formDefaultsLoading.value = false;
    }
  }

  void toggleFormDefaultTemplate(String templateId, bool selected) {
    final next = [...formDefaultsSelectedIds];
    if (selected) {
      if (!next.contains(templateId)) next.add(templateId);
    } else {
      next.remove(templateId);
    }
    formDefaultsSelectedIds.assignAll(next);
  }

  Future<void> saveFormDefaults() async {
    final clientId = selected.value?.id;
    if (clientId == null || !canManage) return;
    formDefaultsSaving.value = true;
    formDefaultsError.value = null;
    try {
      final saved = await _repository.replaceClientFormDefaults(clientId, [
        for (final id in formDefaultsSelectedIds)
          ClientFormDefaultItem(formTemplateId: id),
      ]);
      formDefaults.assignAll(saved);
      formDefaultsSelectedIds.assignAll([
        for (final d in saved) d.formTemplateId,
      ]);
      AppToast.success('Saved', 'Form defaults updated.');
    } on AppFailure catch (e) {
      formDefaultsError.value = e.message;
    } finally {
      formDefaultsSaving.value = false;
    }
  }

  /// Loads types list + requirements/profile for the Details tab.
  Future<void> loadTypeTabForSelected() async {
    final client = selected.value;
    if (client == null) return;
    await loadClientTypes();
    selectedClientTypeId.value = client.clientTypeId;
    _disposeRequirementDrafts();
    requirementDrafts.clear();
    var typeId = client.clientTypeId;
    if (typeId == null || typeId.isEmpty) {
      typeId = await _resolveDefaultPatientTypeId();
    }
    if (typeId != null && typeId.isNotEmpty) {
      selectedClientTypeId.value = typeId;
      await _loadRequirementsForType(typeId);
    }
    await _prefillFromProfile(client.id);
  }

  Future<void> refreshDetailExtras() async {
    final id = selected.value?.id;
    if (id == null) return;
    try {
      final results = await Future.wait([
        _repository.listSites(id),
        _repository.listContacts(id),
      ]);
      sites.assignAll(results[0] as List<ClientSiteOut>);
      contacts.assignAll(results[1] as List<ClientContactOut>);
      await _reloadAllSiteStops(id);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    }
    await loadClientVisits();
    await loadStandingJob();
    await loadSupportPlanSummary();
    await loadDocumentExpiryDigest();
  }

  /// FE-4.4 — header banner source: tenant digest filtered to this client.
  /// Non-blocking; failures leave the banner hidden.
  Future<void> loadDocumentExpiryDigest() async {
    final id = selected.value?.id;
    if (id == null || !canRead) {
      documentExpiryItems.clear();
      return;
    }
    try {
      final all = await _repository.listDocumentExpiryDigest(withinDays: 90);
      if (selected.value?.id != id) return;
      documentExpiryItems.assignAll([
        for (final i in all)
          if (i.clientId == id) i,
      ]);
    } on AppFailure {
      documentExpiryItems.clear();
    } catch (_) {
      documentExpiryItems.clear();
    }
  }

  /// Puts or replaces [ParticipantFileController] for the selected client.
  void ensureParticipantFileController() {
    final client = selected.value;
    if (client == null || !canRead) return;
    if (Get.isRegistered<ParticipantFileController>()) {
      final existing = Get.find<ParticipantFileController>();
      if (existing.clientId == client.id) {
        // ignore: discarded_futures
        existing.loadAll();
        return;
      }
      Get.delete<ParticipantFileController>(force: true);
    }
    final controller = Get.put(
      ParticipantFileController(
        repository: _repository,
        session: _session,
        clientId: client.id,
        // ignore: discarded_futures
        onChanged: () => loadDocumentExpiryDigest(),
      ),
    );
    // ignore: discarded_futures
    controller.loadAll();
  }

  void releaseParticipantFileController() {
    if (Get.isRegistered<ParticipantFileController>()) {
      Get.delete<ParticipantFileController>(force: true);
    }
  }

  Future<void> _reloadAllSiteStops(String clientId) async {
    final next = <String, List<ClientSiteStopOut>>{};
    for (final site in sites) {
      try {
        next[site.id] = await _repository.listSiteStops(clientId, site.id);
      } on AppFailure {
        next[site.id] = siteStopsBySiteId[site.id] ?? const [];
      }
    }
    siteStopsBySiteId
      ..clear()
      ..addAll(next);
  }

  List<ClientSiteStopOut> stopsForSite(String siteId) =>
      List<ClientSiteStopOut>.from(siteStopsBySiteId[siteId] ?? const []);

  Future<void> addSiteStop(
    ClientSiteOut site, {
    required String label,
    required double latitude,
    required double longitude,
    int geofenceRadiusM = 100,
  }) async {
    final clientId = selected.value?.id;
    if (clientId == null) return;
    final cleaned = label.trim();
    if (cleaned.isEmpty) {
      errorMessage.value = 'Stop label is required.';
      return;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final created = await _repository.createSiteStop(
        clientId,
        site.id,
        ClientSiteStopWriteRequest(
          label: cleaned,
          latitude: latitude,
          longitude: longitude,
          geofenceRadiusM: geofenceRadiusM.clamp(10, 5000),
        ),
      );
      final existing = List<ClientSiteStopOut>.from(
        siteStopsBySiteId[site.id] ?? const [],
      )..add(created);
      siteStopsBySiteId[site.id] = existing;
      siteStopsBySiteId.refresh();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteSiteStop(ClientSiteOut site, ClientSiteStopOut stop) async {
    final clientId = selected.value?.id;
    if (clientId == null) return;
    isSaving.value = true;
    try {
      await _repository.deleteSiteStop(clientId, site.id, stop.id);
      final existing = List<ClientSiteStopOut>.from(
        siteStopsBySiteId[site.id] ?? const [],
      )..removeWhere((s) => s.id == stop.id);
      siteStopsBySiteId[site.id] = existing;
      siteStopsBySiteId.refresh();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  /// Puts or replaces [SupportPlanController] for the selected client (CR2).
  void ensureCarePlanController() {
    final client = selected.value;
    if (client == null || !canRead) return;
    if (Get.isRegistered<SupportPlanController>()) {
      final existing = Get.find<SupportPlanController>();
      if (existing.clientId == client.id) {
        existing.loadBudgetSummary();
        return;
      }
      Get.delete<SupportPlanController>(force: true);
    }
    Get.put(
      SupportPlanController(
        repository: _repository,
        session: _session,
        clientId: client.id,
        planId: supportPlan.value?.id,
        clientName: client.fullName,
        ndisNumber: ndisNumber,
        documentPipeline: _pipeline,
      ),
    );
  }

  void releaseCarePlanController() {
    if (Get.isRegistered<SupportPlanController>()) {
      Get.delete<SupportPlanController>(force: true);
    }
  }

  Future<void> loadSupportPlanSummary() async {
    final id = selected.value?.id;
    if (id == null || !canRead) {
      supportPlan.value = null;
      return;
    }
    isLoadingSupportPlan.value = true;
    try {
      final plans = await _repository.listSupportPlans(id);
      SupportPlanDto? pick;
      for (final p in plans) {
        if (p.status == SupportPlanKeys.statusActive) {
          pick = p;
          break;
        }
      }
      pick ??= plans.isNotEmpty ? plans.first : null;
      supportPlan.value = pick;
    } on AppFailure {
      supportPlan.value = null;
    } catch (_) {
      supportPlan.value = null;
    } finally {
      isLoadingSupportPlan.value = false;
    }
  }

  Future<void> openSupportPlan() async {
    final client = selected.value;
    if (client == null || !canManage) return;
    await AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffClientSupportPlan,
        query: {
          'clientId': client.id,
          if (supportPlan.value?.id != null) 'planId': supportPlan.value!.id,
        },
      ),
      extra: {
        'clientId': client.id,
        'planId': supportPlan.value?.id,
        'clientName': client.fullName,
        'ndisNumber': ndisNumber,
      },
    );
    await loadSupportPlanSummary();
  }

  Future<void> loadStandingJob() async {
    final client = selected.value;
    final jobsRepo = _jobs;
    if (client == null || jobsRepo == null) {
      standingJob.value = null;
      return;
    }
    if (!_session.hasPermission(AppPermissions.jobsRead) &&
        !_session.hasPermission(AppPermissions.jobsManage)) {
      standingJob.value = null;
      return;
    }
    isLoadingStandingJob.value = true;
    try {
      final list = await jobsRepo.listJobs();
      standingJob.value =
          list
              .where(
                (job) =>
                    job.clientId == client.id && job.isStanding && job.isOpen,
              )
              .firstOrNull;
    } on AppFailure {
      standingJob.value = null;
    } catch (_) {
      standingJob.value = null;
    } finally {
      isLoadingStandingJob.value = false;
    }
  }

  void startOngoingSupport() {
    if (!canManageSupport) {
      AppToast.error(
        'Permission required',
        'You don’t have access to manage roster for this client.',
      );
      return;
    }
    final client = selected.value;
    if (client == null) return;
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffRosterCompose,
        query: {'clientId': client.id, 'mode': 'ongoing'},
      ),
      extra: RosterComposerArgs(
        client: client,
        clientId: client.id,
        preset: ComposerPreset.oneSession,
        repeatEnabled: true,
      ),
    );
  }

  /// Opens the client's ongoing support detail. Prefers the already-loaded
  /// standing job; otherwise resolves it fresh via `GET .../ongoing-support`.
  Future<void> openOngoingSupport() async {
    var job = standingJob.value;
    if (job == null) {
      final client = selected.value;
      final jobsRepo = _jobs;
      if (client == null || jobsRepo == null) return;
      try {
        job = await jobsRepo.getOngoingSupport(client.id);
        standingJob.value = job;
      } on AppFailure catch (e) {
        errorMessage.value = e.message;
        return;
      } catch (_) {
        return;
      }
    }
    if (Get.isRegistered<JobsController>()) {
      Get.find<JobsController>().openDetail(job);
      return;
    }
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffJobDetail,
        query: {'id': job.id},
      ),
      extra: job,
    );
  }

  /// Client-first book-one: open the unified rostering composer in one-session mode.
  void bookOneSession() {
    if (!canManageSupport) {
      AppToast.error(
        'Permission required',
        'You don’t have access to book sessions.',
      );
      return;
    }
    final client = selected.value;
    if (client == null) return;
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffRosterCompose,
        query: {'clientId': client.id, 'mode': 'one'},
      ),
      extra: RosterComposerArgs(
        client: client,
        clientId: client.id,
        preset: ComposerPreset.oneSession,
      ),
    );
  }

  Future<void> loadClientVisits() async {
    final id = selected.value?.id;
    final visitsRepo = _visits;
    upcomingVisits.clear();
    pastVisits.clear();
    if (id == null || visitsRepo == null) {
      visitsTruncated.value = false;
      return;
    }
    if (!_session.hasPermission(AppPermissions.visitsRead) &&
        !_session.hasPermission(AppPermissions.visitsManage) &&
        !_session.hasPermission(AppPermissions.jobsManage)) {
      upcomingVisits.clear();
      pastVisits.clear();
      visitsError.value = null;
      visitsTruncated.value = false;
      return;
    }
    isLoadingVisits.value = true;
    visitsError.value = null;
    try {
      final now = DateTime.now().toUtc();
      final list = await visitsRepo.listVisits(
        clientId: id,
        from: now.subtract(clientVisitLookback),
        to: now.add(clientVisitLookahead),
        limit: clientVisitFetchLimit,
      );
      visitsTruncated.value = list.length >= clientVisitFetchLimit;
      final parts = partitionClientVisits(list, now: now);
      upcomingVisits.assignAll(parts.upcoming);
      pastVisits.assignAll(parts.past);
    } on AppFailure catch (e) {
      visitsError.value = e.message;
      upcomingVisits.clear();
      pastVisits.clear();
    } finally {
      isLoadingVisits.value = false;
    }
  }

  void openVisitDetail(VisitOut visit) {
    // Query id only — GoRouter drops complex `extra` maps without a codec
    // (web serialization). Detail hydrates via routeParam('id') + refresh.
    AppNavigator.push(
      AppNavigator.location(
        AppRoutes.staffVisitDetail,
        query: {'id': visit.id},
      ),
    );
  }

  void beginSiteForm({ClientSiteOut? site}) {
    editingSite = site;
    siteNameCtrl.text = site?.name ?? '';
    siteAddressCtrl.text = site?.addressLine1 ?? '';
    siteCityCtrl.text = site?.city ?? '';
    final state =
        (site?.state?.trim().isNotEmpty == true)
            ? normalizeAustralianState(site!.state)
            : kDefaultAustralianState;
    siteStateCtrl.text = state;
    siteCountryCtrl.text = 'AU';
    siteState.value = state;
    siteCountry.value = 'AU';
    sitePostalCtrl.text = site?.postalCode ?? '';
    siteAccessNotesCtrl.text = site?.accessNotes ?? '';
    siteLatCtrl.text = site?.latitude?.toString() ?? '';
    siteLngCtrl.text = site?.longitude?.toString() ?? '';
    siteIsPrimary.value = site?.isPrimary ?? false;
    errorMessage.value = null;
    geocodeHint.value = null;
    geocodeFormattedAddress.value = null;
    // Existing sites with coords are treated as already confirmed.
    addressConfirmed.value = site?.hasCoordinates ?? false;
    final clientId = selected.value?.id;
    AppNavigator.push(
      clientId == null
          ? AppRoutes.staffClientSiteForm
          : AppNavigator.location(
            AppRoutes.staffClientSiteForm,
            query: {
              'clientId': clientId,
              if (site?.id != null) 'siteId': site!.id,
            },
          ),
    );
  }

  /// Clears pending/confirmed geocode so the user can re-edit and look up again.
  void invalidateSiteAddressConfirm() {
    if (!addressConfirmed.value && geocodeFormattedAddress.value == null) {
      return;
    }
    addressConfirmed.value = false;
    geocodeFormattedAddress.value = null;
    siteLatCtrl.clear();
    siteLngCtrl.clear();
    geocodeHint.value = null;
  }

  /// Explicit look-up for the confirm UX (does not mark confirmed).
  Future<void> lookupSiteAddress() async {
    addressConfirmed.value = false;
    final coords = await geocodeFromAddress(showSuccessHint: false);
    if (coords == null) {
      geocodeFormattedAddress.value = null;
      return;
    }
    // formatted address already set inside geocodeFromAddress on success
  }

  void confirmSiteAddress() {
    final lat = double.tryParse(siteLatCtrl.text.trim());
    final lng = double.tryParse(siteLngCtrl.text.trim());
    if (lat == null || lng == null) {
      errorMessage.value = 'Look up an address before confirming.';
      return;
    }
    addressConfirmed.value = true;
    errorMessage.value = null;
  }

  void editSiteAddress() {
    addressConfirmed.value = false;
    geocodeFormattedAddress.value = null;
    siteLatCtrl.clear();
    siteLngCtrl.clear();
    geocodeHint.value = null;
    errorMessage.value = null;
  }

  /// Resolves lat/lng from address via `POST /v1/public/geocode`.
  Future<({double lat, double lng})?> geocodeFromAddress({
    bool showSuccessHint = true,
  }) async {
    final address = siteAddressCtrl.text.trim();
    final city = siteCityCtrl.text.trim();
    final state =
        siteState.value.trim().isNotEmpty
            ? siteState.value.trim()
            : siteStateCtrl.text.trim();
    const country = 'AU';
    siteCountryCtrl.text = country;
    siteCountry.value = country;

    if (address.isEmpty || city.isEmpty) {
      errorMessage.value = 'Enter street address and city before looking up.';
      return null;
    }

    isGeocoding.value = true;
    errorMessage.value = null;
    geocodeHint.value = null;
    try {
      final result = await _repository.geocode(
        GeocodeRequest(
          addressLine1: address,
          city: city,
          state: state.nullIfEmpty,
          country: country,
        ),
      );
      final outcome = applyGeocodeResponse(
        result: result,
        latCtrl: siteLatCtrl,
        lngCtrl: siteLngCtrl,
        formattedAddress: geocodeFormattedAddress,
        addressConfirmed: addressConfirmed,
        addressFallback:
            '${siteAddressCtrl.text.trim()}, ${siteCityCtrl.text.trim()}',
      );
      if (!outcome.accepted) {
        errorMessage.value = outcome.errorMessage;
        return null;
      }
      if (showSuccessHint) {
        final parts = <String>[
          if (result.formattedAddress != null &&
              result.formattedAddress!.isNotEmpty)
            result.formattedAddress!,
          if (result.confidence != null) 'confidence: ${result.confidence}',
        ];
        geocodeHint.value =
            parts.isEmpty
                ? 'Coordinates found from address.'
                : parts.join(' · ');
      }
      return (lat: result.latitude, lng: result.longitude);
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
      return null;
    } catch (e) {
      errorMessage.value = e.toString();
      return null;
    } finally {
      isGeocoding.value = false;
    }
  }

  Future<void> saveSite() async {
    final clientId = selected.value?.id;
    if (clientId == null) return;
    final name = siteNameCtrl.text.trim();
    if (name.isEmpty) {
      errorMessage.value = 'Site name is required.';
      return;
    }

    if (siteIsPrimary.value && sitePostalCtrl.text.trim().isEmpty) {
      errorMessage.value = 'Postal code is required for the primary site.';
      return;
    }

    final lat = double.tryParse(siteLatCtrl.text.trim());
    final lng = double.tryParse(siteLngCtrl.text.trim());

    // New sites (or edits missing coords) require look-up + confirm.
    if (editingSite == null || lat == null || lng == null) {
      if (!addressConfirmed.value || lat == null || lng == null) {
        errorMessage.value = 'Look up and confirm the address before saving.';
        return;
      }
    }

    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      errorMessage.value = 'Latitude/longitude out of range.';
      return;
    }
    final radius = editingSite?.geofenceRadiusM ?? 100;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final body = ClientSiteWriteRequest(
        name: name,
        addressLine1: siteAddressCtrl.text.trim().nullIfEmpty,
        city: siteCityCtrl.text.trim().nullIfEmpty,
        state:
            siteState.value.trim().nullIfEmpty ??
            siteStateCtrl.text.trim().nullIfEmpty,
        country: 'AU',
        postalCode: sitePostalCtrl.text.trim().nullIfEmpty,
        latitude: lat,
        longitude: lng,
        geofenceRadiusM: radius.clamp(10, 5000),
        isPrimary: siteIsPrimary.value,
        accessNotes: siteAccessNotesCtrl.text.trim().nullIfEmpty,
      );
      if (editingSite == null) {
        await _repository.createSite(clientId, body);
      } else {
        await _repository.patchSite(clientId, editingSite!.id, body);
      }
      Get.back();
      await refreshDetailExtras();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteSite(ClientSiteOut site) async {
    final clientId = selected.value?.id;
    if (clientId == null) return;
    isSaving.value = true;
    try {
      await _repository.deleteSite(clientId, site.id);
      siteStopsBySiteId.remove(site.id);
      siteStopsBySiteId.refresh();
      await refreshDetailExtras();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  static const relationshipOtherKey = ContactFormHost.relationshipOtherKey;

  static const relationshipPresets = ContactFormHost.relationshipPresets;

  @override
  String? get resolvedContactRelationship {
    final preset = contactRelationshipPreset.value;
    if (preset == null || preset.isEmpty) return null;
    if (preset == relationshipOtherKey) {
      return contactRelationshipOtherCtrl.text.trim().nullIfEmpty;
    }
    return preset;
  }

  void beginContactForm({ClientContactOut? contact}) {
    editingContact = contact;
    contactNameCtrl.text = contact?.name ?? '';
    contactEmailCtrl.text = contact?.email ?? '';
    contactPhoneCtrl.text = contact?.phone ?? '';
    contactIsPrimary.value = contact?.isPrimary ?? false;
    contactIsEmergency.value = contact?.isEmergency ?? false;
    contactNotify.value = contact?.notifyVisitComplete ?? false;
    final hydrated = ContactFormHost.hydrateRelationship(contact?.relationship);
    contactRelationshipPreset.value = hydrated.preset;
    contactRelationshipOtherCtrl.text = hydrated.otherText;
    errorMessage.value = null;
    final clientId = selected.value?.id;
    AppNavigator.push(
      clientId == null
          ? AppRoutes.staffClientContactForm
          : AppNavigator.location(
            AppRoutes.staffClientContactForm,
            query: {
              'clientId': clientId,
              if (contact?.id != null) 'contactId': contact!.id,
            },
          ),
    );
  }

  Future<void> saveContact() async {
    final clientId = selected.value?.id;
    if (clientId == null) return;
    final email = contactEmailCtrl.text.trim();
    final phone = contactPhoneCtrl.text.trim();
    final name = contactNameCtrl.text.trim();
    if (email.isEmpty && phone.isEmpty && name.isEmpty) {
      errorMessage.value = 'Provide at least a name, email, or phone.';
      return;
    }
    final relationship = resolvedContactRelationship;
    if (contactRelationshipPreset.value == relationshipOtherKey &&
        relationship == null) {
      errorMessage.value = 'Specify the relationship.';
      return;
    }
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final body = ClientContactWriteRequest(
        name: name.nullIfEmpty,
        email: email.nullIfEmpty,
        phone: phone.nullIfEmpty,
        relationship: relationship,
        isPrimary: contactIsPrimary.value,
        notifyVisitComplete: contactNotify.value,
        isEmergency: contactIsEmergency.value,
      );
      if (editingContact == null) {
        await _repository.createContact(clientId, body);
      } else {
        await _repository.patchContact(clientId, editingContact!.id, body);
      }
      Get.back();
      await refreshDetailExtras();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteContact(ClientContactOut contact) async {
    final clientId = selected.value?.id;
    if (clientId == null) return;
    isSaving.value = true;
    try {
      await _repository.deleteContact(clientId, contact.id);
      await refreshDetailExtras();
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> createInvite() async {
    final clientId = selected.value?.id;
    if (clientId == null) return;
    isSaving.value = true;
    errorMessage.value = null;
    try {
      final invite = await _repository.createInvite(clientId);
      lastInvite.value = invite;
      invites.assignAll(await _repository.listInvites(clientId));
      AppToast.success(
        'Invite created',
        'Copy the link below. Expires ${invite.expiresAt.toLocal()}.',
      );
    } on AppFailure catch (e) {
      errorMessage.value = e.message;
    } finally {
      isSaving.value = false;
    }
  }

  String invitePath(String token) => '/invites/client/$token';

  Future<void> copyInviteLink(String token) async {
    final path = invitePath(token);
    await Clipboard.setData(ClipboardData(text: path));
    AppToast.info('Copied', path);
  }

  static List<String> _extensionsFromAccept(List<String> accept) {
    if (accept.isEmpty) {
      return const ['pdf', 'png', 'jpg', 'jpeg', 'webp'];
    }
    final exts = <String>{};
    for (final mime in accept) {
      final m = mime.toLowerCase();
      if (m.contains('pdf')) exts.add('pdf');
      if (m.contains('png')) exts.add('png');
      if (m.contains('jpeg') || m.contains('jpg')) {
        exts.addAll(['jpg', 'jpeg']);
      }
      if (m.contains('webp')) exts.add('webp');
      if (m.contains('image/*')) {
        exts.addAll(['png', 'jpg', 'jpeg', 'webp']);
      }
      if (m.startsWith('.')) exts.add(m.substring(1));
    }
    return exts.isEmpty
        ? const ['pdf', 'png', 'jpg', 'jpeg', 'webp']
        : exts.toList();
  }

  static String _guessContentType(String? ext, String name) {
    final e = (ext ?? name.split('.').last).toLowerCase();
    return switch (e) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' || 'gif' || 'heic' || 'heif' || 'bmp' => 'image/jpeg',
      'webp' => 'image/webp',
      'doc' => 'application/msword',
      'docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls' => 'application/vnd.ms-excel',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      // Never send octet-stream — backend rejects it with 400.
      _ => 'image/jpeg',
    };
  }
}

/// Confirm restore: target status + disclosure that jobs/visits stay closed.
class _RestoreClientDialog extends StatefulWidget {
  const _RestoreClientDialog({
    required this.clientName,
    required this.initialTarget,
  });

  final String clientName;
  final String initialTarget;

  @override
  State<_RestoreClientDialog> createState() => _RestoreClientDialogState();
}

class _RestoreClientDialogState extends State<_RestoreClientDialog> {
  late String _target;

  @override
  void initState() {
    super.initState();
    _target = widget.initialTarget == 'inactive' ? 'inactive' : 'active';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Restore participant?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.clientName} will return to roster lists. Standing '
              'supports and visits are not automatically reopened. Participant invites '
              'and document shares stay revoked.',
            ),
            const SizedBox(height: 16),
            const Text(
              'Restore as',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'active', label: Text('Active')),
                ButtonSegment(value: 'inactive', label: Text('Inactive')),
              ],
              selected: {_target},
              onSelectionChanged: (next) {
                if (next.isEmpty) return;
                setState(() => _target = next.first);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Get.back(result: _target),
          child: const Text('Restore'),
        ),
      ],
    );
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
