import 'package:equatable/equatable.dart';

class TestExecution extends Equatable {
  const TestExecution({
    required this.id,
    required this.testSuiteId,
    required this.status,
    required this.inputSnapshot,
    required this.createdAt,
    required this.updatedAt,
    this.stripeTestClockId,
    this.stripeCustomerId,
    this.stripeSubscriptionId,
    this.startedAt,
    this.completedAt,
    this.errorMessage,
    this.currentStage,
    this.attemptCount = 0,
  });

  final String id;
  final String testSuiteId;
  final String status;
  final Map<String, dynamic> inputSnapshot;
  final String? stripeTestClockId;
  final String? stripeCustomerId;
  final String? stripeSubscriptionId;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? errorMessage;
  final String? currentStage;
  final int attemptCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isQueued => status == 'queued' || status == 'pending';

  bool get isTerminal =>
      status == 'completed' || status == 'failed' || status == 'cancelled';

  bool get isCompleted => status == 'completed';

  int? get durationSeconds {
    if (startedAt == null || completedAt == null) {
      return null;
    }
    final diff = completedAt!.difference(startedAt!).inSeconds;
    return diff < 0 ? 0 : diff;
  }

  String? get snapshotSuiteName =>
      inputSnapshot['test_suite_name'] as String? ??
      inputSnapshot['suite_name'] as String?;

  String? get snapshotProjectId => inputSnapshot['project_id'] as String?;

  int get scenarioCount {
    final scenarios = inputSnapshot['scenarios'];
    if (scenarios is List) {
      return scenarios.length;
    }
    return 0;
  }

  Map<String, dynamic>? get stripeEvidence {
    final ev =
        inputSnapshot['simulation_evidence'] ??
        inputSnapshot['stripe_evidence'];
    return ev is Map<String, dynamic> ? ev : null;
  }

  @override
  List<Object?> get props => [
    id,
    testSuiteId,
    status,
    currentStage,
    attemptCount,
    inputSnapshot,
    stripeTestClockId,
    stripeCustomerId,
    stripeSubscriptionId,
    startedAt,
    completedAt,
    errorMessage,
    createdAt,
    updatedAt,
  ];
}

class PaginatedExecutions extends Equatable {
  const PaginatedExecutions({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<TestExecution> items;
  final int total;
  final int limit;
  final int offset;

  @override
  List<Object?> get props => [items, total, limit, offset];
}

class ExecutionUsageInfo extends Equatable {
  const ExecutionUsageInfo({
    required this.id,
    required this.executionId,
    required this.status,
    required this.quantity,
    required this.unitPriceMinor,
    required this.currency,
    required this.stripeEventIdentifier,
    required this.meterEventName,
    this.reportedAt,
    this.lastError,
  });

  final String id;
  final String executionId;
  final String status;
  final int quantity;
  final int unitPriceMinor;
  final String currency;
  final String stripeEventIdentifier;
  final String meterEventName;
  final DateTime? reportedAt;
  final String? lastError;

  @override
  List<Object?> get props => [
    id,
    executionId,
    status,
    quantity,
    unitPriceMinor,
    currency,
    stripeEventIdentifier,
    meterEventName,
    reportedAt,
    lastError,
  ];
}
