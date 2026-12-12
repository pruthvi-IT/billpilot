import 'package:equatable/equatable.dart';

import '../../domain/entities/execution.dart';

sealed class ExecutionState extends Equatable {
  const ExecutionState();

  @override
  List<Object?> get props => [];
}

final class ExecutionInitial extends ExecutionState {
  const ExecutionInitial();
}

final class ExecutionLoading extends ExecutionState {
  const ExecutionLoading();
}

final class ExecutionStarting extends ExecutionState {
  const ExecutionStarting();
}

final class ExecutionLoaded extends ExecutionState {
  const ExecutionLoaded({
    required this.execution,
    this.usage,
    this.isPolling = false,
    this.consecutivePollFailures = 0,
    this.lastPollError,
    this.lastUpdatedAt,
  });

  final TestExecution execution;
  final ExecutionUsageInfo? usage;
  final bool isPolling;
  final int consecutivePollFailures;
  final String? lastPollError;
  final DateTime? lastUpdatedAt;

  ExecutionLoaded copyWith({
    TestExecution? execution,
    ExecutionUsageInfo? usage,
    bool? isPolling,
    int? consecutivePollFailures,
    String? lastPollError,
    bool clearPollError = false,
    DateTime? lastUpdatedAt,
  }) {
    return ExecutionLoaded(
      execution: execution ?? this.execution,
      usage: usage ?? this.usage,
      isPolling: isPolling ?? this.isPolling,
      consecutivePollFailures:
          consecutivePollFailures ?? this.consecutivePollFailures,
      lastPollError: clearPollError
          ? null
          : (lastPollError ?? this.lastPollError),
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
    );
  }

  @override
  List<Object?> get props => [
    execution,
    usage,
    isPolling,
    consecutivePollFailures,
    lastPollError,
    lastUpdatedAt,
  ];
}

final class ExecutionError extends ExecutionState {
  const ExecutionError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
