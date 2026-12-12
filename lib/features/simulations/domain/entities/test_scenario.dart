import 'package:equatable/equatable.dart';

class ExpectedAssertions extends Equatable {
  const ExpectedAssertions({
    required this.assertionKey,
    required this.expectedAmountMinor,
    required this.currency,
    this.descriptions = const [],
    required this.businessRationale,
  });

  final String assertionKey;
  final int expectedAmountMinor;
  final String currency;
  final List<String> descriptions;
  final String businessRationale;

  @override
  List<Object?> get props => [
    assertionKey,
    expectedAmountMinor,
    currency,
    descriptions,
    businessRationale,
  ];
}

class ScenarioParameters extends Equatable {
  const ScenarioParameters({
    required this.trialDays,
    required this.advanceDays,
    required this.billingCycleIndex,
    this.preconditions = const [],
  });

  final int trialDays;
  final int advanceDays;
  final int billingCycleIndex;
  final List<String> preconditions;

  @override
  List<Object?> get props => [
    trialDays,
    advanceDays,
    billingCycleIndex,
    preconditions,
  ];
}

class TestScenario extends Equatable {
  const TestScenario({
    required this.id,
    required this.testSuiteId,
    required this.name,
    this.description,
    required this.scenarioType,
    required this.executionOrder,
    required this.parameters,
    required this.expectedAssertions,
    required this.createdAt,
  });

  final String id;
  final String testSuiteId;
  final String name;
  final String? description;
  final String scenarioType;
  final int executionOrder;
  final ScenarioParameters parameters;
  final ExpectedAssertions expectedAssertions;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    testSuiteId,
    name,
    description,
    scenarioType,
    executionOrder,
    parameters,
    expectedAssertions,
    createdAt,
  ];
}
