import 'package:dio/dio.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/repositories/projects_repository.dart';
import '../datasources/projects_remote_data_source.dart';

class ProjectsRepositoryImpl implements ProjectsRepository {
  ProjectsRepositoryImpl({required ProjectsRemoteDataSource remoteDataSource})
    : _remoteDataSource = remoteDataSource;

  final ProjectsRemoteDataSource _remoteDataSource;

  @override
  Future<ProjectListResult> listProjects({
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final data = await _remoteDataSource.listProjects(
        limit: limit,
        offset: offset,
      );
      return (data: data, failure: null);
    } on DioException catch (e) {
      return (data: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (data: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ProjectResult> getProject(String projectId) async {
    try {
      final project = await _remoteDataSource.getProject(projectId);
      return (project: project, failure: null);
    } on DioException catch (e) {
      return (project: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (project: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ProjectResult> createProject({
    required String name,
    String? description,
  }) async {
    try {
      final project = await _remoteDataSource.createProject(
        name: name,
        description: description,
      );
      return (project: project, failure: null);
    } on DioException catch (e) {
      return (project: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (project: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<ProjectResult> updateProject({
    required String projectId,
    required String name,
    String? description,
  }) async {
    try {
      final project = await _remoteDataSource.updateProject(
        projectId: projectId,
        name: name,
        description: description,
      );
      return (project: project, failure: null);
    } on DioException catch (e) {
      return (project: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (project: null, failure: UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<TestSuiteListResult> listProjectTestSuites(
    String projectId, {
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final data = await _remoteDataSource.listProjectTestSuites(
        projectId,
        limit: limit,
        offset: offset,
      );
      return (data: data, failure: null);
    } on DioException catch (e) {
      return (data: null, failure: ErrorMapper.mapDioException(e));
    } catch (e) {
      return (data: null, failure: UnknownFailure(message: e.toString()));
    }
  }
}
