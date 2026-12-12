import 'package:billpilot/core/di/injection.dart';
import 'package:billpilot/core/theme/app_theme.dart';
import 'package:billpilot/core/utils/external_url_launcher.dart';
import 'package:billpilot/features/billing/domain/entities/billing_entities.dart';
import 'package:billpilot/features/billing/domain/repositories/billing_repository.dart';
import 'package:billpilot/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:billpilot/features/billing/presentation/cubit/invoice_details_cubit.dart';
import 'package:billpilot/features/billing/presentation/pages/billing_page.dart';
import 'package:billpilot/features/billing/presentation/pages/invoice_details_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockBillingRepository extends Mock implements BillingRepository {}

class MockUrlLauncher extends Mock implements ExternalUrlLauncher {}

void main() {
  late MockBillingRepository repo;
  late MockUrlLauncher urlLauncher;

  final openInvoice = BillingInvoiceItem(
    id: 'inv-1',
    stripeInvoiceId: 'in_open_123',
    stripeCustomerId: 'cus_1',
    stripeSubscriptionId: 'sub_1',
    status: 'open',
    currency: 'USD',
    amountDueMinor: 200,
    amountPaidMinor: 0,
    amountRemainingMinor: 200,
    hostedInvoiceUrl: 'https://invoice.stripe.com/i/test',
    invoicePdf: 'https://pay.stripe.com/invoice/pdf',
    createdAt: DateTime.utc(2026, 12, 12, 9, 10),
    updatedAt: DateTime.utc(2026, 12, 12, 9, 10),
  );

  final usageEvent = UsageEventItem(
    id: 'u-1',
    executionId: 'exec-12345678',
    stripeCustomerId: 'cus_1',
    stripeEventIdentifier: 'billpilot_exec_1',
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

  setUp(() async {
    await getIt.reset();
    repo = MockBillingRepository();
    urlLauncher = MockUrlLauncher();

    when(() => urlLauncher.isAllowedStripeUrl(any())).thenReturn(true);
    when(() => urlLauncher.openInNewTab(any())).thenAnswer((_) async => true);

    getIt.registerSingleton<ExternalUrlLauncher>(urlLauncher);
    getIt.registerFactory<BillingCubit>(
      () => BillingCubit(billingRepository: repo),
    );
    getIt.registerFactory<InvoiceDetailsCubit>(
      () => InvoiceDetailsCubit(billingRepository: repo),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget wrap(Widget child) {
    return MediaQuery(
      data: const MediaQueryData(size: Size(1440, 900)),
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets(
    'BillingPage renders pricing, summary, preview estimate, invoices, and usage',
    (tester) async {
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
            items: [usageEvent],
          ),
          failure: null,
        ),
      );
      when(() => repo.getInvoicePreview()).thenAnswer(
        (_) async => (
          preview: const InvoicePreviewInfo(
            customerId: 'cus_1',
            subscriptionId: 'sub_1',
            currency: 'USD',
            amountDueMinor: 200,
            subtotalMinor: 200,
            totalMinor: 200,
          ),
          failure: null,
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
            items: [openInvoice],
          ),
          failure: null,
        ),
      );

      await tester.binding.setSurfaceSize(const Size(1440, 900));
      await tester.pumpWidget(wrap(const BillingPage()));
      await tester.pumpAndSettle();

      expect(find.text('Usage & Billing'), findsOneWidget);
      expect(find.text(r'$2.00 / completed test suite'), findsOneWidget);
      expect(find.text('Estimate Only'), findsOneWidget);
      expect(find.text('in_open_123'), findsOneWidget);
      expect(find.text('Pay Invoice'), findsOneWidget);
      expect(find.text('billpilot_exec_1'), findsOneWidget);
      expect(find.text('View Report'), findsOneWidget);
    },
  );

  testWidgets('InvoiceDetailsPage renders invoice details and Pay button', (
    tester,
  ) async {
    when(
      () => repo.getInvoice('in_open_123'),
    ).thenAnswer((_) async => (invoice: openInvoice, failure: null));

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(
      wrap(const InvoiceDetailsPage(stripeInvoiceId: 'in_open_123')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Invoice in_open_123'), findsOneWidget);
    expect(find.text('Copy Invoice ID'), findsOneWidget);
    expect(find.text('Download PDF'), findsOneWidget);
    expect(find.text('Pay Invoice'), findsOneWidget);

    await tester.tap(find.text('Pay Invoice'));
    await tester.pumpAndSettle();
    verify(
      () => urlLauncher.openInNewTab('https://invoice.stripe.com/i/test'),
    ).called(1);
  });
}
