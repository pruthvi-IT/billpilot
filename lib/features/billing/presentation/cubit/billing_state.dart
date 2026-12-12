import 'package:equatable/equatable.dart';

import '../../domain/entities/billing_entities.dart';

sealed class BillingState extends Equatable {
  const BillingState();

  @override
  List<Object?> get props => [];
}

final class BillingInitial extends BillingState {
  const BillingInitial();
}

final class BillingLoading extends BillingState {
  const BillingLoading();
}

final class BillingLoaded extends BillingState {
  const BillingLoaded({
    this.config,
    this.usageSummary,
    this.invoicePreview,
    this.invoiceList,
    this.configError,
    this.usageError,
    this.previewError,
    this.invoicesError,
    this.usageStatusFilter,
    this.previewRetrievedAt,
    this.isRefreshing = false,
    this.isPreparingPayableInvoice = false,
    this.actionError,
  });

  final BillingConfigInfo? config;
  final UsageSummaryInfo? usageSummary;
  final InvoicePreviewInfo? invoicePreview;
  final BillingInvoiceListInfo? invoiceList;
  final String? configError;
  final String? usageError;
  final String? previewError;
  final String? invoicesError;
  final String? usageStatusFilter;
  final DateTime? previewRetrievedAt;
  final bool isRefreshing;
  final bool isPreparingPayableInvoice;
  final String? actionError;

  List<UsageEventItem> get filteredUsageEvents {
    final items = usageSummary?.items ?? const <UsageEventItem>[];
    if (usageStatusFilter == null) {
      return items;
    }
    return items
        .where((e) => e.status == usageStatusFilter)
        .toList(growable: false);
  }

  BillingLoaded copyWith({
    BillingConfigInfo? config,
    UsageSummaryInfo? usageSummary,
    InvoicePreviewInfo? invoicePreview,
    BillingInvoiceListInfo? invoiceList,
    String? configError,
    String? usageError,
    String? previewError,
    String? invoicesError,
    String? usageStatusFilter,
    bool clearUsageFilter = false,
    DateTime? previewRetrievedAt,
    bool? isRefreshing,
    bool? isPreparingPayableInvoice,
    String? actionError,
    bool clearActionError = false,
  }) {
    return BillingLoaded(
      config: config ?? this.config,
      usageSummary: usageSummary ?? this.usageSummary,
      invoicePreview: invoicePreview ?? this.invoicePreview,
      invoiceList: invoiceList ?? this.invoiceList,
      configError: configError ?? this.configError,
      usageError: usageError ?? this.usageError,
      previewError: previewError ?? this.previewError,
      invoicesError: invoicesError ?? this.invoicesError,
      usageStatusFilter: clearUsageFilter
          ? null
          : (usageStatusFilter ?? this.usageStatusFilter),
      previewRetrievedAt: previewRetrievedAt ?? this.previewRetrievedAt,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isPreparingPayableInvoice:
          isPreparingPayableInvoice ?? this.isPreparingPayableInvoice,
      actionError: clearActionError ? null : (actionError ?? this.actionError),
    );
  }

  @override
  List<Object?> get props => [
    config,
    usageSummary,
    invoicePreview,
    invoiceList,
    configError,
    usageError,
    previewError,
    invoicesError,
    usageStatusFilter,
    previewRetrievedAt,
    isRefreshing,
    isPreparingPayableInvoice,
    actionError,
  ];
}

final class BillingError extends BillingState {
  const BillingError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
