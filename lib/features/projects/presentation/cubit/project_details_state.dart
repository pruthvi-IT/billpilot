import 'package:equatable/equatable.dart';

import '../../domain/entities/project.dart';

sealed class ProjectDetailsState extends Equatable {
  const ProjectDetailsState();

  @override
  List<Object?> get props => [];
}

final class ProjectDetailsInitial extends ProjectDetailsState {
  const ProjectDetailsInitial();
}

final class ProjectDetailsLoading extends ProjectDetailsState {
  const ProjectDetailsLoading();
}

final class ProjectDetailsLoaded extends ProjectDetailsState {
  const ProjectDetailsLoaded({
    required this.project,
    required this.testSuites,
    this.suitesErrorMessage,
    this.isRefreshing = false,
  });

  final Project project;
  final List<ProjectTestSuite> testSuites;
  final String? suitesErrorMessage;
  final bool isRefreshing;

  @override
  List<Object?> get props => [
    project,
    testSuites,
    suitesErrorMessage,
    isRefreshing,
  ];
}

final class ProjectDetailsError extends ProjectDetailsState {
  const ProjectDetailsError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
