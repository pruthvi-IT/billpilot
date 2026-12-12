import '../../domain/entities/project.dart';

class ProjectModel extends Project {
  const ProjectModel({
    required super.id,
    required super.name,
    required super.createdAt,
    required super.updatedAt,
    super.description,
  });

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    return ProjectModel(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class PaginatedProjectsModel extends PaginatedProjects {
  const PaginatedProjectsModel({
    required super.items,
    required super.total,
    required super.limit,
    required super.offset,
  });

  factory PaginatedProjectsModel.fromJson(Map<String, dynamic> json) {
    final itemsJson = (json['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return PaginatedProjectsModel(
      items: itemsJson.map(ProjectModel.fromJson).toList(growable: false),
      total: (json['total'] as num).toInt(),
      limit: (json['limit'] as num).toInt(),
      offset: (json['offset'] as num).toInt(),
    );
  }
}

class ProjectTestSuiteModel extends ProjectTestSuite {
  const ProjectTestSuiteModel({
    required super.id,
    required super.projectId,
    required super.name,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    super.approvedAt,
  });

  factory ProjectTestSuiteModel.fromJson(Map<String, dynamic> json) {
    return ProjectTestSuiteModel(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      name: json['name'] as String,
      status: json['status'] as String,
      approvedAt: json['approved_at'] != null
          ? DateTime.parse(json['approved_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class PaginatedTestSuitesModel extends PaginatedTestSuites {
  const PaginatedTestSuitesModel({
    required super.items,
    required super.total,
    required super.limit,
    required super.offset,
  });

  factory PaginatedTestSuitesModel.fromJson(Map<String, dynamic> json) {
    final itemsJson = (json['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return PaginatedTestSuitesModel(
      items: itemsJson
          .map(ProjectTestSuiteModel.fromJson)
          .toList(growable: false),
      total: (json['total'] as num).toInt(),
      limit: (json['limit'] as num).toInt(),
      offset: (json['offset'] as num).toInt(),
    );
  }
}
