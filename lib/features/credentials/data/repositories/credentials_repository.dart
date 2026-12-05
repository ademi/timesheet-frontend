import '../../../../shared/utils/name_sort.dart';
import '../../../quality/data/models/eligibility_as_of_models.dart';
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
}
