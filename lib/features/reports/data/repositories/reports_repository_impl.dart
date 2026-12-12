import 'package:dio/dio.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/repositories/reports_repository.dart';
import '../datasources/reports_remote_datasource.dart';

class ReportsRepositoryImpl implements ReportsRepository {
  ReportsRepositoryImpl({required ReportsRemoteDataSource remoteDataSource})
    : _remoteDataSource = remoteDataSource;

  final ReportsRemoteDataSource _remoteDataSource;

  @override
  Future<FinancialReportResult> getExecutionReport(String executionId) async {
    try {
      final report = await _remoteDataSource.getExecutionReport(executionId);
      return (report: report, failure: null);
    } on DioException catch (e) {
      return (report: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (report: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<BillingAnalysisResult> generateRootCauseAnalysis(
    String executionId,
  ) async {
    try {
      final analysis = await _remoteDataSource.generateRootCauseAnalysis(
        executionId,
      );
      return (analysis: analysis, failure: null);
    } on DioException catch (e) {
      return (analysis: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (analysis: null, failure: UnknownFailure(message: e.toString()));
    }
  }
}
