import 'package:equatable/equatable.dart';

import '../../domain/entities/project.dart';

sealed class ProjectsState extends Equatable {
  const ProjectsState();

  @override
  List<Object?> get props => [];
}

final class ProjectsInitial extends ProjectsState {
  const ProjectsInitial();
}

final class ProjectsLoading extends ProjectsState {
  const ProjectsLoading();
}

final class ProjectsLoaded extends ProjectsState {
  const ProjectsLoaded({
    required this.page,
    this.searchQuery = '',
    this.refreshErrorMessage,
  });

  final PaginatedProjects page;
  final String searchQuery;
  final String? refreshErrorMessage;

  List<Project> get filteredProjects {
    final q = searchQuery.trim().toLowerCase();
    if (q.isEmpty) {
      return page.items;
    }
    return page.items
        .where(
          (p) =>
              p.name.toLowerCase().contains(q) ||
              (p.description?.toLowerCase().contains(q) ?? false),
        )
        .toList(growable: false);
  }

  @override
  List<Object?> get props => [page, searchQuery, refreshErrorMessage];
}

final class ProjectsRefreshing extends ProjectsState {
  const ProjectsRefreshing({required this.previousPage, this.searchQuery = ''});

  final PaginatedProjects previousPage;
  final String searchQuery;

  @override
  List<Object?> get props => [previousPage, searchQuery];
}

final class ProjectsEmpty extends ProjectsState {
  const ProjectsEmpty();
}

final class ProjectsError extends ProjectsState {
  const ProjectsError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
