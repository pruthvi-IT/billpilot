import '../../domain/entities/test_scenario.dart';

class ExpectedAssertionsModel extends ExpectedAssertions {
  const ExpectedAssertionsModel({
    required super.assertionKey,
    required super.expectedAmountMinor,
    required super.currency,
    super.descriptions,
    required super.businessRationale,
  });

  factory ExpectedAssertionsModel.fromJson(Map<String, dynamic> json) {
    return ExpectedAssertionsModel(
      assertionKey: json['assertion_key'] as String? ?? 'invoice_total',
      expectedAmountMinor:
          (json['expected_amount_minor'] as num?)?.toInt() ?? 0,
      currency: json['currency'] as String? ?? 'USD',
      descriptions: (json['descriptions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      businessRationale: json['business_rationale'] as String? ?? '',
    );
  }
}

class ScenarioParametersModel extends ScenarioParameters {
  const ScenarioParametersModel({
    required super.trialDays,
    required super.advanceDays,
    required super.billingCycleIndex,
    super.preconditions,
  });

  factory ScenarioParametersModel.fromJson(Map<String, dynamic> json) {
    return ScenarioParametersModel(
      trialDays: (json['trial_days'] as num?)?.toInt() ?? 0,
      advanceDays: (json['advance_days'] as num?)?.toInt() ?? 0,
      billingCycleIndex: (json['billing_cycle_index'] as num?)?.toInt() ?? 0,
      preconditions: (json['preconditions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }
}

class TestScenarioModel extends TestScenario {
  const TestScenarioModel({
    required super.id,
    required super.testSuiteId,
    required super.name,
    super.description,
    required super.scenarioType,
    required super.executionOrder,
    required super.parameters,
    required super.expectedAssertions,
    required super.createdAt,
  });

  factory TestScenarioModel.fromJson(Map<String, dynamic> json) {
    return TestScenarioModel(
      id: json['id'] as String,
      testSuiteId: json['test_suite_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      scenarioType: json['scenario_type'] as String,
      executionOrder: (json['execution_order'] as num).toInt(),
      parameters: ScenarioParametersModel.fromJson(
        json['parameters'] as Map<String, dynamic>? ?? const {},
      ),
      expectedAssertions: ExpectedAssertionsModel.fromJson(
        json['expected_assertions'] as Map<String, dynamic>? ?? const {},
      ),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
