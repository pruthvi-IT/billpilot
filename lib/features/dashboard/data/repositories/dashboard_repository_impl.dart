import 'package:dio/dio.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../datasources/dashboard_remote_data_source.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  DashboardRepositoryImpl({required DashboardRemoteDataSource remoteDataSource})
    : _remoteDataSource = remoteDataSource;

  final DashboardRemoteDataSource _remoteDataSource;

  @override
  Future<DashboardResult> getDashboardSummary() async {
    try {
      final summary = await _remoteDataSource.getDashboardSummary();
      return (summary: summary, failure: null);
    } on DioException catch (e) {
      return (summary: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (summary: null, failure: UnknownFailure(message: e.toString()));
    }
  }
}
