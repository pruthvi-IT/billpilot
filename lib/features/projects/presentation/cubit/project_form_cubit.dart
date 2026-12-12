import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/projects_repository.dart';
import 'project_form_state.dart';

class ProjectFormCubit extends Cubit<ProjectFormState> {
  ProjectFormCubit({required ProjectsRepository projectsRepository})
    : _projectsRepository = projectsRepository,
      super(const ProjectFormInitial());

  final ProjectsRepository _projectsRepository;

  Future<void> submitCreate({required String name, String? description}) async {
    if (state is ProjectFormSubmitting) {
      return;
    }

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      emit(const ProjectFormFailure('Project name must not be blank.'));
      return;
    }

    final trimmedDesc = description?.trim();
    final normalizedDesc = (trimmedDesc == null || trimmedDesc.isEmpty)
        ? null
        : trimmedDesc;

    emit(const ProjectFormSubmitting());

    final result = await _projectsRepository.createProject(
      name: trimmedName,
      description: normalizedDesc,
    );

    if (result.failure != null) {
      emit(ProjectFormFailure(result.failure!.message));
      return;
    }

    emit(ProjectFormSuccess(result.project!));
  }

  Future<void> submitUpdate({
    required String projectId,
    required String name,
    String? description,
  }) async {
    if (state is ProjectFormSubmitting) {
      return;
    }

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      emit(const ProjectFormFailure('Project name must not be blank.'));
      return;
    }

    final trimmedDesc = description?.trim();
    final normalizedDesc = (trimmedDesc == null || trimmedDesc.isEmpty)
        ? null
        : trimmedDesc;

    emit(const ProjectFormSubmitting());

    final result = await _projectsRepository.updateProject(
      projectId: projectId,
      name: trimmedName,
      description: normalizedDesc,
    );

    if (result.failure != null) {
      emit(ProjectFormFailure(result.failure!.message));
      return;
    }

    emit(ProjectFormSuccess(result.project!));
  }
}
