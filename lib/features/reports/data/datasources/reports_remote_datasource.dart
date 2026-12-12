import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../models/financial_report_model.dart';

abstract interface class ReportsRemoteDataSource {
  Future<ExecutionFinancialReportModel> getExecutionReport(String executionId);

  Future<BillingAnalysisItemModel> generateRootCauseAnalysis(
    String executionId,
  );
}

class ReportsRemoteDataSourceImpl implements ReportsRemoteDataSource {
  ReportsRemoteDataSourceImpl({required Dio dio}) : _dio = dio;

  final Dio _dio;

  @override
  Future<ExecutionFinancialReportModel> getExecutionReport(
    String executionId,
  ) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.executionReport(executionId),
    );
    return ExecutionFinancialReportModel.fromJson(response.data!);
  }

  @override
  Future<BillingAnalysisItemModel> generateRootCauseAnalysis(
    String executionId,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.executionAnalyses(executionId),
    );
    return BillingAnalysisItemModel.fromJson(response.data!);
  }
}
