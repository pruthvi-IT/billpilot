import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/execution.dart';
import '../../domain/repositories/execution_repository.dart';
import '../../domain/repositories/simulation_repository.dart';
import 'execution_history_state.dart';

class ExecutionHistoryCubit extends Cubit<ExecutionHistoryState> {
  ExecutionHistoryCubit({
    required SimulationRepository simulationRepository,
    required ExecutionRepository executionRepository,
  }) : _simulationRepository = simulationRepository,
       _executionRepository = executionRepository,
       super(const ExecutionHistoryInitial());

  final SimulationRepository _simulationRepository;
  final ExecutionRepository _executionRepository;

  Future<void> loadHistory(String suiteId) async {
    if (state is ExecutionHistoryLoading) {
      return;
    }
    emit(const ExecutionHistoryLoading());

    final suiteFuture = _simulationRepository.getTestSuite(suiteId);
    final executionsFuture = _executionRepository.listSuiteExecutions(
      suiteId,
      limit: 50,
      offset: 0,
    );

    final suiteRes = await suiteFuture;
    final execRes = await executionsFuture;

    if (suiteRes.failure != null) {
      emit(ExecutionHistoryError(message: suiteRes.failure!.message));
      return;
    }
    if (execRes.failure != null) {
      emit(ExecutionHistoryError(message: execRes.failure!.message));
      return;
    }

    final executions = execRes.data!.items;
    final completedIds = executions
        .where((e) => e.isCompleted)
        .map((e) => e.id)
        .toList(growable: false);

    final usageMap = <String, ExecutionUsageInfo>{};
    if (completedIds.isNotEmpty) {
      final usageResults = await Future.wait(
        completedIds.map(
          (id) async =>
              (id: id, res: await _executionRepository.getExecutionUsage(id)),
        ),
      );
      for (final entry in usageResults) {
        if (entry.res.usage != null) {
          usageMap[entry.id] = entry.res.usage!;
        }
      }
    }

    emit(
      ExecutionHistoryLoaded(
        suite: suiteRes.suite!,
        executions: executions,
        usageByExecutionId: usageMap,
      ),
    );
  }
}
