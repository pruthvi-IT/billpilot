import '../../../../core/errors/failure.dart';
import '../entities/execution.dart';

typedef ExecutionResult = ({TestExecution? execution, Failure? failure});
typedef ExecutionListResult = ({PaginatedExecutions? data, Failure? failure});
typedef ExecutionUsageResult = ({ExecutionUsageInfo? usage, Failure? failure});

abstract interface class ExecutionRepository {
  Future<ExecutionResult> executeTestSuite(String suiteId);

  Future<ExecutionResult> getExecution(String executionId);

  Future<ExecutionListResult> listSuiteExecutions(
    String suiteId, {
    int limit = 20,
    int offset = 0,
  });

  Future<ExecutionUsageResult> getExecutionUsage(String executionId);
}
