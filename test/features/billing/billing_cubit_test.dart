import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/core/utils/external_url_launcher.dart';
import 'package:billpilot/features/billing/data/models/billing_models.dart';
import 'package:billpilot/features/billing/domain/entities/billing_entities.dart';
import 'package:billpilot/features/billing/domain/repositories/billing_repository.dart';
import 'package:billpilot/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:billpilot/features/billing/presentation/cubit/billing_state.dart';
import 'package:billpilot/features/billing/presentation/cubit/invoice_details_cubit.dart';
import 'package:billpilot/features/billing/presentation/cubit/invoice_details_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockBillingRepository extends Mock implements BillingRepository {}

void main() {
  late MockBillingRepository repo;

  setUp(() {
    repo = MockBillingRepository();
  });

  final sampleEvent = UsageEventItem(
    id: 'u-1',
    executionId: 'exec-1',
    stripeCustomerId: 'cus_1',
    stripeEventIdentifier: 'billpilot_exec_exec-1',
    meterEventName: 'billingcrash_completed_test_suites',
    quantity: 1,
    unitPriceMinor: 200,
    currency: 'USD',
    status: 'reported',
    retryCount: 0,
    reportedAt: DateTime.utc(2026, 12, 12, 9, 5),
    createdAt: DateTime.utc(2026, 12, 12, 9, 5),
    updatedAt: DateTime.utc(2026, 12, 12, 9, 5),
  );

  final sampleOpenInvoice = BillingInvoiceItem(
    id: 'inv-db-1',
    stripeInvoiceId: 'in_open_123',
    stripeCustomerId: 'cus_1',
    stripeSubscriptionId: 'sub_1',
    status: 'open',
    currency: 'USD',
    amountDueMinor: 200,
    amountPaidMinor: 0,
    amountRemainingMinor: 200,
    hostedInvoiceUrl: 'https://invoice.stripe.com/i/acct_123/test',
    invoicePdf: 'https://pay.stripe.com/invoice/acct_123/pdf',
    createdAt: DateTime.utc(2026, 12, 12, 9, 10),
    updatedAt: DateTime.utc(2026, 12, 12, 9, 10),
  );

  test('BrowserExternalUrlLauncher validates Stripe HTTPS domains', () {
    const launcher = BrowserExternalUrlLauncher();
    expect(
      launcher.isAllowedStripeUrl('https://invoice.stripe.com/i/test'),
      isTrue,
    );
    expect(launcher.isAllowedStripeUrl('https://pay.stripe.com/pdf'), isTrue);
    expect(
      launcher.isAllowedStripeUrl('http://invoice.stripe.com/i/test'),
      isFalse,
    );
    expect(launcher.isAllowedStripeUrl('https://evil.example.com'), isFalse);
  });

  test('Billing models parse backend JSON accurately', () {
    final config = BillingConfigInfoModel.fromJson({
      'valid': true,
      'livemode': false,
      'usage_reporting_enabled': true,
      'meter_event_name': 'billingcrash_completed_test_suites',
      'unit_price_minor': 200,
      'currency': 'USD',
      'checks': [
        {'name': 'meter', 'passed': true, 'detail': 'Active'},
      ],
    });
    expect(config.unitPriceMinor, 200);

    final preview = InvoicePreviewInfoModel.fromJson({
      'customer_id': 'cus_1',
      'subscription_id': 'sub_1',
      'currency': 'USD',
      'amount_due_minor': 200,
      'subtotal_minor': 200,
      'total_minor': 200,
      'period_start': 1765497600,
      'period_end': 1768176000,
      'lines': [
        {
          'description': 'BillPilot Usage',
          'quantity': 1,
          'amount_minor': 200,
          'currency': 'USD',
        },
      ],
    });
    expect(preview.totalMinor, 200);
    expect(preview.lines.single.quantity, 1);

    final list = BillingInvoiceListInfoModel.fromJson({
      'total': 1,
      'paid_count': 0,
      'open_count': 1,
      'total_paid_minor': 0,
      'currency': 'USD',
      'items': [
        {
          'id': 'inv-db-1',
          'stripe_invoice_id': 'in_open_123',
          'stripe_customer_id': 'cus_1',
          'status': 'open',
          'currency': 'USD',
          'amount_due_minor': 200,
          'amount_paid_minor': 0,
          'amount_remaining_minor': 200,
          'hosted_invoice_url': 'https://invoice.stripe.com/i/test',
          'created_at': '2026-12-12T09:10:00Z',
          'updated_at': '2026-12-12T09:10:00Z',
        },
      ],
    });
    expect(list.totalOutstandingMinor, 200);
    expect(list.items.single.isPayable, isTrue);
  });

  test('BillingCubit handles partial API failure gracefully', () async {
    when(() => repo.validateConfiguration()).thenAnswer(
      (_) async => (
        config: const BillingConfigInfo(
          valid: true,
          livemode: false,
          usageReportingEnabled: true,
          meterEventName: 'billingcrash_completed_test_suites',
          unitPriceMinor: 200,
          currency: 'USD',
        ),
        failure: null,
      ),
    );
    when(() => repo.listUsageEvents(limit: 50, offset: 0)).thenAnswer(
      (_) async => (
        summary: UsageSummaryInfo(
          totalEvents: 1,
          reportedCount: 1,
          pendingCount: 0,
          failedCount: 0,
          totalReportedAmountMinor: 200,
          currency: 'USD',
          items: [sampleEvent],
        ),
        failure: null,
      ),
    );
    when(() => repo.getInvoicePreview()).thenAnswer(
      (_) async => (
        preview: null,
        failure: const ServerFailure(message: 'Preview unavailable'),
      ),
    );
    when(() => repo.listInvoices(syncFromStripe: true)).thenAnswer(
      (_) async => (
        invoices: BillingInvoiceListInfo(
          total: 1,
          paidCount: 0,
          openCount: 1,
          totalPaidMinor: 0,
          currency: 'USD',
          items: [sampleOpenInvoice],
        ),
        failure: null,
      ),
    );

    final cubit = BillingCubit(billingRepository: repo);
    await cubit.loadBilling();
    expect(cubit.state, isA<BillingLoaded>());
    final loaded = cubit.state as BillingLoaded;
    expect(loaded.usageSummary?.reportedCount, 1);
    expect(loaded.previewError, 'Preview unavailable');
    expect(loaded.invoiceList?.openCount, 1);
    await cubit.close();
  });

  test('InvoiceDetailsCubit loads and refreshes invoice', () async {
    when(
      () => repo.getInvoice('in_open_123'),
    ).thenAnswer((_) async => (invoice: sampleOpenInvoice, failure: null));

    final cubit = InvoiceDetailsCubit(billingRepository: repo);
    await cubit.loadInvoice('in_open_123');
    expect(cubit.state, isA<InvoiceDetailsLoaded>());
    expect(
      (cubit.state as InvoiceDetailsLoaded).invoice.stripeInvoiceId,
      'in_open_123',
    );
    await cubit.close();
  });
}
