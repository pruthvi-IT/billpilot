import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../projects/domain/repositories/projects_repository.dart';
import '../../domain/entities/test_suite.dart';
import '../../domain/repositories/simulation_repository.dart';
import 'simulations_state.dart';

class SimulationsCubit extends Cubit<SimulationsState> {
  SimulationsCubit({
    required ProjectsRepository projectsRepository,
    required SimulationRepository simulationRepository,
  }) : _projectsRepository = projectsRepository,
       _simulationRepository = simulationRepository,
       super(const SimulationsInitial());

  final ProjectsRepository _projectsRepository;
  final SimulationRepository _simulationRepository;

  Future<void> loadSimulations({bool isRefresh = false}) async {
    if (state is SimulationsLoading || state is SimulationsRefreshing) {
      return;
    }

    final previous = switch (state) {
      SimulationsLoaded s => s,
      _ => null,
    };

    if (isRefresh && previous != null) {
      emit(SimulationsRefreshing(previous: previous));
    } else {
      emit(const SimulationsLoading());
    }

    final projectsResult = await _projectsRepository.listProjects(
      limit: 100,
      offset: 0,
    );
    if (projectsResult.failure != null) {
      if (isRefresh && previous != null) {
        emit(
          SimulationsLoaded(
            items: previous.items,
            projects: previous.projects,
            selectedProjectId: previous.selectedProjectId,
            selectedStatus: previous.selectedStatus,
            searchQuery: previous.searchQuery,
            refreshErrorMessage: projectsResult.failure!.message,
          ),
        );
        return;
      }
      emit(SimulationsError(message: projectsResult.failure!.message));
      return;
    }

    final projects = projectsResult.data!.items;
    if (projects.isEmpty) {
      emit(const SimulationsEmpty(projects: []));
      return;
    }

    final suiteFutures = projects.map(
      (project) async => (
        project: project,
        result: await _simulationRepository.listProjectTestSuites(
          project.id,
          limit: 100,
          offset: 0,
        ),
      ),
    );
    final responses = await Future.wait(suiteFutures);

    final allItems = <TestSuiteListItem>[];
    String? partialFailure;
    for (final entry in responses) {
      if (entry.result.failure != null) {
        partialFailure ??= entry.result.failure!.message;
        continue;
      }
      for (final suite in entry.result.items!) {
        allItems.add(
          TestSuiteListItem(suite: suite, projectName: entry.project.name),
        );
      }
    }

    if (allItems.isEmpty && partialFailure != null) {
      emit(SimulationsError(message: partialFailure));
      return;
    }

    allItems.sort((a, b) => b.suite.updatedAt.compareTo(a.suite.updatedAt));

    if (allItems.isEmpty) {
      emit(SimulationsEmpty(projects: projects));
      return;
    }

    emit(
      SimulationsLoaded(
        items: allItems,
        projects: projects,
        selectedProjectId: previous?.selectedProjectId,
        selectedStatus: previous?.selectedStatus,
        searchQuery: previous?.searchQuery ?? '',
        refreshErrorMessage: partialFailure,
      ),
    );
  }

  Future<void> refresh() => loadSimulations(isRefresh: true);

  void setProjectFilter(String? projectId) {
    final current = state;
    if (current is SimulationsLoaded) {
      emit(
        SimulationsLoaded(
          items: current.items,
          projects: current.projects,
          selectedProjectId: projectId,
          selectedStatus: current.selectedStatus,
          searchQuery: current.searchQuery,
        ),
      );
    }
  }

  void setStatusFilter(String? status) {
    final current = state;
    if (current is SimulationsLoaded) {
      emit(
        SimulationsLoaded(
          items: current.items,
          projects: current.projects,
          selectedProjectId: current.selectedProjectId,
          selectedStatus: status,
          searchQuery: current.searchQuery,
        ),
      );
    }
  }

  void setSearchQuery(String query) {
    final current = state;
    if (current is SimulationsLoaded) {
      emit(
        SimulationsLoaded(
          items: current.items,
          projects: current.projects,
          selectedProjectId: current.selectedProjectId,
          selectedStatus: current.selectedStatus,
          searchQuery: query,
        ),
      );
    }
  }
}
