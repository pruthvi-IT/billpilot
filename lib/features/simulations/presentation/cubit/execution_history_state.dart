import 'package:equatable/equatable.dart';

import '../../domain/entities/execution.dart';
import '../../domain/entities/test_suite.dart';

sealed class ExecutionHistoryState extends Equatable {
  const ExecutionHistoryState();

  @override
  List<Object?> get props => [];
}

final class ExecutionHistoryInitial extends ExecutionHistoryState {
  const ExecutionHistoryInitial();
}

final class ExecutionHistoryLoading extends ExecutionHistoryState {
  const ExecutionHistoryLoading();
}

final class ExecutionHistoryLoaded extends ExecutionHistoryState {
  const ExecutionHistoryLoaded({
    required this.suite,
    required this.executions,
    this.usageByExecutionId = const {},
  });

  final TestSuite suite;
  final List<TestExecution> executions;
  final Map<String, ExecutionUsageInfo> usageByExecutionId;

  @override
  List<Object?> get props => [suite, executions, usageByExecutionId];
}

final class ExecutionHistoryError extends ExecutionHistoryState {
  const ExecutionHistoryError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
