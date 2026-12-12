import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/project.dart';
import '../../domain/repositories/projects_repository.dart';
import 'projects_state.dart';

class ProjectsCubit extends Cubit<ProjectsState> {
  ProjectsCubit({
    required ProjectsRepository projectsRepository,
    this.pageSize = 20,
  }) : _projectsRepository = projectsRepository,
       super(const ProjectsInitial());

  final ProjectsRepository _projectsRepository;
  final int pageSize;

  Future<void> loadProjects({int offset = 0, bool isRefresh = false}) async {
    if (state is ProjectsLoading || state is ProjectsRefreshing) {
      return;
    }

    final (
      PaginatedProjects? previousPage,
      String searchQuery,
    ) = switch (state) {
      ProjectsLoaded(:final page, :final searchQuery) => (page, searchQuery),
      _ => (null, ''),
    };

    if (isRefresh && previousPage != null) {
      emit(
        ProjectsRefreshing(
          previousPage: previousPage,
          searchQuery: searchQuery,
        ),
      );
    } else {
      emit(const ProjectsLoading());
    }

    final result = await _projectsRepository.listProjects(
      limit: pageSize,
      offset: offset,
    );

    if (result.failure != null) {
      if (isRefresh && previousPage != null) {
        emit(
          ProjectsLoaded(
            page: previousPage,
            searchQuery: searchQuery,
            refreshErrorMessage: result.failure!.message,
          ),
        );
        return;
      }
      emit(ProjectsError(message: result.failure!.message));
      return;
    }

    final page = result.data!;
    if (page.total == 0 && page.items.isEmpty) {
      emit(const ProjectsEmpty());
    } else {
      emit(ProjectsLoaded(page: page, searchQuery: searchQuery));
    }
  }

  Future<void> refresh() {
    final offset = switch (state) {
      ProjectsLoaded(:final page) => page.offset,
      _ => 0,
    };
    return loadProjects(offset: offset, isRefresh: true);
  }

  Future<void> nextPage() async {
    final current = state;
    if (current is ProjectsLoaded && current.page.hasNextPage) {
      await loadProjects(offset: current.page.offset + current.page.limit);
    }
  }

  Future<void> previousPage() async {
    final current = state;
    if (current is ProjectsLoaded && current.page.hasPreviousPage) {
      final prevOffset = (current.page.offset - current.page.limit).clamp(
        0,
        current.page.offset,
      );
      await loadProjects(offset: prevOffset);
    }
  }

  void updateSearchQuery(String query) {
    final current = state;
    if (current is ProjectsLoaded) {
      emit(
        ProjectsLoaded(
          page: current.page,
          searchQuery: query,
          refreshErrorMessage: null,
        ),
      );
    }
  }
}
