import '../../../../shared/models/profile_photo_models.dart';
import '../../../../shared/utils/name_sort.dart';
import '../datasources/clients_remote_datasource.dart';
import '../models/budget_summary_models.dart';
import '../models/client_models.dart';
import '../models/client_profile_models.dart';
import '../models/participant_file_models.dart';
import '../models/support_plan_models.dart';
import '../models/strengths_needs_models.dart';

class ClientsRepository {
  ClientsRepository({required ClientsRemoteDataSource remote})
    : _remote = remote;

  final ClientsRemoteDataSource _remote;

  Future<List<ClientTypeOut>> listClientTypes() async =>
      sortedByName(await _remote.listClientTypes(), (t) => t.name);
  Future<List<ClientTypeRequirement>> listTypeRequirements(
    String clientTypeId,
  ) => _remote.listTypeRequirements(clientTypeId);
  Future<ClientProfileBundle> getClientProfile(String clientId) =>
      _remote.getClientProfile(clientId);
  Future<void> upsertProfileFact(
    String clientId,
    String requirementKey,
    ProfileFactUpsert body,
  ) => _remote.upsertProfileFact(clientId, requirementKey, body);
  Future<void> submitClientForm(
    String clientId,
    String formKey,
    ClientFormSubmitRequest body,
  ) => _remote.submitClientForm(clientId, formKey, body);
  Future<ClientLegalDocumentCurrent> getLegalDocumentCurrent(
    String legalDocKey,
  ) => _remote.getLegalDocumentCurrent(legalDocKey);
  Future<void> acceptClientLegal(
    String clientId,
    String legalKey,
    ClientLegalAcceptRequest body,
  ) => _remote.acceptClientLegal(clientId, legalKey, body);
  Future<Map<String, dynamic>?> getClientReadiness(String clientId) =>
      _remote.getClientReadiness(clientId);

  /// Form templates via `/v1/form-templates` (onboarding legal pack).
  Future<List<FormTemplateSummary>> listFormTemplates({
    bool tenantLevel = true,
  }) => _remote.listFormTemplates(tenantLevel: tenantLevel);

  Future<List<ClientOut>> listClients({bool includeArchived = false}) async =>
      sortedByName(
        await _remote.listClients(includeArchived: includeArchived),
        (c) => c.fullName,
      );
  Future<ClientOut> getClient(String id) => _remote.getClient(id);
  Future<BudgetSummaryOut> getBudgetSummary(String clientId) =>
      _remote.getBudgetSummary(clientId);
  Future<ClientOut> createClient(ClientCreateRequest body) =>
      _remote.createClient(body);
  Future<ClientOut> patchClient(String id, ClientUpdateRequest body) =>
      _remote.patchClient(id, body);
  Future<void> deleteClient(String id) => _remote.deleteClient(id);
  Future<ClientOut> restoreClient(
    String id, {
    String targetStatus = 'active',
  }) =>
      _remote.restoreClient(id, targetStatus: targetStatus);

  Future<ProfilePhotoOut> getClientProfilePhoto(String clientId) =>
      _remote.getClientProfilePhoto(clientId);
  Future<ProfilePhotoOut> setClientProfilePhoto(
    String clientId,
    String documentId,
  ) => _remote.setClientProfilePhoto(clientId, documentId);
  Future<ProfilePhotoOut> clearClientProfilePhoto(String clientId) =>
      _remote.clearClientProfilePhoto(clientId);

  Future<List<ClientSiteOut>> listSites(String clientId) async =>
      sortedByName(await _remote.listSites(clientId), (s) => s.name);
  Future<ClientSiteOut> createSite(
    String clientId,
    ClientSiteWriteRequest body,
  ) => _remote.createSite(clientId, body);
  Future<ClientSiteOut> patchSite(
    String clientId,
    String siteId,
    ClientSiteWriteRequest body,
  ) => _remote.patchSite(clientId, siteId, body);
  Future<void> deleteSite(String clientId, String siteId) =>
      _remote.deleteSite(clientId, siteId);

  Future<List<ClientSiteStopOut>> listSiteStops(
    String clientId,
    String siteId,
  ) => _remote.listSiteStops(clientId, siteId);

  Future<ClientSiteStopOut> createSiteStop(
    String clientId,
    String siteId,
    ClientSiteStopWriteRequest body,
  ) => _remote.createSiteStop(clientId, siteId, body);

  Future<void> deleteSiteStop(
    String clientId,
    String siteId,
    String stopId,
  ) => _remote.deleteSiteStop(clientId, siteId, stopId);

  Future<List<ClientContactOut>> listContacts(String clientId) async =>
      sortedByName(
        await _remote.listContacts(clientId),
        (c) => c.name ?? c.email ?? '',
      );
  Future<ClientContactOut> createContact(
    String clientId,
    ClientContactWriteRequest body,
  ) => _remote.createContact(clientId, body);
  Future<ClientContactOut> patchContact(
    String clientId,
    String contactId,
    ClientContactWriteRequest body,
  ) => _remote.patchContact(clientId, contactId, body);
  Future<void> deleteContact(String clientId, String contactId) =>
      _remote.deleteContact(clientId, contactId);

  Future<List<SupportPlanDto>> listSupportPlans(String clientId) =>
      _remote.listSupportPlans(clientId);
  Future<SupportPlanDto> createSupportPlan(
    String clientId,
    Map<String, dynamic> body,
  ) => _remote.createSupportPlan(clientId, body);
  Future<SupportPlanDto> getSupportPlan(String clientId, String planId) =>
      _remote.getSupportPlan(clientId, planId);

  Future<Map<String, dynamic>> getSupportPlanRevisions(
    String clientId,
    String planId,
  ) =>
      _remote.getSupportPlanRevisions(clientId, planId);
  Future<SupportPlanDto> patchSupportPlan(
    String clientId,
    String planId,
    Map<String, dynamic> body,
  ) => _remote.patchSupportPlan(clientId, planId, body);

  Future<List<StrengthsNeedsDto>> listStrengthsNeeds(String clientId) =>
      _remote.listStrengthsNeeds(clientId);
  Future<StrengthsNeedsDto> getCurrentStrengthsNeeds(String clientId) =>
      _remote.getCurrentStrengthsNeeds(clientId);
  Future<StrengthsNeedsDto> createStrengthsNeeds(
    String clientId,
    StrengthsNeedsCreateRequest body,
  ) =>
      _remote.createStrengthsNeeds(clientId, body.toJson());
  Future<StrengthsNeedsDto> getStrengthsNeeds(
    String clientId,
    String assessmentId,
  ) =>
      _remote.getStrengthsNeeds(clientId, assessmentId);
  Future<StrengthsNeedsDto> patchStrengthsNeeds(
    String clientId,
    String assessmentId,
    StrengthsNeedsUpdateRequest body,
  ) =>
      _remote.patchStrengthsNeeds(clientId, assessmentId, body.toJson());
  Future<StrengthsNeedsDto> submitStrengthsNeeds(
    String clientId,
    String assessmentId,
  ) =>
      _remote.submitStrengthsNeeds(clientId, assessmentId);
  Future<SupportPlanDto> importStrengthsNeedsToPlan(
    String clientId,
    String assessmentId,
    SnImportRequest body,
  ) =>
      _remote.importStrengthsNeedsToPlan(
        clientId,
        assessmentId,
        body.toJson(),
      );

  Future<ClientInviteCreateResponse> createInvite(String clientId) =>
      _remote.createInvite(clientId);
  Future<List<ClientInviteOut>> listInvites(String clientId) =>
      _remote.listInvites(clientId);

  Future<GeocodeResponse> geocode(GeocodeRequest body) => _remote.geocode(body);

  Future<ClientInvitePublicOut> getPublicInvite(String token) =>
      _remote.getPublicInvite(token);
  Future<ClientInviteAcknowledgeResponse> acknowledgePublicInvite({
    required String token,
    bool accept = true,
  }) => _remote.acknowledgePublicInvite(token: token, accept: accept);

  Future<List<ClientFormDefaultOut>> listClientFormDefaults(String clientId) =>
      _remote.listClientFormDefaults(clientId);

  Future<List<ClientFormDefaultOut>> replaceClientFormDefaults(
    String clientId,
    List<ClientFormDefaultItem> defaults,
  ) =>
      _remote.replaceClientFormDefaults(clientId, defaults);

  // FE-4.4 participant file hardening
  Future<List<ServiceAgreementOut>> listServiceAgreements(String clientId) async {
    final items = await _remote.listServiceAgreements(clientId);
    return [...items]..sort((a, b) => b.versionNumber.compareTo(a.versionNumber));
  }

  Future<ServiceAgreementOut> createServiceAgreement(
    String clientId,
    ServiceAgreementCreateRequest body,
  ) => _remote.createServiceAgreement(clientId, body);

  Future<ServiceAgreementOut> getServiceAgreement(String clientId, String id) =>
      _remote.getServiceAgreement(clientId, id);

  Future<ServiceAgreementOut> patchServiceAgreement(
    String clientId,
    String id,
    ServiceAgreementPatchRequest body,
  ) => _remote.patchServiceAgreement(clientId, id, body);

  Future<List<RiskAssessmentOut>> listRiskAssessments(String clientId) async {
    final items = await _remote.listRiskAssessments(clientId);
    return [...items]..sort((a, b) => b.version.compareTo(a.version));
  }

  Future<RiskAssessmentOut> createRiskAssessment(
    String clientId,
    RiskAssessmentCreateRequest body,
  ) => _remote.createRiskAssessment(clientId, body);

  Future<RiskAssessmentOut> getRiskAssessment(String clientId, String id) =>
      _remote.getRiskAssessment(clientId, id);

  Future<RiskAssessmentOut> patchRiskAssessment(
    String clientId,
    String id,
    RiskAssessmentPatchRequest body,
  ) => _remote.patchRiskAssessment(clientId, id, body);

  Future<List<DocumentExpiryDigestItem>> listDocumentExpiryDigest({
    int withinDays = 90,
  }) => _remote.listDocumentExpiryDigest(withinDays: withinDays);
}
