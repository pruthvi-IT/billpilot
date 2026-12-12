import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository.dart';
import 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit({required DashboardRepository dashboardRepository})
    : _dashboardRepository = dashboardRepository,
      super(const DashboardInitial());

  final DashboardRepository _dashboardRepository;

  Future<void> loadDashboard({bool isRefresh = false}) async {
    if (state is DashboardLoading || state is DashboardRefreshing) {
      return;
    }

    final DashboardSummary? previous = switch (state) {
      DashboardLoaded(:final summary) => summary,
      DashboardEmpty(:final summary) => summary,
      _ => null,
    };

    if (isRefresh && previous != null) {
      emit(DashboardRefreshing(previousSummary: previous));
    } else {
      emit(const DashboardLoading());
    }

    final result = await _dashboardRepository.getDashboardSummary();
    if (result.failure != null) {
      if (isRefresh && previous != null) {
        if (previous.isEmpty) {
          emit(DashboardEmpty(summary: previous));
        } else {
          emit(
            DashboardLoaded(
              summary: previous,
              refreshErrorMessage: result.failure!.message,
            ),
          );
        }
        return;
      }
      emit(DashboardError(message: result.failure!.message));
      return;
    }

    final summary = result.summary!;
    if (summary.isEmpty) {
      emit(DashboardEmpty(summary: summary));
    } else {
      emit(DashboardLoaded(summary: summary));
    }
  }

  Future<void> refresh() => loadDashboard(isRefresh: true);
}
