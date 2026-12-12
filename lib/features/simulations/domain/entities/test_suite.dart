import 'package:equatable/equatable.dart';

import 'billing_configuration.dart';
import 'billing_rules.dart';

class TestSuite extends Equatable {
  const TestSuite({
    required this.id,
    required this.projectId,
    required this.name,
    required this.billingPolicy,
    required this.proposedConfiguration,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.extractedAnalysis,
    this.clarificationQuestions = const [],
    this.approvedAt,
  });

  final String id;
  final String projectId;
  final String name;
  final String billingPolicy;
  final BillingConfiguration proposedConfiguration;
  final BillingPolicyAnalysis? extractedAnalysis;
  final List<String> clarificationQuestions;
  final String status;
  final DateTime? approvedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isEditable =>
      status == 'draft' ||
      status == 'needs_clarification' ||
      status == 'failed';

  bool get isApproved => status == 'approved';

  bool get isAnalyzable =>
      status == 'draft' ||
      status == 'needs_clarification' ||
      status == 'ready_for_review' ||
      status == 'failed';

  bool get canGenerateScenarios =>
      status == 'ready_for_review' &&
      (extractedAnalysis?.isComplete ?? false) &&
      clarificationQuestions.isEmpty;

  @override
  List<Object?> get props => [
    id,
    projectId,
    name,
    billingPolicy,
    proposedConfiguration,
    extractedAnalysis,
    clarificationQuestions,
    status,
    approvedAt,
    createdAt,
    updatedAt,
  ];
}

class TestSuiteListItem extends Equatable {
  const TestSuiteListItem({required this.suite, required this.projectName});

  final TestSuite suite;
  final String projectName;

  @override
  List<Object?> get props => [suite, projectName];
}

class TestSuiteApproval extends Equatable {
  const TestSuiteApproval({
    required this.id,
    required this.status,
    required this.approvedAt,
    required this.scenarioCount,
  });

  final String id;
  final String status;
  final DateTime approvedAt;
  final int scenarioCount;

  @override
  List<Object?> get props => [id, status, approvedAt, scenarioCount];
}
