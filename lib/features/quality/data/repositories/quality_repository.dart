import '../datasources/quality_remote_datasource.dart';

/// Quality / QMS repository — config + later register APIs.
class QualityRepository {
  QualityRepository({required QualityRemoteDataSource remote}) : _remote = remote;

  final QualityRemoteDataSource _remote;

  Future<Map<String, dynamic>> getConfig() => _remote.getConfig();
}
