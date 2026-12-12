import '../../domain/entities/financial_report.dart';

class VerificationResultItemModel extends VerificationResultItem {
  const VerificationResultItemModel({
    required super.id,
    required super.executionId,
    required super.scenarioId,
    required super.assertionKey,
    required super.currency,
    required super.status,
    required super.createdAt,
    super.expectedAmountMinor,
    super.actualAmountMinor,
    super.differenceAmountMinor,
    super.stripeInvoiceId,
    super.evidence,
    super.explanation,
  });

  factory VerificationResultItemModel.fromJson(Map<String, dynamic> json) {
    return VerificationResultItemModel(
      id: json['id'] as String,
      executionId: json['execution_id'] as String,
      scenarioId: json['scenario_id'] as String,
      assertionKey: json['assertion_key'] as String,
      expectedAmountMinor: (json['expected_amount_minor'] as num?)?.toInt(),
      actualAmountMinor: (json['actual_amount_minor'] as num?)?.toInt(),
      differenceAmountMinor: (json['difference_amount_minor'] as num?)?.toInt(),
      currency: json['currency'] as String? ?? 'USD',
      status: json['status'] as String,
      stripeInvoiceId: json['stripe_invoice_id'] as String?,
      evidence: json['evidence'] as Map<String, dynamic>?,
      explanation: json['explanation'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class SuggestedConfigChangeItemModel extends SuggestedConfigChangeItem {
  const SuggestedConfigChangeItemModel({
    required super.field,
    required super.currentValue,
    required super.suggestedValue,
    required super.reason,
  });

  factory SuggestedConfigChangeItemModel.fromJson(Map<String, dynamic> json) {
    return SuggestedConfigChangeItemModel(
      field: json['field'] as String,
      currentValue: json['current_value'],
      suggestedValue: json['suggested_value'],
      reason: json['reason'] as String,
    );
  }
}

class RootCauseFindingItemModel extends RootCauseFindingItem {
  const RootCauseFindingItemModel({
    required super.findingId,
    required super.relatedResultIds,
    required super.title,
    required super.verifiedDiscrepancy,
    required super.inferredRootCause,
    required super.confidenceLevel,
    required super.confidenceReason,
    required super.severity,
    required super.affectedScenario,
    required super.evidenceReferences,
    required super.recommendedActions,
    required super.suggestedConfigurationChanges,
    required super.verificationSteps,
    required super.assumptions,
    required super.clarificationQuestions,
  });

  factory RootCauseFindingItemModel.fromJson(Map<String, dynamic> json) {
    List<String> stringList(String key) =>
        (json[key] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(growable: false);

    final changes =
        (json['suggested_configuration_changes'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>()
            .map(SuggestedConfigChangeItemModel.fromJson)
            .toList(growable: false);

    return RootCauseFindingItemModel(
      findingId: json['finding_id'] as String,
      relatedResultIds: stringList('related_result_ids'),
      title: json['title'] as String,
      verifiedDiscrepancy: json['verified_discrepancy'] as String,
      inferredRootCause: json['inferred_root_cause'] as String,
      confidenceLevel: json['confidence_level'] as String,
      confidenceReason: json['confidence_reason'] as String,
      severity: json['severity'] as String,
      affectedScenario: json['affected_scenario'] as String,
      evidenceReferences: stringList('evidence_references'),
      recommendedActions: stringList('recommended_actions'),
      suggestedConfigurationChanges: changes,
      verificationSteps: stringList('verification_steps'),
      assumptions: stringList('assumptions'),
      clarificationQuestions: stringList('clarification_questions'),
    );
  }
}

class BillingAnalysisItemModel extends BillingAnalysisItem {
  const BillingAnalysisItemModel({
    required super.analysisId,
    required super.executionId,
    required super.status,
    required super.generatedAt,
    required super.modelName,
    required super.promptVersion,
    super.analysisOutcome,
    super.completedAt,
    super.responseTimeMs,
    super.findings,
    super.assumptions,
    super.clarificationQuestions,
    super.errorMessage,
  });

  factory BillingAnalysisItemModel.fromJson(Map<String, dynamic> json) {
    List<String> stringList(String key) =>
        (json[key] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(growable: false);

    return BillingAnalysisItemModel(
      analysisId: json['analysis_id'] as String,
      executionId: json['execution_id'] as String,
      status: json['status'] as String,
      analysisOutcome: json['analysis_outcome'] as String?,
      generatedAt: DateTime.parse(json['generated_at'] as String),
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      modelName: json['model_name'] as String,
      responseTimeMs: (json['response_time_ms'] as num?)?.toInt(),
      promptVersion: json['prompt_version'] as String,
      findings: (json['findings'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(RootCauseFindingItemModel.fromJson)
          .toList(growable: false),
      assumptions: stringList('assumptions'),
      clarificationQuestions: stringList('clarification_questions'),
      errorMessage: json['error_message'] as String?,
    );
  }
}

class ExecutionFinancialReportModel extends ExecutionFinancialReport {
  const ExecutionFinancialReportModel({
    required super.executionId,
    required super.testSuiteName,
    required super.executionStatus,
    required super.financialOutcome,
    required super.totalAssertions,
    required super.passedAssertions,
    required super.failedAssertions,
    required super.errorAssertions,
    required super.skippedAssertions,
    required super.currency,
    required super.totalOverbillingMinor,
    required super.totalUnderbillingMinor,
    required super.results,
    super.stripeEvidence,
    super.verifiedAt,
    super.analysisAvailable,
    super.latestAnalysis,
  });

  factory ExecutionFinancialReportModel.fromJson(Map<String, dynamic> json) {
    return ExecutionFinancialReportModel(
      executionId: json['execution_id'] as String,
      testSuiteName: json['test_suite_name'] as String,
      executionStatus: json['execution_status'] as String,
      financialOutcome: json['financial_outcome'] as String,
      totalAssertions: (json['total_assertions'] as num).toInt(),
      passedAssertions: (json['passed_assertions'] as num).toInt(),
      failedAssertions: (json['failed_assertions'] as num).toInt(),
      errorAssertions: (json['error_assertions'] as num).toInt(),
      skippedAssertions: (json['skipped_assertions'] as num).toInt(),
      currency: json['currency'] as String? ?? 'USD',
      totalOverbillingMinor: (json['total_overbilling_minor'] as num).toInt(),
      totalUnderbillingMinor: (json['total_underbilling_minor'] as num).toInt(),
      results: (json['results'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(VerificationResultItemModel.fromJson)
          .toList(growable: false),
      stripeEvidence: json['stripe_evidence'] as Map<String, dynamic>?,
      verifiedAt: json['verified_at'] != null
          ? DateTime.parse(json['verified_at'] as String)
          : null,
      analysisAvailable: json['analysis_available'] as bool? ?? false,
      latestAnalysis: json['latest_analysis'] != null
          ? BillingAnalysisItemModel.fromJson(
              json['latest_analysis'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}
