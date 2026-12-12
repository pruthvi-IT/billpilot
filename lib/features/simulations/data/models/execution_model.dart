import '../../domain/entities/execution.dart';

class TestExecutionModel extends TestExecution {
  const TestExecutionModel({
    required super.id,
    required super.testSuiteId,
    required super.status,
    required super.inputSnapshot,
    required super.createdAt,
    required super.updatedAt,
    super.stripeTestClockId,
    super.stripeCustomerId,
    super.stripeSubscriptionId,
    super.startedAt,
    super.completedAt,
    super.errorMessage,
    super.currentStage,
    super.attemptCount,
  });

  factory TestExecutionModel.fromJson(Map<String, dynamic> json) {
    return TestExecutionModel(
      id: json['id'] as String,
      testSuiteId: json['test_suite_id'] as String,
      status: json['status'] as String,
      inputSnapshot:
          (json['input_snapshot'] as Map<String, dynamic>?) ?? const {},
      stripeTestClockId: json['stripe_test_clock_id'] as String?,
      stripeCustomerId: json['stripe_customer_id'] as String?,
      stripeSubscriptionId: json['stripe_subscription_id'] as String?,
      startedAt: json['started_at'] != null
          ? DateTime.parse(json['started_at'] as String)
          : null,
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      errorMessage: json['error_message'] as String?,
      currentStage: json['current_stage'] as String?,
      attemptCount: (json['attempt_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class PaginatedExecutionsModel extends PaginatedExecutions {
  const PaginatedExecutionsModel({
    required super.items,
    required super.total,
    required super.limit,
    required super.offset,
  });

  factory PaginatedExecutionsModel.fromJson(Map<String, dynamic> json) {
    final itemsJson = (json['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    return PaginatedExecutionsModel(
      items: itemsJson.map(TestExecutionModel.fromJson).toList(growable: false),
      total: (json['total'] as num?)?.toInt() ?? itemsJson.length,
      limit: (json['limit'] as num?)?.toInt() ?? 20,
      offset: (json['offset'] as num?)?.toInt() ?? 0,
    );
  }
}

class ExecutionUsageInfoModel extends ExecutionUsageInfo {
  const ExecutionUsageInfoModel({
    required super.id,
    required super.executionId,
    required super.status,
    required super.quantity,
    required super.unitPriceMinor,
    required super.currency,
    required super.stripeEventIdentifier,
    required super.meterEventName,
    super.reportedAt,
    super.lastError,
  });

  factory ExecutionUsageInfoModel.fromJson(Map<String, dynamic> json) {
    return ExecutionUsageInfoModel(
      id: json['id'] as String,
      executionId: json['execution_id'] as String,
      status: json['status'] as String,
      quantity: (json['quantity'] as num).toInt(),
      unitPriceMinor: (json['unit_price_minor'] as num).toInt(),
      currency: json['currency'] as String,
      stripeEventIdentifier: json['stripe_event_identifier'] as String,
      meterEventName: json['meter_event_name'] as String,
      reportedAt: json['reported_at'] != null
          ? DateTime.parse(json['reported_at'] as String)
          : null,
      lastError: json['last_error'] as String?,
    );
  }
}
