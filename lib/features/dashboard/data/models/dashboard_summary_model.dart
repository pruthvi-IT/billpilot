import '../../domain/entities/dashboard_summary.dart';

class RecentSimulationModel extends RecentSimulation {
  const RecentSimulationModel({
    required super.executionId,
    required super.testSuiteId,
    required super.testSuiteName,
    required super.projectId,
    required super.projectName,
    required super.executionStatus,
    required super.financialOutcome,
    required super.passedChecks,
    required super.failedChecks,
    required super.inconclusiveChecks,
    required super.createdAt,
    super.startedAt,
    super.completedAt,
    super.durationSeconds,
  });

  factory RecentSimulationModel.fromJson(Map<String, dynamic> json) {
    return RecentSimulationModel(
      executionId: json['execution_id'] as String,
      testSuiteId: json['test_suite_id'] as String,
      testSuiteName: json['test_suite_name'] as String,
      projectId: json['project_id'] as String,
      projectName: json['project_name'] as String,
      executionStatus: json['execution_status'] as String,
      financialOutcome: json['financial_outcome'] as String,
      passedChecks: (json['passed_checks'] as num).toInt(),
      failedChecks: (json['failed_checks'] as num).toInt(),
      inconclusiveChecks: (json['inconclusive_checks'] as num).toInt(),
      createdAt: DateTime.parse(json['created_at'] as String),
      startedAt: json['started_at'] != null
          ? DateTime.parse(json['started_at'] as String)
          : null,
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      durationSeconds: (json['duration_seconds'] as num?)?.toInt(),
    );
  }
}

class DashboardBillingOverviewModel extends DashboardBillingOverview {
  const DashboardBillingOverviewModel({
    required super.reportedBillableSuites,
    required super.unitPriceMinor,
    required super.currency,
    required super.estimatedUpcomingChargesMinor,
    super.latestInvoiceStatus,
    super.latestInvoiceAmountDueMinor,
    super.latestInvoiceAmountPaidMinor,
    super.latestInvoicePaidAt,
  });

  factory DashboardBillingOverviewModel.fromJson(Map<String, dynamic> json) {
    return DashboardBillingOverviewModel(
      reportedBillableSuites: (json['reported_billable_suites'] as num).toInt(),
      unitPriceMinor: (json['unit_price_minor'] as num).toInt(),
      currency: json['currency'] as String,
      estimatedUpcomingChargesMinor:
          (json['estimated_upcoming_charges_minor'] as num).toInt(),
      latestInvoiceStatus: json['latest_invoice_status'] as String?,
      latestInvoiceAmountDueMinor:
          (json['latest_invoice_amount_due_minor'] as num?)?.toInt(),
      latestInvoiceAmountPaidMinor:
          (json['latest_invoice_amount_paid_minor'] as num?)?.toInt(),
      latestInvoicePaidAt: json['latest_invoice_paid_at'] != null
          ? DateTime.parse(json['latest_invoice_paid_at'] as String)
          : null,
    );
  }
}

class DashboardSummaryModel extends DashboardSummary {
  const DashboardSummaryModel({
    required super.totalProjects,
    required super.completedTestSuites,
    required super.passedFinancialChecks,
    required super.failedFinancialChecks,
    required super.inconclusiveAssertions,
    required super.totalEvaluatedAssertions,
    required super.inconclusiveExecutions,
    required super.detectedOverbillingMinor,
    required super.detectedUnderbillingMinor,
    required super.currency,
    required super.recentSimulations,
    required super.billing,
  });

  factory DashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final simsJson = (json['recent_simulations'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return DashboardSummaryModel(
      totalProjects: (json['total_projects'] as num).toInt(),
      completedTestSuites: (json['completed_test_suites'] as num).toInt(),
      passedFinancialChecks: (json['passed_financial_checks'] as num).toInt(),
      failedFinancialChecks: (json['failed_financial_checks'] as num).toInt(),
      inconclusiveAssertions: (json['inconclusive_assertions'] as num).toInt(),
      totalEvaluatedAssertions: (json['total_evaluated_assertions'] as num)
          .toInt(),
      inconclusiveExecutions: (json['inconclusive_executions'] as num).toInt(),
      detectedOverbillingMinor: (json['detected_overbilling_minor'] as num)
          .toInt(),
      detectedUnderbillingMinor: (json['detected_underbilling_minor'] as num)
          .toInt(),
      currency: json['currency'] as String,
      recentSimulations: simsJson
          .map(RecentSimulationModel.fromJson)
          .toList(growable: false),
      billing: DashboardBillingOverviewModel.fromJson(
        json['billing'] as Map<String, dynamic>,
      ),
    );
  }
}
