import 'package:equatable/equatable.dart';

import '../../../projects/domain/entities/project.dart';
import '../../domain/entities/financial_report.dart';

sealed class ReportsState extends Equatable {
  const ReportsState();

  @override
  List<Object?> get props => [];
}

final class ReportsInitial extends ReportsState {
  const ReportsInitial();
}

final class ReportsLoading extends ReportsState {
  const ReportsLoading();
}

final class ReportsLoaded extends ReportsState {
  const ReportsLoaded({
    required this.items,
    required this.projects,
    this.selectedProjectId,
    this.selectedOutcome,
    this.searchQuery = '',
    this.refreshErrorMessage,
  });

  final List<ReportListingItem> items;
  final List<Project> projects;
  final String? selectedProjectId;
  final String? selectedOutcome;
  final String searchQuery;
  final String? refreshErrorMessage;

  List<ReportListingItem> get filteredItems {
    final q = searchQuery.trim().toLowerCase();
    return items
        .where((item) {
          if (selectedProjectId != null &&
              item.projectId != selectedProjectId) {
            return false;
          }
          if (selectedOutcome != null &&
              item.report.financialOutcome != selectedOutcome) {
            return false;
          }
          if (q.isNotEmpty) {
            final matchSuite = item.report.testSuiteName.toLowerCase().contains(
              q,
            );
            final matchProject = item.projectName.toLowerCase().contains(q);
            if (!matchSuite && !matchProject) {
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
    selectedOutcome,
    searchQuery,
    refreshErrorMessage,
  ];
}

final class ReportsRefreshing extends ReportsState {
  const ReportsRefreshing({required this.previous});

  final ReportsLoaded previous;

  @override
  List<Object?> get props => [previous];
}

final class ReportsEmpty extends ReportsState {
  const ReportsEmpty();
}

final class ReportsError extends ReportsState {
  const ReportsError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
