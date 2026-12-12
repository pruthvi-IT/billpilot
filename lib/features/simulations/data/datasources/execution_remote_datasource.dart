import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../models/execution_model.dart';

abstract interface class ExecutionRemoteDataSource {
  Future<TestExecutionModel> executeTestSuite(String suiteId);

  Future<TestExecutionModel> getExecution(String executionId);

  Future<PaginatedExecutionsModel> listSuiteExecutions(
    String suiteId, {
    int limit = 20,
    int offset = 0,
  });

  Future<ExecutionUsageInfoModel> getExecutionUsage(String executionId);
}

class ExecutionRemoteDataSourceImpl implements ExecutionRemoteDataSource {
  ExecutionRemoteDataSourceImpl({required Dio dio}) : _dio = dio;

  final Dio _dio;

  @override
  Future<TestExecutionModel> executeTestSuite(String suiteId) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.executeTestSuite(suiteId),
      options: Options(receiveTimeout: const Duration(seconds: 120)),
    );
    return TestExecutionModel.fromJson(response.data!);
  }

  @override
  Future<TestExecutionModel> getExecution(String executionId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.executionById(executionId),
    );
    return TestExecutionModel.fromJson(response.data!);
  }

  @override
  Future<PaginatedExecutionsModel> listSuiteExecutions(
    String suiteId, {
    int limit = 20,
    int offset = 0,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.testSuiteExecutions(suiteId),
      queryParameters: {'limit': limit, 'offset': offset},
    );
    return PaginatedExecutionsModel.fromJson(response.data!);
  }

  @override
  Future<ExecutionUsageInfoModel> getExecutionUsage(String executionId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.executionUsage(executionId),
    );
    return ExecutionUsageInfoModel.fromJson(response.data!);
  }
}
