import 'package:equatable/equatable.dart';

class Project extends Equatable {
  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.description,
  });

  final String id;
  final String name;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [id, name, description, createdAt, updatedAt];
}

class PaginatedProjects extends Equatable {
  const PaginatedProjects({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<Project> items;
  final int total;
  final int limit;
  final int offset;

  bool get hasNextPage => offset + items.length < total;
  bool get hasPreviousPage => offset > 0;

  @override
  List<Object?> get props => [items, total, limit, offset];
}

class ProjectTestSuite extends Equatable {
  const ProjectTestSuite({
    required this.id,
    required this.projectId,
    required this.name,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.approvedAt,
  });

  final String id;
  final String projectId;
  final String name;
  final String status;
  final DateTime? approvedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => [
    id,
    projectId,
    name,
    status,
    approvedAt,
    createdAt,
    updatedAt,
  ];
}

class PaginatedTestSuites extends Equatable {
  const PaginatedTestSuites({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<ProjectTestSuite> items;
  final int total;
  final int limit;
  final int offset;

  @override
  List<Object?> get props => [items, total, limit, offset];
}
