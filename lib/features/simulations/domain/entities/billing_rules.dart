import 'package:equatable/equatable.dart';

class ExtractedBillingRules extends Equatable {
  const ExtractedBillingRules({
    this.currency,
    this.recurringPriceMinor,
    this.billingInterval,
    this.trialDays,
    this.firstPaidMonthDiscountPercent,
    this.discountDurationMonths,
    this.renewalPriceMinor,
    this.taxEnabled,
    this.quantity,
  });

  final String? currency;
  final int? recurringPriceMinor;
  final String? billingInterval;
  final int? trialDays;
  final int? firstPaidMonthDiscountPercent;
  final int? discountDurationMonths;
  final int? renewalPriceMinor;
  final bool? taxEnabled;
  final int? quantity;

  @override
  List<Object?> get props => [
    currency,
    recurringPriceMinor,
    billingInterval,
    trialDays,
    firstPaidMonthDiscountPercent,
    discountDurationMonths,
    renewalPriceMinor,
    taxEnabled,
    quantity,
  ];
}

class BillingPolicyAnalysis extends Equatable {
  const BillingPolicyAnalysis({
    required this.analysisStatus,
    required this.rules,
    this.assumptions = const [],
    this.clarificationQuestions = const [],
    this.unsupportedRequirements = const [],
  });

  final String analysisStatus;
  final ExtractedBillingRules rules;
  final List<String> assumptions;
  final List<String> clarificationQuestions;
  final List<String> unsupportedRequirements;

  bool get isComplete => analysisStatus == 'complete';
  bool get needsClarification => analysisStatus == 'needs_clarification';
  bool get isUnsupported => analysisStatus == 'unsupported';

  @override
  List<Object?> get props => [
    analysisStatus,
    rules,
    assumptions,
    clarificationQuestions,
    unsupportedRequirements,
  ];
}

class PolicyAnalysisResult extends Equatable {
  const PolicyAnalysisResult({
    required this.testSuiteId,
    required this.testSuiteStatus,
    required this.analysis,
  });

  final String testSuiteId;
  final String testSuiteStatus;
  final BillingPolicyAnalysis analysis;

  @override
  List<Object?> get props => [testSuiteId, testSuiteStatus, analysis];
}
