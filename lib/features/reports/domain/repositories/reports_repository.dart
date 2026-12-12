import '../../../../core/errors/failure.dart';
import '../entities/financial_report.dart';

typedef FinancialReportResult = ({
  ExecutionFinancialReport? report,
  Failure? failure,
});
typedef BillingAnalysisResult = ({
  BillingAnalysisItem? analysis,
  Failure? failure,
});

abstract interface class ReportsRepository {
  Future<FinancialReportResult> getExecutionReport(String executionId);

  Future<BillingAnalysisResult> generateRootCauseAnalysis(String executionId);
}
