import 'package:equatable/equatable.dart';

import '../../domain/entities/billing_entities.dart';

sealed class InvoiceDetailsState extends Equatable {
  const InvoiceDetailsState();

  @override
  List<Object?> get props => [];
}

final class InvoiceDetailsInitial extends InvoiceDetailsState {
  const InvoiceDetailsInitial();
}

final class InvoiceDetailsLoading extends InvoiceDetailsState {
  const InvoiceDetailsLoading();
}

final class InvoiceDetailsLoaded extends InvoiceDetailsState {
  const InvoiceDetailsLoaded({
    required this.invoice,
    this.isRefreshing = false,
    this.actionError,
  });

  final BillingInvoiceItem invoice;
  final bool isRefreshing;
  final String? actionError;

  InvoiceDetailsLoaded copyWith({
    BillingInvoiceItem? invoice,
    bool? isRefreshing,
    String? actionError,
    bool clearActionError = false,
  }) {
    return InvoiceDetailsLoaded(
      invoice: invoice ?? this.invoice,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      actionError: clearActionError ? null : (actionError ?? this.actionError),
    );
  }

  @override
  List<Object?> get props => [invoice, isRefreshing, actionError];
}

final class InvoiceDetailsError extends InvoiceDetailsState {
  const InvoiceDetailsError({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
