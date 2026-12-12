import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../domain/entities/billing_configuration.dart';
import '../models/billing_configuration_model.dart';
import '../models/billing_rules_model.dart';
import '../models/test_scenario_model.dart';
import '../models/test_suite_model.dart';

abstract interface class SimulationRemoteDataSource {
  Future<({List<TestSuiteModel> items, int total})> listProjectTestSuites(
    String projectId, {
    int limit = 50,
    int offset = 0,
  });

  Future<TestSuiteModel> getTestSuite(String suiteId);

  Future<TestSuiteModel> createTestSuite({
    required String projectId,
    required String name,
    required String billingPolicy,
    required BillingConfiguration proposedConfiguration,
  });

  Future<TestSuiteModel> updateTestSuite({
    required String suiteId,
    String? name,
    String? billingPolicy,
    BillingConfiguration? proposedConfiguration,
  });

  Future<PolicyAnalysisResultModel> analyzeTestSuite(String suiteId);

  Future<List<TestScenarioModel>> generateScenarios(String suiteId);

  Future<List<TestScenarioModel>> listScenarios(String suiteId);

  Future<TestSuiteApprovalModel> approveTestSuite(String suiteId);
}

class SimulationRemoteDataSourceImpl implements SimulationRemoteDataSource {
  SimulationRemoteDataSourceImpl({required Dio dio}) : _dio = dio;

  final Dio _dio;

  @override
  Future<({List<TestSuiteModel> items, int total})> listProjectTestSuites(
    String projectId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.projectTestSuites(projectId),
      queryParameters: {'limit': limit, 'offset': offset},
    );
    final data = response.data!;
    final items = (data['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(TestSuiteModel.fromJson)
        .toList(growable: false);
    final total = (data['total'] as num?)?.toInt() ?? items.length;
    return (items: items, total: total);
  }

  @override
  Future<TestSuiteModel> getTestSuite(String suiteId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.testSuiteById(suiteId),
    );
    return TestSuiteModel.fromJson(response.data!);
  }

  @override
  Future<TestSuiteModel> createTestSuite({
    required String projectId,
    required String name,
    required String billingPolicy,
    required BillingConfiguration proposedConfiguration,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.projectTestSuites(projectId),
      data: <String, dynamic>{
        'name': name,
        'billing_policy': billingPolicy,
        'proposed_configuration': BillingConfigurationModel.fromEntity(
          proposedConfiguration,
        ).toJson(),
      },
    );
    return TestSuiteModel.fromJson(response.data!);
  }

  @override
  Future<TestSuiteModel> updateTestSuite({
    required String suiteId,
    String? name,
    String? billingPolicy,
    BillingConfiguration? proposedConfiguration,
  }) async {
    final payload = <String, dynamic>{
      'name': ?name,
      'billing_policy': ?billingPolicy,
      if (proposedConfiguration != null)
        'proposed_configuration': BillingConfigurationModel.fromEntity(
          proposedConfiguration,
        ).toJson(),
    };
    final response = await _dio.patch<Map<String, dynamic>>(
      ApiEndpoints.testSuiteById(suiteId),
      data: payload,
    );
    return TestSuiteModel.fromJson(response.data!);
  }

  @override
  Future<PolicyAnalysisResultModel> analyzeTestSuite(String suiteId) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.analyzeTestSuite(suiteId),
    );
    return PolicyAnalysisResultModel.fromJson(response.data!);
  }

  @override
  Future<List<TestScenarioModel>> generateScenarios(String suiteId) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.generateScenarios(suiteId),
    );
    final scenariosJson =
        (response.data!['scenarios'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();
    return scenariosJson
        .map(TestScenarioModel.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<TestScenarioModel>> listScenarios(String suiteId) async {
    final response = await _dio.get<List<dynamic>>(
      ApiEndpoints.testSuiteScenarios(suiteId),
    );
    final scenariosJson = (response.data ?? const [])
        .cast<Map<String, dynamic>>();
    return scenariosJson
        .map(TestScenarioModel.fromJson)
        .toList(growable: false);
  }

  @override
  Future<TestSuiteApprovalModel> approveTestSuite(String suiteId) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.approveTestSuite(suiteId),
    );
    return TestSuiteApprovalModel.fromJson(response.data!);
  }
}
