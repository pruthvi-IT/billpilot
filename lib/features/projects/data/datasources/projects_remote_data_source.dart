import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../models/project_model.dart';

abstract interface class ProjectsRemoteDataSource {
  Future<PaginatedProjectsModel> listProjects({int limit = 20, int offset = 0});

  Future<ProjectModel> getProject(String projectId);

  Future<ProjectModel> createProject({
    required String name,
    String? description,
  });

  Future<ProjectModel> updateProject({
    required String projectId,
    required String name,
    String? description,
  });

  Future<PaginatedTestSuitesModel> listProjectTestSuites(
    String projectId, {
    int limit = 20,
    int offset = 0,
  });
}

class ProjectsRemoteDataSourceImpl implements ProjectsRemoteDataSource {
  ProjectsRemoteDataSourceImpl({required Dio dio}) : _dio = dio;

  final Dio _dio;

  @override
  Future<PaginatedProjectsModel> listProjects({
    int limit = 20,
    int offset = 0,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.projects,
      queryParameters: {'limit': limit, 'offset': offset},
    );
    return PaginatedProjectsModel.fromJson(response.data!);
  }

  @override
  Future<ProjectModel> getProject(String projectId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.projectById(projectId),
    );
    return ProjectModel.fromJson(response.data!);
  }

  @override
  Future<ProjectModel> createProject({
    required String name,
    String? description,
  }) async {
    final payload = <String, dynamic>{
      'name': name,
      'description': ?description,
    };
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.projects,
      data: payload,
    );
    return ProjectModel.fromJson(response.data!);
  }

  @override
  Future<ProjectModel> updateProject({
    required String projectId,
    required String name,
    String? description,
  }) async {
    final payload = <String, dynamic>{'name': name, 'description': description};
    final response = await _dio.patch<Map<String, dynamic>>(
      ApiEndpoints.projectById(projectId),
      data: payload,
    );
    return ProjectModel.fromJson(response.data!);
  }

  @override
  Future<PaginatedTestSuitesModel> listProjectTestSuites(
    String projectId, {
    int limit = 20,
    int offset = 0,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.projectTestSuites(projectId),
      queryParameters: {'limit': limit, 'offset': offset},
    );
    return PaginatedTestSuitesModel.fromJson(response.data!);
  }
}
