import 'package:equatable/equatable.dart';

class BillingConfigCheck extends Equatable {
  const BillingConfigCheck({
    required this.name,
    required this.passed,
    required this.detail,
  });

  final String name;
  final bool passed;
  final String detail;

  @override
  List<Object?> get props => [name, passed, detail];
}

class BillingConfigInfo extends Equatable {
  const BillingConfigInfo({
    required this.valid,
    required this.livemode,
    required this.usageReportingEnabled,
    required this.meterEventName,
    required this.unitPriceMinor,
    required this.currency,
    this.checks = const [],
  });

  final bool valid;
  final bool livemode;
  final bool usageReportingEnabled;
  final String meterEventName;
  final int unitPriceMinor;
  final String currency;
  final List<BillingConfigCheck> checks;

  @override
  List<Object?> get props => [
    valid,
    livemode,
    usageReportingEnabled,
    meterEventName,
    unitPriceMinor,
    currency,
    checks,
  ];
}

class UsageEventItem extends Equatable {
  const UsageEventItem({
    required this.id,
    required this.executionId,
    required this.stripeCustomerId,
    required this.stripeEventIdentifier,
    required this.meterEventName,
    required this.quantity,
    required this.unitPriceMinor,
    required this.currency,
    required this.status,
    required this.retryCount,
    required this.createdAt,
    required this.updatedAt,
    this.lastError,
    this.reportedAt,
  });

  final String id;
  final String executionId;
  final String stripeCustomerId;
  final String stripeEventIdentifier;
  final String meterEventName;
  final int quantity;
  final int unitPriceMinor;
  final String currency;
  final String status;
  final int retryCount;
  final String? lastError;
  final DateTime? reportedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  int get totalChargeMinor => quantity * unitPriceMinor;

  @override
  List<Object?> get props => [
    id,
    executionId,
    stripeCustomerId,
    stripeEventIdentifier,
    meterEventName,
    quantity,
    unitPriceMinor,
    currency,
    status,
    retryCount,
    lastError,
    reportedAt,
    createdAt,
    updatedAt,
  ];
}

class UsageSummaryInfo extends Equatable {
  const UsageSummaryInfo({
    required this.totalEvents,
    required this.reportedCount,
    required this.pendingCount,
    required this.failedCount,
    required this.totalReportedAmountMinor,
    required this.currency,
    required this.items,
  });

  final int totalEvents;
  final int reportedCount;
  final int pendingCount;
  final int failedCount;
  final int totalReportedAmountMinor;
  final String currency;
  final List<UsageEventItem> items;

  @override
  List<Object?> get props => [
    totalEvents,
    reportedCount,
    pendingCount,
    failedCount,
    totalReportedAmountMinor,
    currency,
    items,
  ];
}

class InvoicePreviewLineItem extends Equatable {
  const InvoicePreviewLineItem({
    required this.amountMinor,
    required this.currency,
    this.description,
    this.quantity,
  });

  final String? description;
  final int? quantity;
  final int amountMinor;
  final String currency;

  @override
  List<Object?> get props => [description, quantity, amountMinor, currency];
}

class InvoicePreviewInfo extends Equatable {
  const InvoicePreviewInfo({
    required this.customerId,
    required this.subscriptionId,
    required this.currency,
    required this.amountDueMinor,
    required this.subtotalMinor,
    required this.totalMinor,
    this.periodStart,
    this.periodEnd,
    this.lines = const [],
  });

  final String customerId;
  final String subscriptionId;
  final String currency;
  final int amountDueMinor;
  final int subtotalMinor;
  final int totalMinor;
  final int? periodStart;
  final int? periodEnd;
  final List<InvoicePreviewLineItem> lines;

  DateTime? get periodStartDate => periodStart == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(periodStart! * 1000, isUtc: true);

  DateTime? get periodEndDate => periodEnd == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(periodEnd! * 1000, isUtc: true);

  @override
  List<Object?> get props => [
    customerId,
    subscriptionId,
    currency,
    amountDueMinor,
    subtotalMinor,
    totalMinor,
    periodStart,
    periodEnd,
    lines,
  ];
}

class BillingInvoiceItem extends Equatable {
  const BillingInvoiceItem({
    required this.id,
    required this.stripeInvoiceId,
    required this.stripeCustomerId,
    required this.status,
    required this.currency,
    required this.amountDueMinor,
    required this.amountPaidMinor,
    required this.amountRemainingMinor,
    required this.createdAt,
    required this.updatedAt,
    this.stripeSubscriptionId,
    this.hostedInvoiceUrl,
    this.invoicePdf,
    this.paymentIntentId,
    this.paidAt,
    this.periodStart,
    this.periodEnd,
  });

  final String id;
  final String stripeInvoiceId;
  final String stripeCustomerId;
  final String? stripeSubscriptionId;
  final String status;
  final String currency;
  final int amountDueMinor;
  final int amountPaidMinor;
  final int amountRemainingMinor;
  final String? hostedInvoiceUrl;
  final String? invoicePdf;
  final String? paymentIntentId;
  final DateTime? paidAt;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPayable =>
      status == 'open' &&
      amountRemainingMinor > 0 &&
      hostedInvoiceUrl != null &&
      hostedInvoiceUrl!.isNotEmpty;

  bool get isPaid => status == 'paid';

  @override
  List<Object?> get props => [
    id,
    stripeInvoiceId,
    stripeCustomerId,
    stripeSubscriptionId,
    status,
    currency,
    amountDueMinor,
    amountPaidMinor,
    amountRemainingMinor,
    hostedInvoiceUrl,
    invoicePdf,
    paymentIntentId,
    paidAt,
    periodStart,
    periodEnd,
    createdAt,
    updatedAt,
  ];
}

class BillingInvoiceListInfo extends Equatable {
  const BillingInvoiceListInfo({
    required this.total,
    required this.paidCount,
    required this.openCount,
    required this.totalPaidMinor,
    required this.currency,
    required this.items,
  });

  final int total;
  final int paidCount;
  final int openCount;
  final int totalPaidMinor;
  final String currency;
  final List<BillingInvoiceItem> items;

  int get totalOutstandingMinor => items
      .where((i) => i.status == 'open')
      .fold(0, (sum, i) => sum + i.amountRemainingMinor);

  @override
  List<Object?> get props => [
    total,
    paidCount,
    openCount,
    totalPaidMinor,
    currency,
    items,
  ];
}
