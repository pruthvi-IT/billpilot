import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/features/projects/data/models/project_model.dart';
import 'package:billpilot/features/projects/domain/entities/project.dart';
import 'package:billpilot/features/projects/domain/repositories/projects_repository.dart';
import 'package:billpilot/features/projects/presentation/cubit/project_details_cubit.dart';
import 'package:billpilot/features/projects/presentation/cubit/project_details_state.dart';
import 'package:billpilot/features/projects/presentation/cubit/project_form_cubit.dart';
import 'package:billpilot/features/projects/presentation/cubit/project_form_state.dart';
import 'package:billpilot/features/projects/presentation/cubit/projects_cubit.dart';
import 'package:billpilot/features/projects/presentation/cubit/projects_state.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockProjectsRepository extends Mock implements ProjectsRepository {}

final _sampleProject = Project(
  id: 'proj-1',
  name: 'CloudDesk SaaS',
  description: 'Subscription billing validation',
  createdAt: DateTime.utc(2026, 12, 12, 8, 0),
  updatedAt: DateTime.utc(2026, 12, 12, 8, 5),
);

final _sampleSuite = ProjectTestSuite(
  id: 'suite-1',
  projectId: 'proj-1',
  name: 'CloudDesk Subscription Lifecycle',
  status: 'approved',
  approvedAt: DateTime.utc(2026, 12, 12, 8, 10),
  createdAt: DateTime.utc(2026, 12, 12, 8, 1),
  updatedAt: DateTime.utc(2026, 12, 12, 8, 10),
);

void main() {
  late MockProjectsRepository repository;

  setUp(() {
    repository = MockProjectsRepository();
  });

  test('PaginatedProjectsModel.fromJson parses response', () {
    final model = PaginatedProjectsModel.fromJson({
      'items': [
        {
          'id': 'proj-1',
          'name': 'CloudDesk SaaS',
          'description': 'Subscription billing validation',
          'created_at': '2026-12-12T08:00:00Z',
          'updated_at': '2026-12-12T08:05:00Z',
        },
      ],
      'total': 1,
      'limit': 20,
      'offset': 0,
    });

    expect(model.total, 1);
    expect(model.items.single.name, 'CloudDesk SaaS');
  });

  blocTest<ProjectsCubit, ProjectsState>(
    'emits Loading, Loaded, and filters locally on search query',
    build: () {
      when(() => repository.listProjects(limit: 20, offset: 0)).thenAnswer(
        (_) async => (
          data: PaginatedProjects(
            items: [
              _sampleProject,
              Project(
                id: 'proj-2',
                name: 'Acme Billing',
                createdAt: DateTime.utc(2026, 12, 12),
                updatedAt: DateTime.utc(2026, 12, 12),
              ),
            ],
            total: 2,
            limit: 20,
            offset: 0,
          ),
          failure: null,
        ),
      );
      return ProjectsCubit(projectsRepository: repository);
    },
    act: (cubit) async {
      await cubit.loadProjects();
      cubit.updateSearchQuery('clouddesk');
    },
    verify: (cubit) {
      final state = cubit.state as ProjectsLoaded;
      expect(state.filteredProjects.length, 1);
      expect(state.filteredProjects.single.id, 'proj-1');
    },
  );

  blocTest<ProjectsCubit, ProjectsState>(
    'emits Empty when no projects exist',
    build: () {
      when(() => repository.listProjects(limit: 20, offset: 0)).thenAnswer(
        (_) async => (
          data: const PaginatedProjects(
            items: [],
            total: 0,
            limit: 20,
            offset: 0,
          ),
          failure: null,
        ),
      );
      return ProjectsCubit(projectsRepository: repository);
    },
    act: (cubit) => cubit.loadProjects(),
    expect: () => [const ProjectsLoading(), const ProjectsEmpty()],
  );

  blocTest<ProjectDetailsCubit, ProjectDetailsState>(
    'loads project metadata even if suites fail',
    build: () {
      when(
        () => repository.getProject('proj-1'),
      ).thenAnswer((_) async => (project: _sampleProject, failure: null));
      when(
        () => repository.listProjectTestSuites('proj-1', limit: 50, offset: 0),
      ).thenAnswer(
        (_) async => (
          data: null,
          failure: const ServerFailure(message: 'Failed to load suites'),
        ),
      );
      return ProjectDetailsCubit(projectsRepository: repository);
    },
    act: (cubit) => cubit.loadProject('proj-1'),
    expect: () => [
      const ProjectDetailsLoading(),
      ProjectDetailsLoaded(
        project: _sampleProject,
        testSuites: const [],
        suitesErrorMessage: 'Failed to load suites',
      ),
    ],
  );

  blocTest<ProjectDetailsCubit, ProjectDetailsState>(
    'loads project and test suites successfully',
    build: () {
      when(
        () => repository.getProject('proj-1'),
      ).thenAnswer((_) async => (project: _sampleProject, failure: null));
      when(
        () => repository.listProjectTestSuites('proj-1', limit: 50, offset: 0),
      ).thenAnswer(
        (_) async => (
          data: PaginatedTestSuites(
            items: [_sampleSuite],
            total: 1,
            limit: 50,
            offset: 0,
          ),
          failure: null,
        ),
      );
      return ProjectDetailsCubit(projectsRepository: repository);
    },
    act: (cubit) => cubit.loadProject('proj-1'),
    expect: () => [
      const ProjectDetailsLoading(),
      ProjectDetailsLoaded(project: _sampleProject, testSuites: [_sampleSuite]),
    ],
  );

  blocTest<ProjectFormCubit, ProjectFormState>(
    'rejects blank project name without calling repository',
    build: () => ProjectFormCubit(projectsRepository: repository),
    act: (cubit) => cubit.submitCreate(name: '   '),
    expect: () => [const ProjectFormFailure('Project name must not be blank.')],
    verify: (_) {
      verifyNever(
        () => repository.createProject(
          name: any(named: 'name'),
          description: any(named: 'description'),
        ),
      );
    },
  );

  blocTest<ProjectFormCubit, ProjectFormState>(
    'submits valid project creation and emits Success',
    build: () {
      when(
        () => repository.createProject(
          name: 'CloudDesk SaaS',
          description: 'Subscription billing validation',
        ),
      ).thenAnswer((_) async => (project: _sampleProject, failure: null));
      return ProjectFormCubit(projectsRepository: repository);
    },
    act: (cubit) => cubit.submitCreate(
      name: ' CloudDesk SaaS ',
      description: ' Subscription billing validation ',
    ),
    expect: () => [
      const ProjectFormSubmitting(),
      ProjectFormSuccess(_sampleProject),
    ],
  );
}
