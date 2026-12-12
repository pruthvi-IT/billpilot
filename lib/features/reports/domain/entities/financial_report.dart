import 'package:equatable/equatable.dart';

class VerificationResultItem extends Equatable {
  const VerificationResultItem({
    required this.id,
    required this.executionId,
    required this.scenarioId,
    required this.assertionKey,
    required this.currency,
    required this.status,
    required this.createdAt,
    this.expectedAmountMinor,
    this.actualAmountMinor,
    this.differenceAmountMinor,
    this.stripeInvoiceId,
    this.evidence,
    this.explanation,
  });

  final String id;
  final String executionId;
  final String scenarioId;
  final String assertionKey;
  final int? expectedAmountMinor;
  final int? actualAmountMinor;
  final int? differenceAmountMinor;
  final String currency;
  final String status;
  final String? stripeInvoiceId;
  final Map<String, dynamic>? evidence;
  final String? explanation;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    executionId,
    scenarioId,
    assertionKey,
    expectedAmountMinor,
    actualAmountMinor,
    differenceAmountMinor,
    currency,
    status,
    stripeInvoiceId,
    evidence,
    explanation,
    createdAt,
  ];
}

class SuggestedConfigChangeItem extends Equatable {
  const SuggestedConfigChangeItem({
    required this.field,
    required this.currentValue,
    required this.suggestedValue,
    required this.reason,
  });

  final String field;
  final dynamic currentValue;
  final dynamic suggestedValue;
  final String reason;

  @override
  List<Object?> get props => [field, currentValue, suggestedValue, reason];
}

class RootCauseFindingItem extends Equatable {
  const RootCauseFindingItem({
    required this.findingId,
    required this.relatedResultIds,
    required this.title,
    required this.verifiedDiscrepancy,
    required this.inferredRootCause,
    required this.confidenceLevel,
    required this.confidenceReason,
    required this.severity,
    required this.affectedScenario,
    required this.evidenceReferences,
    required this.recommendedActions,
    required this.suggestedConfigurationChanges,
    required this.verificationSteps,
    required this.assumptions,
    required this.clarificationQuestions,
  });

  final String findingId;
  final List<String> relatedResultIds;
  final String title;
  final String verifiedDiscrepancy;
  final String inferredRootCause;
  final String confidenceLevel;
  final String confidenceReason;
  final String severity;
  final String affectedScenario;
  final List<String> evidenceReferences;
  final List<String> recommendedActions;
  final List<SuggestedConfigChangeItem> suggestedConfigurationChanges;
  final List<String> verificationSteps;
  final List<String> assumptions;
  final List<String> clarificationQuestions;

  @override
  List<Object?> get props => [
    findingId,
    relatedResultIds,
    title,
    verifiedDiscrepancy,
    inferredRootCause,
    confidenceLevel,
    confidenceReason,
    severity,
    affectedScenario,
    evidenceReferences,
    recommendedActions,
    suggestedConfigurationChanges,
    verificationSteps,
    assumptions,
    clarificationQuestions,
  ];
}

class BillingAnalysisItem extends Equatable {
  const BillingAnalysisItem({
    required this.analysisId,
    required this.executionId,
    required this.status,
    required this.generatedAt,
    required this.modelName,
    required this.promptVersion,
    this.analysisOutcome,
    this.completedAt,
    this.responseTimeMs,
    this.findings = const [],
    this.assumptions = const [],
    this.clarificationQuestions = const [],
    this.errorMessage,
  });

  final String analysisId;
  final String executionId;
  final String status;
  final String? analysisOutcome;
  final DateTime generatedAt;
  final DateTime? completedAt;
  final String modelName;
  final int? responseTimeMs;
  final String promptVersion;
  final List<RootCauseFindingItem> findings;
  final List<String> assumptions;
  final List<String> clarificationQuestions;
  final String? errorMessage;

  List<SuggestedConfigChangeItem> get allSuggestedChanges => [
    for (final f in findings) ...f.suggestedConfigurationChanges,
  ];

  @override
  List<Object?> get props => [
    analysisId,
    executionId,
    status,
    analysisOutcome,
    generatedAt,
    completedAt,
    modelName,
    responseTimeMs,
    promptVersion,
    findings,
    assumptions,
    clarificationQuestions,
    errorMessage,
  ];
}

class ExecutionFinancialReport extends Equatable {
  const ExecutionFinancialReport({
    required this.executionId,
    required this.testSuiteName,
    required this.executionStatus,
    required this.financialOutcome,
    required this.totalAssertions,
    required this.passedAssertions,
    required this.failedAssertions,
    required this.errorAssertions,
    required this.skippedAssertions,
    required this.currency,
    required this.totalOverbillingMinor,
    required this.totalUnderbillingMinor,
    required this.results,
    this.stripeEvidence,
    this.verifiedAt,
    this.analysisAvailable = false,
    this.latestAnalysis,
  });

  final String executionId;
  final String testSuiteName;
  final String executionStatus;
  final String financialOutcome;
  final int totalAssertions;
  final int passedAssertions;
  final int failedAssertions;
  final int errorAssertions;
  final int skippedAssertions;
  final String currency;
  final int totalOverbillingMinor;
  final int totalUnderbillingMinor;
  final List<VerificationResultItem> results;
  final Map<String, dynamic>? stripeEvidence;
  final DateTime? verifiedAt;
  final bool analysisAvailable;
  final BillingAnalysisItem? latestAnalysis;

  @override
  List<Object?> get props => [
    executionId,
    testSuiteName,
    executionStatus,
    financialOutcome,
    totalAssertions,
    passedAssertions,
    failedAssertions,
    errorAssertions,
    skippedAssertions,
    currency,
    totalOverbillingMinor,
    totalUnderbillingMinor,
    results,
    stripeEvidence,
    verifiedAt,
    analysisAvailable,
    latestAnalysis,
  ];
}

class ReportListingItem extends Equatable {
  const ReportListingItem({
    required this.projectId,
    required this.projectName,
    required this.testSuiteId,
    required this.report,
    required this.executedAt,
  });

  final String projectId;
  final String projectName;
  final String testSuiteId;
  final ExecutionFinancialReport report;
  final DateTime executedAt;

  @override
  List<Object?> get props => [
    projectId,
    projectName,
    testSuiteId,
    report,
    executedAt,
  ];
}
