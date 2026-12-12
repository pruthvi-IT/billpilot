import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/projects_repository.dart';
import 'project_details_state.dart';

class ProjectDetailsCubit extends Cubit<ProjectDetailsState> {
  ProjectDetailsCubit({required ProjectsRepository projectsRepository})
    : _projectsRepository = projectsRepository,
      super(const ProjectDetailsInitial());

  final ProjectsRepository _projectsRepository;

  Future<void> loadProject(String projectId, {bool isRefresh = false}) async {
    final current = state;
    if (current is ProjectDetailsLoading ||
        (current is ProjectDetailsLoaded && current.isRefreshing)) {
      return;
    }

    if (isRefresh && current is ProjectDetailsLoaded) {
      emit(
        ProjectDetailsLoaded(
          project: current.project,
          testSuites: current.testSuites,
          suitesErrorMessage: current.suitesErrorMessage,
          isRefreshing: true,
        ),
      );
    } else {
      emit(const ProjectDetailsLoading());
    }

    final projectFuture = _projectsRepository.getProject(projectId);
    final suitesFuture = _projectsRepository.listProjectTestSuites(
      projectId,
      limit: 50,
      offset: 0,
    );

    final projectResult = await projectFuture;
    final suitesResult = await suitesFuture;

    if (projectResult.failure != null) {
      emit(ProjectDetailsError(message: projectResult.failure!.message));
      return;
    }

    emit(
      ProjectDetailsLoaded(
        project: projectResult.project!,
        testSuites: suitesResult.data?.items ?? const [],
        suitesErrorMessage: suitesResult.failure?.message,
        isRefreshing: false,
      ),
    );
  }
}
