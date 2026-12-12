import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failure.dart';
import '../../domain/entities/execution.dart';
import '../../domain/repositories/execution_repository.dart';
import 'execution_state.dart';

class ExecutionCubit extends Cubit<ExecutionState> {
  ExecutionCubit({
    required ExecutionRepository executionRepository,
    this.basePollInterval = const Duration(seconds: 3),
    this.maxBackoffInterval = const Duration(seconds: 15),
  }) : _executionRepository = executionRepository,
       super(const ExecutionInitial());

  final ExecutionRepository _executionRepository;
  final Duration basePollInterval;
  final Duration maxBackoffInterval;

  Timer? _pollTimer;
  bool _isPollInFlight = false;
  bool _isStartInFlight = false;
  String? _activeExecutionId;

  Future<TestExecution?> startExecution(String suiteId) async {
    if (_isStartInFlight || state is ExecutionStarting) {
      return null;
    }
    _isStartInFlight = true;
    emit(const ExecutionStarting());

    final result = await _executionRepository.executeTestSuite(suiteId);
    _isStartInFlight = false;

    if (isClosed) {
      return null;
    }

    if (result.failure != null) {
      emit(ExecutionError(message: result.failure!.message));
      return null;
    }

    final execution = result.execution!;
    _activeExecutionId = execution.id;
    ExecutionUsageInfo? usage;
    if (execution.isCompleted) {
      final usageRes = await _executionRepository.getExecutionUsage(
        execution.id,
      );
      usage = usageRes.usage;
    }

    if (isClosed) {
      return execution;
    }

    emit(
      ExecutionLoaded(
        execution: execution,
        usage: usage,
        isPolling: !execution.isTerminal,
        lastUpdatedAt: DateTime.now(),
      ),
    );

    if (!execution.isTerminal) {
      _scheduleNextPoll(consecutiveFailures: 0);
    }
    return execution;
  }

  Future<void> loadExecution(String executionId) async {
    _cancelPolling();
    _activeExecutionId = executionId;
    emit(const ExecutionLoading());

    final result = await _executionRepository.getExecution(executionId);
    if (isClosed) {
      return;
    }

    if (result.failure != null) {
      emit(ExecutionError(message: result.failure!.message));
      return;
    }

    final execution = result.execution!;
    ExecutionUsageInfo? usage;
    if (execution.isCompleted) {
      final usageRes = await _executionRepository.getExecutionUsage(
        execution.id,
      );
      usage = usageRes.usage;
    }

    if (isClosed) {
      return;
    }

    emit(
      ExecutionLoaded(
        execution: execution,
        usage: usage,
        isPolling: !execution.isTerminal,
        lastUpdatedAt: DateTime.now(),
      ),
    );

    if (!execution.isTerminal) {
      _scheduleNextPoll(consecutiveFailures: 0);
    }
  }

  Future<void> refresh() async {
    final id = _activeExecutionId;
    if (id == null) {
      return;
    }
    await _pollOnce(id, manual: true);
  }

  void _scheduleNextPoll({required int consecutiveFailures}) {
    _pollTimer?.cancel();
    if (isClosed || _activeExecutionId == null) {
      return;
    }

    final multiplier = consecutiveFailures <= 0
        ? 1
        : (1 << consecutiveFailures.clamp(0, 3));
    final rawMs = basePollInterval.inMilliseconds * multiplier;
    final delay = Duration(
      milliseconds: rawMs.clamp(
        basePollInterval.inMilliseconds,
        maxBackoffInterval.inMilliseconds,
      ),
    );

    _pollTimer = Timer(delay, () {
      final id = _activeExecutionId;
      if (!isClosed && id != null) {
        _pollOnce(id);
      }
    });
  }

  Future<void> _pollOnce(String executionId, {bool manual = false}) async {
    if (_isPollInFlight || isClosed) {
      return;
    }
    final current = state;
    if (current is ExecutionLoaded && current.execution.isTerminal && !manual) {
      _cancelPolling();
      return;
    }

    _isPollInFlight = true;
    final result = await _executionRepository.getExecution(executionId);
    _isPollInFlight = false;

    if (isClosed) {
      return;
    }

    if (result.failure != null) {
      final failure = result.failure!;
      if (failure is UnauthorizedFailure || failure is NotFoundFailure) {
        _cancelPolling();
        emit(ExecutionError(message: failure.message));
        return;
      }
      if (current is ExecutionLoaded) {
        final nextFailures = current.consecutivePollFailures + 1;
        emit(
          current.copyWith(
            consecutivePollFailures: nextFailures,
            lastPollError: failure.message,
            isPolling: true,
          ),
        );
        _scheduleNextPoll(consecutiveFailures: nextFailures);
      }
      return;
    }

    final execution = result.execution!;
    ExecutionUsageInfo? usage = current is ExecutionLoaded
        ? current.usage
        : null;
    if (execution.isCompleted && usage == null) {
      final usageRes = await _executionRepository.getExecutionUsage(
        execution.id,
      );
      usage = usageRes.usage;
    }

    if (isClosed) {
      return;
    }

    emit(
      ExecutionLoaded(
        execution: execution,
        usage: usage,
        isPolling: !execution.isTerminal,
        consecutivePollFailures: 0,
        lastUpdatedAt: DateTime.now(),
      ),
    );

    if (execution.isTerminal) {
      _cancelPolling();
    } else {
      _scheduleNextPoll(consecutiveFailures: 0);
    }
  }

  void _cancelPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  @override
  Future<void> close() {
    _cancelPolling();
    return super.close();
  }
}
