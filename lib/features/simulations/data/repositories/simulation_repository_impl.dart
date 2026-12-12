import 'package:dio/dio.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/billing_configuration.dart';
import '../../domain/repositories/simulation_repository.dart';
import '../datasources/simulation_remote_datasource.dart';

class SimulationRepositoryImpl implements SimulationRepository {
  SimulationRepositoryImpl({
    required SimulationRemoteDataSource remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  final SimulationRemoteDataSource _remoteDataSource;

  @override
  Future<TestSuiteListPageResult> listProjectTestSuites(
    String projectId, {
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final result = await _remoteDataSource.listProjectTestSuites(
        projectId,
        limit: limit,
        offset: offset,
      );
      return (items: result.items, total: result.total, failure: null);
    } on DioException catch (e) {
      return (items: null, total: 0, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (
        items: null,
        total: 0,
        failure: UnknownFailure(message: e.toString()),
      );
    }
  }

  @override
  Future<TestSuiteResult> getTestSuite(String suiteId) async {
    try {
      final suite = await _remoteDataSource.getTestSuite(suiteId);
      return (suite: suite, failure: null);
    } on DioException catch (e) {
      return (suite: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (suite: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<TestSuiteResult> createTestSuite({
    required String projectId,
    required String name,
    required String billingPolicy,
    required BillingConfiguration proposedConfiguration,
  }) async {
    try {
      final suite = await _remoteDataSource.createTestSuite(
        projectId: projectId,
        name: name,
        billingPolicy: billingPolicy,
        proposedConfiguration: proposedConfiguration,
      );
      return (suite: suite, failure: null);
    } on DioException catch (e) {
      return (suite: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (suite: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<TestSuiteResult> updateTestSuite({
    required String suiteId,
    String? name,
    String? billingPolicy,
    BillingConfiguration? proposedConfiguration,
  }) async {
    try {
      final suite = await _remoteDataSource.updateTestSuite(
        suiteId: suiteId,
        name: name,
        billingPolicy: billingPolicy,
        proposedConfiguration: proposedConfiguration,
      );
      return (suite: suite, failure: null);
    } on DioException catch (e) {
      return (suite: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (suite: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<PolicyAnalysisCallResult> analyzeTestSuite(String suiteId) async {
    try {
      final result = await _remoteDataSource.analyzeTestSuite(suiteId);
      return (result: result, failure: null);
    } on DioException catch (e) {
      return (result: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (result: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ScenariosResult> generateScenarios(String suiteId) async {
    try {
      final scenarios = await _remoteDataSource.generateScenarios(suiteId);
      return (scenarios: scenarios, failure: null);
    } on DioException catch (e) {
      return (scenarios: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (scenarios: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ScenariosResult> listScenarios(String suiteId) async {
    try {
      final scenarios = await _remoteDataSource.listScenarios(suiteId);
      return (scenarios: scenarios, failure: null);
    } on DioException catch (e) {
      return (scenarios: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (scenarios: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ApprovalResult> approveTestSuite(String suiteId) async {
    try {
      final approval = await _remoteDataSource.approveTestSuite(suiteId);
      return (approval: approval, failure: null);
    } on DioException catch (e) {
      return (approval: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (approval: null, failure: UnknownFailure(message: e.toString()));
    }
  }
}
