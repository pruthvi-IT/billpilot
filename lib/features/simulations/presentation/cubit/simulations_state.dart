import 'package:equatable/equatable.dart';

import '../../../projects/domain/entities/project.dart';
import '../../domain/entities/test_suite.dart';

sealed class SimulationsState extends Equatable {
  const SimulationsState();

  @override
  List<Object?> get props => [];
}

final class SimulationsInitial extends SimulationsState {
  const SimulationsInitial();
}

final class SimulationsLoading extends SimulationsState {
  const SimulationsLoading();
}

final class SimulationsLoaded extends SimulationsState {
  const SimulationsLoaded({
    required this.items,
    required this.projects,
    this.selectedProjectId,
    this.selectedStatus,
    this.searchQuery = '',
    this.refreshErrorMessage,
  });

  final List<TestSuiteListItem> items;
  final List<Project> projects;
  final String? selectedProjectId;
  final String? selectedStatus;
  final String searchQuery;
  final String? refreshErrorMessage;

  List<TestSuiteListItem> get filteredItems {
    final q = searchQuery.trim().toLowerCase();
    return items
        .where((item) {
          if (selectedProjectId != null &&
              item.suite.projectId != selectedProjectId) {
            return false;
          }
          if (selectedStatus != null && item.suite.status != selectedStatus) {
            return false;
          }
          if (q.isNotEmpty) {
            final matchesName = item.suite.name.toLowerCase().contains(q);
            final matchesProject = item.projectName.toLowerCase().contains(q);
            if (!matchesName && !matchesProject) {
              return false;
            }
          }
          return true;
        })
        .toList(growable: false);
  }

  @override
  List<Object?> get props => [
    items,
    projects,
    selectedProjectId,
    selectedStatus,
    searchQuery,
    refreshErrorMessage,
  ];
}

final class SimulationsRefreshing extends SimulationsState {
  const SimulationsRefreshing({required this.previous});

  final SimulationsLoaded previous;

  @override
  List<Object?> get props => [previous];
}

final class SimulationsEmpty extends SimulationsState {
  const SimulationsEmpty({required this.projects});

  final List<Project> projects;

  @override
  List<Object?> get props => [projects];
}

final class SimulationsError extends SimulationsState {
  const SimulationsError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
