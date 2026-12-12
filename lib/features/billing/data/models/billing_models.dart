import '../../domain/entities/billing_entities.dart';

class BillingConfigCheckModel extends BillingConfigCheck {
  const BillingConfigCheckModel({
    required super.name,
    required super.passed,
    required super.detail,
  });

  factory BillingConfigCheckModel.fromJson(Map<String, dynamic> json) {
    return BillingConfigCheckModel(
      name: json['name'] as String,
      passed: json['passed'] as bool,
      detail: json['detail'] as String,
    );
  }
}

class BillingConfigInfoModel extends BillingConfigInfo {
  const BillingConfigInfoModel({
    required super.valid,
    required super.livemode,
    required super.usageReportingEnabled,
    required super.meterEventName,
    required super.unitPriceMinor,
    required super.currency,
    super.checks,
  });

  factory BillingConfigInfoModel.fromJson(Map<String, dynamic> json) {
    return BillingConfigInfoModel(
      valid: json['valid'] as bool,
      livemode: json['livemode'] as bool? ?? false,
      usageReportingEnabled: json['usage_reporting_enabled'] as bool,
      meterEventName: json['meter_event_name'] as String,
      unitPriceMinor: (json['unit_price_minor'] as num).toInt(),
      currency: json['currency'] as String,
      checks: (json['checks'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(BillingConfigCheckModel.fromJson)
          .toList(growable: false),
    );
  }
}

class UsageEventItemModel extends UsageEventItem {
  const UsageEventItemModel({
    required super.id,
    required super.executionId,
    required super.stripeCustomerId,
    required super.stripeEventIdentifier,
    required super.meterEventName,
    required super.quantity,
    required super.unitPriceMinor,
    required super.currency,
    required super.status,
    required super.retryCount,
    required super.createdAt,
    required super.updatedAt,
    super.lastError,
    super.reportedAt,
  });

  factory UsageEventItemModel.fromJson(Map<String, dynamic> json) {
    return UsageEventItemModel(
      id: json['id'] as String,
      executionId: json['execution_id'] as String,
      stripeCustomerId: json['stripe_customer_id'] as String,
      stripeEventIdentifier: json['stripe_event_identifier'] as String,
      meterEventName: json['meter_event_name'] as String,
      quantity: (json['quantity'] as num).toInt(),
      unitPriceMinor: (json['unit_price_minor'] as num).toInt(),
      currency: json['currency'] as String,
      status: json['status'] as String,
      retryCount: (json['retry_count'] as num).toInt(),
      lastError: json['last_error'] as String?,
      reportedAt: json['reported_at'] != null
          ? DateTime.parse(json['reported_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class UsageSummaryInfoModel extends UsageSummaryInfo {
  const UsageSummaryInfoModel({
    required super.totalEvents,
    required super.reportedCount,
    required super.pendingCount,
    required super.failedCount,
    required super.totalReportedAmountMinor,
    required super.currency,
    required super.items,
  });

  factory UsageSummaryInfoModel.fromJson(Map<String, dynamic> json) {
    return UsageSummaryInfoModel(
      totalEvents: (json['total_events'] as num).toInt(),
      reportedCount: (json['reported_count'] as num).toInt(),
      pendingCount: (json['pending_count'] as num).toInt(),
      failedCount: (json['failed_count'] as num).toInt(),
      totalReportedAmountMinor: (json['total_reported_amount_minor'] as num)
          .toInt(),
      currency: json['currency'] as String,
      items: (json['items'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(UsageEventItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

class InvoicePreviewLineItemModel extends InvoicePreviewLineItem {
  const InvoicePreviewLineItemModel({
    required super.amountMinor,
    required super.currency,
    super.description,
    super.quantity,
  });

  factory InvoicePreviewLineItemModel.fromJson(Map<String, dynamic> json) {
    return InvoicePreviewLineItemModel(
      description: json['description'] as String?,
      quantity: (json['quantity'] as num?)?.toInt(),
      amountMinor: (json['amount_minor'] as num).toInt(),
      currency: json['currency'] as String,
    );
  }
}

class InvoicePreviewInfoModel extends InvoicePreviewInfo {
  const InvoicePreviewInfoModel({
    required super.customerId,
    required super.subscriptionId,
    required super.currency,
    required super.amountDueMinor,
    required super.subtotalMinor,
    required super.totalMinor,
    super.periodStart,
    super.periodEnd,
    super.lines,
  });

  factory InvoicePreviewInfoModel.fromJson(Map<String, dynamic> json) {
    return InvoicePreviewInfoModel(
      customerId: json['customer_id'] as String,
      subscriptionId: json['subscription_id'] as String,
      currency: json['currency'] as String,
      amountDueMinor: (json['amount_due_minor'] as num).toInt(),
      subtotalMinor: (json['subtotal_minor'] as num).toInt(),
      totalMinor: (json['total_minor'] as num).toInt(),
      periodStart: (json['period_start'] as num?)?.toInt(),
      periodEnd: (json['period_end'] as num?)?.toInt(),
      lines: (json['lines'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(InvoicePreviewLineItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

class BillingInvoiceItemModel extends BillingInvoiceItem {
  const BillingInvoiceItemModel({
    required super.id,
    required super.stripeInvoiceId,
    required super.stripeCustomerId,
    required super.status,
    required super.currency,
    required super.amountDueMinor,
    required super.amountPaidMinor,
    required super.amountRemainingMinor,
    required super.createdAt,
    required super.updatedAt,
    super.stripeSubscriptionId,
    super.hostedInvoiceUrl,
    super.invoicePdf,
    super.paymentIntentId,
    super.paidAt,
    super.periodStart,
    super.periodEnd,
  });

  factory BillingInvoiceItemModel.fromJson(Map<String, dynamic> json) {
    return BillingInvoiceItemModel(
      id: json['id'] as String,
      stripeInvoiceId: json['stripe_invoice_id'] as String,
      stripeCustomerId: json['stripe_customer_id'] as String,
      stripeSubscriptionId: json['stripe_subscription_id'] as String?,
      status: json['status'] as String,
      currency: json['currency'] as String,
      amountDueMinor: (json['amount_due_minor'] as num).toInt(),
      amountPaidMinor: (json['amount_paid_minor'] as num).toInt(),
      amountRemainingMinor: (json['amount_remaining_minor'] as num).toInt(),
      hostedInvoiceUrl: json['hosted_invoice_url'] as String?,
      invoicePdf: json['invoice_pdf'] as String?,
      paymentIntentId: json['payment_intent_id'] as String?,
      paidAt: json['paid_at'] != null
          ? DateTime.parse(json['paid_at'] as String)
          : null,
      periodStart: json['period_start'] != null
          ? DateTime.parse(json['period_start'] as String)
          : null,
      periodEnd: json['period_end'] != null
          ? DateTime.parse(json['period_end'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class BillingInvoiceListInfoModel extends BillingInvoiceListInfo {
  const BillingInvoiceListInfoModel({
    required super.total,
    required super.paidCount,
    required super.openCount,
    required super.totalPaidMinor,
    required super.currency,
    required super.items,
  });

  factory BillingInvoiceListInfoModel.fromJson(Map<String, dynamic> json) {
    return BillingInvoiceListInfoModel(
      total: (json['total'] as num).toInt(),
      paidCount: (json['paid_count'] as num).toInt(),
      openCount: (json['open_count'] as num).toInt(),
      totalPaidMinor: (json['total_paid_minor'] as num).toInt(),
      currency: json['currency'] as String,
      items: (json['items'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(BillingInvoiceItemModel.fromJson)
          .toList(growable: false),
    );
  }
}
