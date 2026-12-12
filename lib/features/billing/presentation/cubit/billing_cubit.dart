import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/billing_entities.dart';
import '../../domain/repositories/billing_repository.dart';
import 'billing_state.dart';

class BillingCubit extends Cubit<BillingState> {
  BillingCubit({required BillingRepository billingRepository})
    : _billingRepository = billingRepository,
      super(const BillingInitial());

  final BillingRepository _billingRepository;

  Future<void> loadBilling({bool isRefresh = false}) async {
    final current = state;
    if (current is BillingLoading ||
        (current is BillingLoaded && current.isRefreshing)) {
      return;
    }

    if (isRefresh && current is BillingLoaded) {
      emit(current.copyWith(isRefreshing: true, clearActionError: true));
    } else {
      emit(const BillingLoading());
    }

    final configFuture = _billingRepository.validateConfiguration();
    final usageFuture = _billingRepository.listUsageEvents(
      limit: 50,
      offset: 0,
    );
    final previewFuture = _billingRepository.getInvoicePreview();
    final invoicesFuture = _billingRepository.listInvoices(
      syncFromStripe: true,
    );

    final configRes = await configFuture;
    final usageRes = await usageFuture;
    final previewRes = await previewFuture;
    final invoicesRes = await invoicesFuture;

    if (isClosed) {
      return;
    }

    final allFailed =
        configRes.config == null &&
        usageRes.summary == null &&
        previewRes.preview == null &&
        invoicesRes.invoices == null;

    if (allFailed) {
      final msg =
          usageRes.failure?.message ??
          invoicesRes.failure?.message ??
          previewRes.failure?.message ??
          configRes.failure?.message ??
          'Unable to load billing data.';
      if (isRefresh && current is BillingLoaded) {
        emit(current.copyWith(isRefreshing: false, actionError: msg));
      } else {
        emit(BillingError(message: msg));
      }
      return;
    }

    emit(
      BillingLoaded(
        config: configRes.config,
        usageSummary: usageRes.summary,
        invoicePreview: previewRes.preview,
        invoiceList: invoicesRes.invoices,
        configError: configRes.failure?.message,
        usageError: usageRes.failure?.message,
        previewError: previewRes.failure?.message,
        invoicesError: invoicesRes.failure?.message,
        usageStatusFilter: current is BillingLoaded
            ? current.usageStatusFilter
            : null,
        previewRetrievedAt: previewRes.preview != null ? DateTime.now() : null,
        isRefreshing: false,
      ),
    );
  }

  Future<void> refresh() => loadBilling(isRefresh: true);

  void setUsageStatusFilter(String? status) {
    final current = state;
    if (current is BillingLoaded) {
      if (status == null) {
        emit(current.copyWith(clearUsageFilter: true));
      } else {
        emit(current.copyWith(usageStatusFilter: status));
      }
    }
  }

  Future<BillingInvoiceItem?> preparePayableInvoice() async {
    final current = state;
    if (current is! BillingLoaded || current.isPreparingPayableInvoice) {
      return null;
    }
    emit(
      current.copyWith(isPreparingPayableInvoice: true, clearActionError: true),
    );

    final res = await _billingRepository.getOrPreparePayableInvoice();
    if (isClosed) {
      return res.invoice;
    }

    if (res.failure != null) {
      emit(
        current.copyWith(
          isPreparingPayableInvoice: false,
          actionError: res.failure!.message,
        ),
      );
      return null;
    }

    final refreshedInvoices = await _billingRepository.listInvoices(
      syncFromStripe: true,
    );
    if (isClosed) {
      return res.invoice;
    }

    emit(
      current.copyWith(
        isPreparingPayableInvoice: false,
        invoiceList: refreshedInvoices.invoices ?? current.invoiceList,
      ),
    );
    return res.invoice;
  }
}
