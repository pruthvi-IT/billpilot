import '../../../../core/errors/failure.dart';
import '../entities/dashboard_summary.dart';

typedef DashboardResult = ({DashboardSummary? summary, Failure? failure});

abstract interface class DashboardRepository {
  Future<DashboardResult> getDashboardSummary();
}
