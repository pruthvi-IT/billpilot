import 'package:equatable/equatable.dart';

import '../../domain/entities/project.dart';

sealed class ProjectFormState extends Equatable {
  const ProjectFormState();

  @override
  List<Object?> get props => [];
}

final class ProjectFormInitial extends ProjectFormState {
  const ProjectFormInitial();
}

final class ProjectFormSubmitting extends ProjectFormState {
  const ProjectFormSubmitting();
}

final class ProjectFormSuccess extends ProjectFormState {
  const ProjectFormSuccess(this.project);

  final Project project;

  @override
  List<Object?> get props => [project];
}

final class ProjectFormFailure extends ProjectFormState {
  const ProjectFormFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
