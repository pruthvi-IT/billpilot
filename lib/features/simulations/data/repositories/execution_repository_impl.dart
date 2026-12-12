import 'package:dio/dio.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/repositories/execution_repository.dart';
import '../datasources/execution_remote_datasource.dart';

class ExecutionRepositoryImpl implements ExecutionRepository {
  ExecutionRepositoryImpl({required ExecutionRemoteDataSource remoteDataSource})
    : _remoteDataSource = remoteDataSource;

  final ExecutionRemoteDataSource _remoteDataSource;

  @override
  Future<ExecutionResult> executeTestSuite(String suiteId) async {
    try {
      final execution = await _remoteDataSource.executeTestSuite(suiteId);
      return (execution: execution, failure: null);
    } on DioException catch (e) {
      return (execution: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (execution: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ExecutionResult> getExecution(String executionId) async {
    try {
      final execution = await _remoteDataSource.getExecution(executionId);
      return (execution: execution, failure: null);
    } on DioException catch (e) {
      return (execution: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (execution: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ExecutionListResult> listSuiteExecutions(
    String suiteId, {
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final data = await _remoteDataSource.listSuiteExecutions(
        suiteId,
        limit: limit,
        offset: offset,
      );
      return (data: data, failure: null);
    } on DioException catch (e) {
      return (data: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (data: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ExecutionUsageResult> getExecutionUsage(String executionId) async {
    try {
      final usage = await _remoteDataSource.getExecutionUsage(executionId);
      return (usage: usage, failure: null);
    } on DioException catch (e) {
      return (usage: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (usage: null, failure: UnknownFailure(message: e.toString()));
    }
  }
}
