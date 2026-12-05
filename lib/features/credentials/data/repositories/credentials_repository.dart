import 'dart:typed_data';

import '../../../../shared/utils/name_sort.dart';
import '../../../quality/data/models/eligibility_as_of_models.dart';
import '../../../quality/data/models/risk_assessed_role_models.dart';
import '../../../quality/data/models/screening_register_models.dart';
import '../datasources/credentials_remote_datasource.dart';
import '../models/credential_models.dart';

class CredentialsRepository {
  CredentialsRepository({required CredentialsRemoteDataSource remote})
    : _remote = remote;

  final CredentialsRemoteDataSource _remote;

  Future<List<CredentialCategory>> listCredentialCategories() async {
    final categories = await _remote.listCredentialCategories();
    cacheCredentialCategoryLabels(categories);
    return sortedByName(categories, (c) => c.label);
  }

  Future<List<CredentialOut>> listMine() async => sortedByName(
    await _remote.listMine(),
    (c) => c.displayLabel,
  );

  Future<CredentialOut> create(CredentialCreateRequest body) =>
      _remote.create(body);

  Future<CredentialOut> patch(String id, CredentialUpdateRequest body) =>
      _remote.patch(id, body);

  Future<CredentialOut> supersede(String id, CredentialSupersedeRequest body) =>
      _remote.supersede(id, body);

  Future<List<CredentialOut>> listForTenantContractor(
    String contractorId, {
    String? engagementId,
  }) async => sortedByName(
    await _remote.listForTenantContractor(
      contractorId,
      engagementId: engagementId,
    ),
    (c) => c.displayLabel,
  );

  Future<CredentialReviewContextOut> getReviewContext(
    String contractorId, {
    required String engagementId,
  }) async {
    final context = await _remote.getReviewContext(
      contractorId,
      engagementId: engagementId,
    );
    return CredentialReviewContextOut(
      credentials: sortedByName(context.credentials, (c) => c.displayLabel),
      documentPack: context.documentPack,
      engagementId: context.engagementId,
      photoIdPointsTotal: context.photoIdPointsTotal,
      onboardingFlags: context.onboardingFlags,
      hasActiveSharingGrant: context.hasActiveSharingGrant,
      allowSourceEvidence: context.allowSourceEvidence,
    );
  }

  Future<CredentialReviewOut> createReview({
    required String engagementId,
    required CredentialReviewCreateRequest body,
  }) => _remote.createReview(engagementId: engagementId, body: body);

  Future<EmployerExpiryDigestOut> getEmployerExpiryDigest() =>
      _remote.getEmployerExpiryDigest();

  Future<EligibilityAsOfOut> eligibilityAsOf({
    required String contractorId,
    required DateTime date,
  }) =>
      _remote.eligibilityAsOf(contractorId: contractorId, date: date);

  Future<List<ScreeningRegisterRowOut>> getScreeningRegister({
    DateTime? asOf,
    bool includeEnded = false,
  }) =>
      _remote.getScreeningRegister(asOf: asOf, includeEnded: includeEnded);

  Future<Uint8List> exportScreeningRegisterCsv({
    DateTime? asOf,
    bool includeEnded = false,
  }) =>
      _remote.exportScreeningRegisterCsv(
        asOf: asOf,
        includeEnded: includeEnded,
      );

  Future<List<RiskAssessedRoleOut>> listRiskAssessedRoles({
    bool includeEnded = false,
  }) =>
      _remote.listRiskAssessedRoles(includeEnded: includeEnded);

  Future<RiskAssessedRoleOut> createRiskAssessedRole({
    required String roleName,
    bool isRiskAssessed = true,
    String? rationale,
    DateTime? effectiveFrom,
  }) =>
      _remote.createRiskAssessedRole(
        roleName: roleName,
        isRiskAssessed: isRiskAssessed,
        rationale: rationale,
        effectiveFrom: effectiveFrom,
      );

  Future<RiskAssessedRoleOut> patchRiskAssessedRole(
    String id, {
    String? roleName,
    bool? isRiskAssessed,
    String? rationale,
    DateTime? effectiveFrom,
    DateTime? effectiveTo,
    bool clearEffectiveTo = false,
  }) =>
      _remote.patchRiskAssessedRole(
        id,
        roleName: roleName,
        isRiskAssessed: isRiskAssessed,
        rationale: rationale,
        effectiveFrom: effectiveFrom,
        effectiveTo: effectiveTo,
        clearEffectiveTo: clearEffectiveTo,
      );

  Future<List<RiskAssessedRoleChangeOut>> listRiskAssessedRoleHistory({
    String? roleId,
  }) =>
      _remote.listRiskAssessedRoleHistory(roleId: roleId);
}
