import '../datasources/sil_remote_datasource.dart';
import '../models/sil_models.dart';
import '../models/sil_module_5a_models.dart';

class SilRepository {
  SilRepository(this._remote);

  final SilRemoteDataSource _remote;

  Future<List<SilHouseOut>> listHouses() => _remote.listHouses();

  Future<SilHouseOut> createHouse(SilHouseCreateRequest body) =>
      _remote.createHouse(body);

  Future<SilHouseBundleOut> getHouse(String houseId) =>
      _remote.getHouse(houseId);

  Future<SilHouseMemberOut> upsertMember(
    String houseId,
    SilHouseMemberUpsertRequest body,
  ) => _remote.upsertMember(houseId, body);

  Future<SilRocBlockOut> upsertRocBlock(
    String houseId,
    SilRocBlockUpsertRequest body,
  ) => _remote.upsertRocBlock(houseId, body);

  Future<void> linkJobHouse(String jobId, String? silHouseId) =>
      _remote.linkJobHouse(jobId, silHouseId);

  Future<SilHouseOut> patchHouse(String houseId, SilHousePatchRequest body) =>
      _remote.patchHouse(houseId, body);

  Future<SilVacancyOverlayOut> getOverlay(String houseId) =>
      _remote.getOverlay(houseId);

  Future<SilFillVacancyOut> fillVacancy(
    String houseId,
    SilFillVacancyRequest body,
  ) => _remote.fillVacancy(houseId, body);

  Future<List<SilCompatRuleOut>> listCompatRules(String houseId) =>
      _remote.listCompatRules(houseId);

  Future<SilCompatRuleOut> createCompatRule(
    String houseId,
    SilCompatRuleCreateRequest body,
  ) => _remote.createCompatRule(houseId, body);

  Future<void> deleteCompatRule(String houseId, String ruleId) =>
      _remote.deleteCompatRule(houseId, ruleId);

  // Module 5A house evidence
  Future<List<SilHouseDocumentOut>> listModule5aDocuments(String houseId) =>
      _remote.listModule5aDocuments(houseId);

  Future<SilHouseDocumentOut> createModule5aDocument(
    String houseId,
    SilHouseDocumentCreateRequest body,
  ) => _remote.createModule5aDocument(houseId, body);

  Future<void> deleteModule5aDocument(String houseId, String id) =>
      _remote.deleteModule5aDocument(houseId, id);

  Future<List<SilDecisionRecordOut>> listModule5aDecisions(String houseId) =>
      _remote.listModule5aDecisions(houseId);

  Future<SilDecisionRecordOut> createModule5aDecision(
    String houseId,
    SilDecisionRecordCreateRequest body,
  ) => _remote.createModule5aDecision(houseId, body);

  Future<SilModule5aEvidenceOut> getModule5aEvidence(String houseId) =>
      _remote.getModule5aEvidence(houseId);
}
