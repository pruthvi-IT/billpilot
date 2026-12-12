import '../../../../core/errors/failure.dart';
import '../entities/billing_configuration.dart';
import '../entities/billing_rules.dart';
import '../entities/test_scenario.dart';
import '../entities/test_suite.dart';

typedef TestSuiteResult = ({TestSuite? suite, Failure? failure});
typedef TestSuiteListPageResult = ({
  List<TestSuite>? items,
  int total,
  Failure? failure,
});
typedef PolicyAnalysisCallResult = ({
  PolicyAnalysisResult? result,
  Failure? failure,
});
typedef ScenariosResult = ({List<TestScenario>? scenarios, Failure? failure});
typedef ApprovalResult = ({TestSuiteApproval? approval, Failure? failure});

abstract interface class SimulationRepository {
  Future<TestSuiteListPageResult> listProjectTestSuites(
    String projectId, {
    int limit = 50,
    int offset = 0,
  });

  Future<TestSuiteResult> getTestSuite(String suiteId);

  Future<TestSuiteResult> createTestSuite({
    required String projectId,
    required String name,
    required String billingPolicy,
    required BillingConfiguration proposedConfiguration,
  });

  Future<TestSuiteResult> updateTestSuite({
    required String suiteId,
    String? name,
    String? billingPolicy,
    BillingConfiguration? proposedConfiguration,
  });

  Future<PolicyAnalysisCallResult> analyzeTestSuite(String suiteId);

  Future<ScenariosResult> generateScenarios(String suiteId);

  Future<ScenariosResult> listScenarios(String suiteId);

  Future<ApprovalResult> approveTestSuite(String suiteId);
}
