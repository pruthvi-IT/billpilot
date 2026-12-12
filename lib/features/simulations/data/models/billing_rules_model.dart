import '../../domain/entities/billing_rules.dart';

class ExtractedBillingRulesModel extends ExtractedBillingRules {
  const ExtractedBillingRulesModel({
    super.currency,
    super.recurringPriceMinor,
    super.billingInterval,
    super.trialDays,
    super.firstPaidMonthDiscountPercent,
    super.discountDurationMonths,
    super.renewalPriceMinor,
    super.taxEnabled,
    super.quantity,
  });

  factory ExtractedBillingRulesModel.fromJson(Map<String, dynamic> json) {
    return ExtractedBillingRulesModel(
      currency: json['currency'] as String?,
      recurringPriceMinor: (json['recurring_price_minor'] as num?)?.toInt(),
      billingInterval: json['billing_interval'] as String?,
      trialDays: (json['trial_days'] as num?)?.toInt(),
      firstPaidMonthDiscountPercent:
          (json['first_paid_month_discount_percent'] as num?)?.toInt(),
      discountDurationMonths: (json['discount_duration_months'] as num?)
          ?.toInt(),
      renewalPriceMinor: (json['renewal_price_minor'] as num?)?.toInt(),
      taxEnabled: json['tax_enabled'] as bool?,
      quantity: (json['quantity'] as num?)?.toInt(),
    );
  }
}

class BillingPolicyAnalysisModel extends BillingPolicyAnalysis {
  const BillingPolicyAnalysisModel({
    required super.analysisStatus,
    required super.rules,
    super.assumptions,
    super.clarificationQuestions,
    super.unsupportedRequirements,
  });

  factory BillingPolicyAnalysisModel.fromJson(Map<String, dynamic> json) {
    return BillingPolicyAnalysisModel(
      analysisStatus: json['analysis_status'] as String,
      rules: ExtractedBillingRulesModel.fromJson(
        (json['rules'] as Map<String, dynamic>? ?? const {}),
      ),
      assumptions: (json['assumptions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      clarificationQuestions:
          (json['clarification_questions'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(growable: false),
      unsupportedRequirements:
          (json['unsupported_requirements'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(growable: false),
    );
  }
}

class PolicyAnalysisResultModel extends PolicyAnalysisResult {
  const PolicyAnalysisResultModel({
    required super.testSuiteId,
    required super.testSuiteStatus,
    required super.analysis,
  });

  factory PolicyAnalysisResultModel.fromJson(Map<String, dynamic> json) {
    return PolicyAnalysisResultModel(
      testSuiteId: json['test_suite_id'] as String,
      testSuiteStatus: json['test_suite_status'] as String,
      analysis: BillingPolicyAnalysisModel.fromJson(
        json['analysis'] as Map<String, dynamic>,
      ),
    );
  }
}
