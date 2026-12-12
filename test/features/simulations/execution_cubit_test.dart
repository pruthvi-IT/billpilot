import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/features/simulations/data/models/execution_model.dart';
import 'package:billpilot/features/simulations/domain/entities/billing_configuration.dart';
import 'package:billpilot/features/simulations/domain/entities/execution.dart';
import 'package:billpilot/features/simulations/domain/entities/test_suite.dart';
import 'package:billpilot/features/simulations/domain/repositories/execution_repository.dart';
import 'package:billpilot/features/simulations/domain/repositories/simulation_repository.dart';
import 'package:billpilot/features/simulations/presentation/cubit/execution_cubit.dart';
import 'package:billpilot/features/simulations/presentation/cubit/execution_history_cubit.dart';
import 'package:billpilot/features/simulations/presentation/cubit/execution_history_state.dart';
import 'package:billpilot/features/simulations/presentation/cubit/execution_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockExecutionRepository extends Mock implements ExecutionRepository {}

class MockSimulationRepository extends Mock implements SimulationRepository {}

TestExecution _exec({String status = 'running'}) {
  return TestExecution(
    id: 'exec-1',
    testSuiteId: 'suite-1',
    status: status,
    inputSnapshot: const {
      'project_id': 'proj-1',
      'test_suite_name': 'CloudDesk Subscription Lifecycle',
      'scenarios': [1, 2, 3],
    },
    stripeTestClockId: 'clock_123',
    stripeCustomerId: 'cus_123',
    stripeSubscriptionId: 'sub_123',
    startedAt: DateTime.utc(2026, 12, 12, 9, 0),
    completedAt: status == 'completed'
        ? DateTime.utc(2026, 12, 12, 9, 5)
        : null,
    createdAt: DateTime.utc(2026, 12, 12, 9, 0),
    updatedAt: DateTime.utc(2026, 12, 12, 9, 5),
  );
}

void main() {
  late MockExecutionRepository execRepo;
  late MockSimulationRepository simRepo;

  setUp(() {
    execRepo = MockExecutionRepository();
    simRepo = MockSimulationRepository();
  });

  test('TestExecutionModel and ExecutionUsageInfoModel parse JSON', () {
    final exec = TestExecutionModel.fromJson({
      'id': 'exec-1',
      'test_suite_id': 'suite-1',
      'status': 'completed',
      'input_snapshot': {'scenarios': []},
      'stripe_test_clock_id': 'clock_1',
      'stripe_customer_id': 'cus_1',
      'stripe_subscription_id': 'sub_1',
      'started_at': '2026-12-12T09:00:00Z',
      'completed_at': '2026-12-12T09:01:00Z',
      'created_at': '2026-12-12T09:00:00Z',
      'updated_at': '2026-12-12T09:01:00Z',
    });
    expect(exec.isCompleted, isTrue);
    expect(exec.durationSeconds, 60);

    final usage = ExecutionUsageInfoModel.fromJson({
      'id': 'u-1',
      'execution_id': 'exec-1',
      'status': 'reported',
      'quantity': 1,
      'unit_price_minor': 200,
      'currency': 'USD',
      'stripe_event_identifier': 'billpilot_exec_exec-1',
      'meter_event_name': 'billingcrash_completed_test_suites',
      'reported_at': '2026-12-12T09:01:05Z',
    });
    expect(usage.unitPriceMinor, 200);
    expect(usage.status, 'reported');
  });

  test(
    'ExecutionCubit polls until terminal and stops polling on close',
    () async {
      var pollCount = 0;
      when(() => execRepo.getExecution('exec-1')).thenAnswer((_) async {
        pollCount++;
        if (pollCount == 1) {
          return (execution: _exec(status: 'running'), failure: null);
        }
        if (pollCount == 2) {
          return (
            execution: null,
            failure: const NetworkFailure(message: 'Temporary timeout'),
          );
        }
        return (execution: _exec(status: 'completed'), failure: null);
      });
      when(() => execRepo.getExecutionUsage('exec-1')).thenAnswer(
        (_) async => (
          usage: const ExecutionUsageInfo(
            id: 'u-1',
            executionId: 'exec-1',
            status: 'reported',
            quantity: 1,
            unitPriceMinor: 200,
            currency: 'USD',
            stripeEventIdentifier: 'ev-1',
            meterEventName: 'billingcrash_completed_test_suites',
          ),
          failure: null,
        ),
      );

      final cubit = ExecutionCubit(
        executionRepository: execRepo,
        basePollInterval: const Duration(milliseconds: 20),
        maxBackoffInterval: const Duration(milliseconds: 40),
      );

      await cubit.loadExecution('exec-1');
      expect((cubit.state as ExecutionLoaded).isPolling, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 160));
      final finalState = cubit.state as ExecutionLoaded;
      expect(finalState.execution.isCompleted, isTrue);
      expect(finalState.isPolling, isFalse);
      expect(finalState.usage?.status, 'reported');

      await cubit.close();
    },
  );

  test('ExecutionHistoryCubit loads suite, executions, and usage', () async {
    when(() => simRepo.getTestSuite('suite-1')).thenAnswer(
      (_) async => (
        suite: TestSuite(
          id: 'suite-1',
          projectId: 'proj-1',
          name: 'CloudDesk Suite',
          billingPolicy: 'Policy',
          proposedConfiguration: BillingConfiguration.cloudDeskDefault,
          status: 'approved',
          createdAt: DateTime.utc(2026, 12, 12),
          updatedAt: DateTime.utc(2026, 12, 12),
        ),
        failure: null,
      ),
    );
    when(
      () => execRepo.listSuiteExecutions('suite-1', limit: 50, offset: 0),
    ).thenAnswer(
      (_) async => (
        data: PaginatedExecutions(
          items: [_exec(status: 'completed')],
          total: 1,
          limit: 50,
          offset: 0,
        ),
        failure: null,
      ),
    );
    when(() => execRepo.getExecutionUsage('exec-1')).thenAnswer(
      (_) async =>
          (usage: null, failure: const NotFoundFailure(message: '404')),
    );

    final cubit = ExecutionHistoryCubit(
      simulationRepository: simRepo,
      executionRepository: execRepo,
    );
    await cubit.loadHistory('suite-1');
    expect(cubit.state, isA<ExecutionHistoryLoaded>());
    final loaded = cubit.state as ExecutionHistoryLoaded;
    expect(loaded.executions.length, 1);
    await cubit.close();
  });
}
