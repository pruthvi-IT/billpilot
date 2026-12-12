import '../../../../core/errors/failure.dart';
import '../entities/billing_entities.dart';

typedef BillingConfigResult = ({BillingConfigInfo? config, Failure? failure});
typedef UsageSummaryResult = ({UsageSummaryInfo? summary, Failure? failure});
typedef InvoicePreviewResult = ({
  InvoicePreviewInfo? preview,
  Failure? failure,
});
typedef BillingInvoiceListResult = ({
  BillingInvoiceListInfo? invoices,
  Failure? failure,
});
typedef BillingInvoiceResult = ({
  BillingInvoiceItem? invoice,
  Failure? failure,
});

abstract interface class BillingRepository {
  Future<BillingConfigResult> validateConfiguration();

  Future<UsageSummaryResult> listUsageEvents({int limit = 50, int offset = 0});

  Future<InvoicePreviewResult> getInvoicePreview();

  Future<BillingInvoiceListResult> listInvoices({bool syncFromStripe = true});

  Future<BillingInvoiceResult> getInvoice(String stripeInvoiceId);

  Future<BillingInvoiceResult> getOrPreparePayableInvoice();
}
