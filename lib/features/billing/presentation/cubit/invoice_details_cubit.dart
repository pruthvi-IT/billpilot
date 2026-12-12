import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/billing_repository.dart';
import 'invoice_details_state.dart';

class InvoiceDetailsCubit extends Cubit<InvoiceDetailsState> {
  InvoiceDetailsCubit({required BillingRepository billingRepository})
    : _billingRepository = billingRepository,
      super(const InvoiceDetailsInitial());

  final BillingRepository _billingRepository;

  Future<void> loadInvoice(
    String stripeInvoiceId, {
    bool isRefresh = false,
  }) async {
    final current = state;
    if (current is InvoiceDetailsLoading ||
        (current is InvoiceDetailsLoaded && current.isRefreshing)) {
      return;
    }

    if (isRefresh && current is InvoiceDetailsLoaded) {
      emit(current.copyWith(isRefreshing: true, clearActionError: true));
    } else {
      emit(const InvoiceDetailsLoading());
    }

    final result = await _billingRepository.getInvoice(stripeInvoiceId);
    if (isClosed) {
      return;
    }

    if (result.failure != null) {
      if (isRefresh && current is InvoiceDetailsLoaded) {
        emit(
          current.copyWith(
            isRefreshing: false,
            actionError: result.failure!.message,
          ),
        );
      } else {
        emit(InvoiceDetailsError(message: result.failure!.message));
      }
      return;
    }

    emit(InvoiceDetailsLoaded(invoice: result.invoice!, isRefreshing: false));
  }
}
