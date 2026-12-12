import 'dart:async';

import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/features/simulations/domain/entities/execution.dart';
import 'package:billpilot/features/simulations/domain/repositories/execution_repository.dart';
import 'package:billpilot/features/simulations/presentation/cubit/execution_cubit.dart';
import 'package:billpilot/features/simulations/presentation/cubit/execution_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockExecutionRepository extends Mock implements ExecutionRepository {}

TestExecution _makeExecution({
  String id = 'exec-1',
  String status = 'queued',
  String? currentStage,
  String? errorMessage,
}) {
  final now = DateTime.utc(2026, 12, 12, 10, 0);
  return TestExecution(
    id: id,
    testSuiteId: 'suite-1',
    status: status,
    currentStage: currentStage,
    errorMessage: errorMessage,
    inputSnapshot: const {'test_suite_name': 'CloudDesk Suite'},
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late MockExecutionRepository repo;

  setUp(() {
    repo = MockExecutionRepository();
  });

  test(
    'startExecution handles queued 202, polls through running to completed, and stops',
    () async {
      final queued = _makeExecution(status: 'queued', currentStage: 'queued');
      final running = _makeExecution(
        status: 'running',
        currentStage: 'advancing_first_paid',
      );
      final completed = _makeExecution(
        status: 'completed',
        currentStage: 'completed',
      );

      when(
        () => repo.executeTestSuite('suite-1'),
      ).thenAnswer((_) async => (execution: queued, failure: null));
      var pollCount = 0;
      when(() => repo.getExecution('exec-1')).thenAnswer((_) async {
        pollCount++;
        if (pollCount == 1) {
          return (execution: running, failure: null);
        }
        return (execution: completed, failure: null);
      });
      when(
        () => repo.getExecutionUsage('exec-1'),
      ).thenAnswer((_) async => (usage: null, failure: null));

      final cubit = ExecutionCubit(
        executionRepository: repo,
        basePollInterval: const Duration(milliseconds: 15),
        maxBackoffInterval: const Duration(milliseconds: 40),
      );
      addTearDown(cubit.close);

      final started = await cubit.startExecution('suite-1');
      expect(started?.status, 'queued');
      expect(cubit.state, isA<ExecutionLoaded>());
      expect((cubit.state as ExecutionLoaded).isPolling, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(cubit.state, isA<ExecutionLoaded>());
      final finalState = cubit.state as ExecutionLoaded;
      expect(finalState.execution.isCompleted, isTrue);
      expect(finalState.isPolling, isFalse);
      expect(pollCount, 2);

      // Ensure polling stopped after terminal state.
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(pollCount, 2);
    },
  );

  test(
    'polling recovers from temporary network failure and stops on failed status',
    () async {
      final running = _makeExecution(status: 'running');
      final failed = _makeExecution(
        status: 'failed',
        currentStage: 'failed',
        errorMessage: 'Stripe config invalid',
      );

      var calls = 0;
      when(() => repo.getExecution('exec-1')).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          return (execution: running, failure: null);
        }
        if (calls == 2) {
          return (
            execution: null,
            failure: const NetworkFailure(message: 'Temporary timeout'),
          );
        }
        return (execution: failed, failure: null);
      });

      final cubit = ExecutionCubit(
        executionRepository: repo,
        basePollInterval: const Duration(milliseconds: 15),
        maxBackoffInterval: const Duration(milliseconds: 30),
      );
      addTearDown(cubit.close);

      await cubit.loadExecution('exec-1');
      await Future<void>.delayed(const Duration(milliseconds: 120));

      final state = cubit.state as ExecutionLoaded;
      expect(state.execution.status, 'failed');
      expect(state.execution.errorMessage, 'Stripe config invalid');
      expect(state.isPolling, isFalse);
      expect(calls, 3);
    },
  );

  test(
    'prevents duplicate startExecution submissions while in flight',
    () async {
      final completer =
          Completer<({TestExecution? execution, Failure? failure})>();
      when(
        () => repo.executeTestSuite('suite-1'),
      ).thenAnswer((_) => completer.future);

      final cubit = ExecutionCubit(executionRepository: repo);
      addTearDown(cubit.close);

      final firstFuture = cubit.startExecution('suite-1');
      final duplicateResult = await cubit.startExecution('suite-1');

      expect(duplicateResult, isNull);
      verify(() => repo.executeTestSuite('suite-1')).called(1);

      completer.complete((
        execution: _makeExecution(status: 'queued'),
        failure: null,
      ));
      await firstFuture;
    },
  );

  test('closing cubit cancels active polling timer', () async {
    when(() => repo.getExecution('exec-1')).thenAnswer(
      (_) async =>
          (execution: _makeExecution(status: 'running'), failure: null),
    );

    final cubit = ExecutionCubit(
      executionRepository: repo,
      basePollInterval: const Duration(milliseconds: 20),
    );

    await cubit.loadExecution('exec-1');
    await cubit.close();

    await Future<void>.delayed(const Duration(milliseconds: 60));
    verify(() => repo.getExecution('exec-1')).called(1);
  });
}
