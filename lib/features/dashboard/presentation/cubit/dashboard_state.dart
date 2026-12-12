import 'package:equatable/equatable.dart';

import '../../domain/entities/dashboard_summary.dart';

sealed class DashboardState extends Equatable {
  const DashboardState();

  @override
  List<Object?> get props => [];
}

final class DashboardInitial extends DashboardState {
  const DashboardInitial();
}

final class DashboardLoading extends DashboardState {
  const DashboardLoading();
}

final class DashboardLoaded extends DashboardState {
  const DashboardLoaded({required this.summary, this.refreshErrorMessage});

  final DashboardSummary summary;
  final String? refreshErrorMessage;

  @override
  List<Object?> get props => [summary, refreshErrorMessage];
}

final class DashboardRefreshing extends DashboardState {
  const DashboardRefreshing({required this.previousSummary});

  final DashboardSummary previousSummary;

  @override
  List<Object?> get props => [previousSummary];
}

final class DashboardEmpty extends DashboardState {
  const DashboardEmpty({required this.summary});

  final DashboardSummary summary;

  @override
  List<Object?> get props => [summary];
}

final class DashboardError extends DashboardState {
  const DashboardError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
