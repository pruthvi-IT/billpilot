import '../../../../core/errors/failure.dart';
import '../entities/project.dart';

typedef ProjectListResult = ({PaginatedProjects? data, Failure? failure});
typedef ProjectResult = ({Project? project, Failure? failure});
typedef TestSuiteListResult = ({PaginatedTestSuites? data, Failure? failure});

abstract interface class ProjectsRepository {
  Future<ProjectListResult> listProjects({int limit = 20, int offset = 0});

  Future<ProjectResult> getProject(String projectId);

  Future<ProjectResult> createProject({
    required String name,
    String? description,
  });

  Future<ProjectResult> updateProject({
    required String projectId,
    required String name,
    String? description,
  });

  Future<TestSuiteListResult> listProjectTestSuites(
    String projectId, {
    int limit = 20,
    int offset = 0,
  });
}
