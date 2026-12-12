import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../projects/domain/repositories/projects_repository.dart';
import '../../../simulations/domain/repositories/execution_repository.dart';
import '../../../simulations/domain/repositories/simulation_repository.dart';
import '../../domain/entities/financial_report.dart';
import '../../domain/repositories/reports_repository.dart';
import 'reports_state.dart';

class ReportsCubit extends Cubit<ReportsState> {
  ReportsCubit({
    required ProjectsRepository projectsRepository,
    required SimulationRepository simulationRepository,
    required ExecutionRepository executionRepository,
    required ReportsRepository reportsRepository,
  }) : _projectsRepository = projectsRepository,
       _simulationRepository = simulationRepository,
       _executionRepository = executionRepository,
       _reportsRepository = reportsRepository,
       super(const ReportsInitial());

  final ProjectsRepository _projectsRepository;
  final SimulationRepository _simulationRepository;
  final ExecutionRepository _executionRepository;
  final ReportsRepository _reportsRepository;

  Future<void> loadReports({bool isRefresh = false}) async {
    if (state is ReportsLoading || state is ReportsRefreshing) {
      return;
    }

    final previous = state is ReportsLoaded ? state as ReportsLoaded : null;
    if (isRefresh && previous != null) {
      emit(ReportsRefreshing(previous: previous));
    } else {
      emit(const ReportsLoading());
    }

    final projectsRes = await _projectsRepository.listProjects(
      limit: 100,
      offset: 0,
    );
    if (isClosed) {
      return;
    }
    if (projectsRes.failure != null) {
      if (isRefresh && previous != null) {
        emit(
          ReportsLoaded(
            items: previous.items,
            projects: previous.projects,
            selectedProjectId: previous.selectedProjectId,
            selectedOutcome: previous.selectedOutcome,
            searchQuery: previous.searchQuery,
            refreshErrorMessage: projectsRes.failure!.message,
          ),
        );
        return;
      }
      emit(ReportsError(message: projectsRes.failure!.message));
      return;
    }

    final projects = projectsRes.data!.items;
    if (projects.isEmpty) {
      emit(const ReportsEmpty());
      return;
    }

    final suitesByProject = await Future.wait(
      projects.map(
        (p) async => (
          project: p,
          res: await _simulationRepository.listProjectTestSuites(
            p.id,
            limit: 100,
            offset: 0,
          ),
        ),
      ),
    );

    final suiteRefs =
        <({String projectId, String projectName, String suiteId})>[];
    for (final entry in suitesByProject) {
      for (final suite in entry.res.items ?? const []) {
        suiteRefs.add((
          projectId: entry.project.id,
          projectName: entry.project.name,
          suiteId: suite.id,
        ));
      }
    }

    final execLists = await Future.wait(
      suiteRefs.map(
        (ref) async => (
          ref: ref,
          res: await _executionRepository.listSuiteExecutions(
            ref.suiteId,
            limit: 50,
            offset: 0,
          ),
        ),
      ),
    );

    final completedExecs =
        <
          ({
            String projectId,
            String projectName,
            String suiteId,
            String executionId,
            DateTime executedAt,
          })
        >[];
    for (final entry in execLists) {
      for (final exec in entry.res.data?.items ?? const []) {
        if (exec.isCompleted) {
          completedExecs.add((
            projectId: entry.ref.projectId,
            projectName: entry.ref.projectName,
            suiteId: entry.ref.suiteId,
            executionId: exec.id,
            executedAt: exec.completedAt ?? exec.createdAt,
          ));
        }
      }
    }

    if (completedExecs.isEmpty) {
      emit(const ReportsEmpty());
      return;
    }

    final reportResults = await Future.wait(
      completedExecs.map(
        (item) async => (
          meta: item,
          res: await _reportsRepository.getExecutionReport(item.executionId),
        ),
      ),
    );

    if (isClosed) {
      return;
    }

    final loadedItems = <ReportListingItem>[];
    for (final entry in reportResults) {
      if (entry.res.report != null) {
        loadedItems.add(
          ReportListingItem(
            projectId: entry.meta.projectId,
            projectName: entry.meta.projectName,
            testSuiteId: entry.meta.suiteId,
            report: entry.res.report!,
            executedAt: entry.meta.executedAt,
          ),
        );
      }
    }

    loadedItems.sort((a, b) => b.executedAt.compareTo(a.executedAt));

    if (loadedItems.isEmpty) {
      emit(const ReportsEmpty());
      return;
    }

    emit(
      ReportsLoaded(
        items: loadedItems,
        projects: projects,
        selectedProjectId: previous?.selectedProjectId,
        selectedOutcome: previous?.selectedOutcome,
        searchQuery: previous?.searchQuery ?? '',
      ),
    );
  }

  Future<void> refresh() => loadReports(isRefresh: true);

  void setProjectFilter(String? projectId) {
    final current = state;
    if (current is ReportsLoaded) {
      emit(
        ReportsLoaded(
          items: current.items,
          projects: current.projects,
          selectedProjectId: projectId,
          selectedOutcome: current.selectedOutcome,
          searchQuery: current.searchQuery,
        ),
      );
    }
  }

  void setOutcomeFilter(String? outcome) {
    final current = state;
    if (current is ReportsLoaded) {
      emit(
        ReportsLoaded(
          items: current.items,
          projects: current.projects,
          selectedProjectId: current.selectedProjectId,
          selectedOutcome: outcome,
          searchQuery: current.searchQuery,
        ),
      );
    }
  }

  void setSearchQuery(String query) {
    final current = state;
    if (current is ReportsLoaded) {
      emit(
        ReportsLoaded(
          items: current.items,
          projects: current.projects,
          selectedProjectId: current.selectedProjectId,
          selectedOutcome: current.selectedOutcome,
          searchQuery: query,
        ),
      );
    }
  }
}
