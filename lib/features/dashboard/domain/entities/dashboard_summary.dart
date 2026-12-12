import 'package:equatable/equatable.dart';

class RecentSimulation extends Equatable {
  const RecentSimulation({
    required this.executionId,
    required this.testSuiteId,
    required this.testSuiteName,
    required this.projectId,
    required this.projectName,
    required this.executionStatus,
    required this.financialOutcome,
    required this.passedChecks,
    required this.failedChecks,
    required this.inconclusiveChecks,
    required this.createdAt,
    this.startedAt,
    this.completedAt,
    this.durationSeconds,
  });

  final String executionId;
  final String testSuiteId;
  final String testSuiteName;
  final String projectId;
  final String projectName;
  final String executionStatus;
  final String financialOutcome;
  final int passedChecks;
  final int failedChecks;
  final int inconclusiveChecks;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final int? durationSeconds;

  @override
  List<Object?> get props => [
    executionId,
    testSuiteId,
    testSuiteName,
    projectId,
    projectName,
    executionStatus,
    financialOutcome,
    passedChecks,
    failedChecks,
    inconclusiveChecks,
    createdAt,
    startedAt,
    completedAt,
    durationSeconds,
  ];
}

class DashboardBillingOverview extends Equatable {
  const DashboardBillingOverview({
    required this.reportedBillableSuites,
    required this.unitPriceMinor,
    required this.currency,
    required this.estimatedUpcomingChargesMinor,
    this.latestInvoiceStatus,
    this.latestInvoiceAmountDueMinor,
    this.latestInvoiceAmountPaidMinor,
    this.latestInvoicePaidAt,
  });

  final int reportedBillableSuites;
  final int unitPriceMinor;
  final String currency;
  final int estimatedUpcomingChargesMinor;
  final String? latestInvoiceStatus;
  final int? latestInvoiceAmountDueMinor;
  final int? latestInvoiceAmountPaidMinor;
  final DateTime? latestInvoicePaidAt;

  @override
  List<Object?> get props => [
    reportedBillableSuites,
    unitPriceMinor,
    currency,
    estimatedUpcomingChargesMinor,
    latestInvoiceStatus,
    latestInvoiceAmountDueMinor,
    latestInvoiceAmountPaidMinor,
    latestInvoicePaidAt,
  ];
}

class DashboardSummary extends Equatable {
  const DashboardSummary({
    required this.totalProjects,
    required this.completedTestSuites,
    required this.passedFinancialChecks,
    required this.failedFinancialChecks,
    required this.inconclusiveAssertions,
    required this.totalEvaluatedAssertions,
    required this.inconclusiveExecutions,
    required this.detectedOverbillingMinor,
    required this.detectedUnderbillingMinor,
    required this.currency,
    required this.recentSimulations,
    required this.billing,
  });

  final int totalProjects;
  final int completedTestSuites;
  final int passedFinancialChecks;
  final int failedFinancialChecks;
  final int inconclusiveAssertions;
  final int totalEvaluatedAssertions;
  final int inconclusiveExecutions;
  final int detectedOverbillingMinor;
  final int detectedUnderbillingMinor;
  final String currency;
  final List<RecentSimulation> recentSimulations;
  final DashboardBillingOverview billing;

  bool get isEmpty =>
      totalProjects == 0 &&
      completedTestSuites == 0 &&
      totalEvaluatedAssertions == 0 &&
      recentSimulations.isEmpty &&
      billing.reportedBillableSuites == 0;

  @override
  List<Object?> get props => [
    totalProjects,
    completedTestSuites,
    passedFinancialChecks,
    failedFinancialChecks,
    inconclusiveAssertions,
    totalEvaluatedAssertions,
    inconclusiveExecutions,
    detectedOverbillingMinor,
    detectedUnderbillingMinor,
    currency,
    recentSimulations,
    billing,
  ];
}
