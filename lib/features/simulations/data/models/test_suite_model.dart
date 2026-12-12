import '../../domain/entities/test_suite.dart';
import 'billing_configuration_model.dart';
import 'billing_rules_model.dart';

class TestSuiteModel extends TestSuite {
  const TestSuiteModel({
    required super.id,
    required super.projectId,
    required super.name,
    required super.billingPolicy,
    required super.proposedConfiguration,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    super.extractedAnalysis,
    super.clarificationQuestions,
    super.approvedAt,
  });

  factory TestSuiteModel.fromJson(Map<String, dynamic> json) {
    final rawExtracted = json['extracted_rules'];
    BillingPolicyAnalysisModel? extractedAnalysis;
    if (rawExtracted is Map<String, dynamic> &&
        rawExtracted.containsKey('analysis_status')) {
      extractedAnalysis = BillingPolicyAnalysisModel.fromJson(rawExtracted);
    }

    final rawClarifications = json['clarification_questions'];
    final clarifications = rawClarifications is List<dynamic>
        ? rawClarifications.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    return TestSuiteModel(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      name: json['name'] as String,
      billingPolicy: json['billing_policy'] as String,
      proposedConfiguration: BillingConfigurationModel.fromJson(
        json['proposed_configuration'] as Map<String, dynamic>,
      ),
      extractedAnalysis: extractedAnalysis,
      clarificationQuestions: clarifications,
      status: json['status'] as String,
      approvedAt: json['approved_at'] != null
          ? DateTime.parse(json['approved_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class TestSuiteApprovalModel extends TestSuiteApproval {
  const TestSuiteApprovalModel({
    required super.id,
    required super.status,
    required super.approvedAt,
    required super.scenarioCount,
  });

  factory TestSuiteApprovalModel.fromJson(Map<String, dynamic> json) {
    return TestSuiteApprovalModel(
      id: json['id'] as String,
      status: json['status'] as String,
      approvedAt: DateTime.parse(json['approved_at'] as String),
      scenarioCount: (json['scenario_count'] as num).toInt(),
    );
  }
}
