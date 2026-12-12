import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/external_url_launcher.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/billing_entities.dart';
import '../cubit/billing_cubit.dart';
import '../cubit/billing_state.dart';
import '../widgets/billing_summary_cards.dart';
import '../widgets/invoice_history_table.dart';
import '../widgets/pricing_card.dart';
import '../widgets/upcoming_invoice_card.dart';
import '../widgets/usage_history_table.dart';

class BillingPage extends StatefulWidget {
  const BillingPage({super.key});

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  late final BillingCubit _cubit;
  late final ExternalUrlLauncher _urlLauncher;

  @override
  void initState() {
    super.initState();
    _cubit = getIt<BillingCubit>();
    _urlLauncher = getIt<ExternalUrlLauncher>();
    if (_cubit.state is BillingInitial) {
      _cubit.loadBilling();
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _openHostedInvoice(BillingInvoiceItem invoice) async {
    final url = invoice.hostedInvoiceUrl;
    if (url == null || !_urlLauncher.isAllowedStripeUrl(url)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Stripe-hosted payment URL is unavailable or failed domain validation.',
            ),
          ),
        );
      }
      return;
    }

    final opened = await _urlLauncher.openInNewTab(url);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open a new browser tab. Please allow popups and try again.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocConsumer<BillingCubit, BillingState>(
        listener: (context, state) {
          if (state is BillingLoaded && state.actionError != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.actionError!)));
          }
        },
        builder: (context, state) {
          final isRefreshing = state is BillingLoaded && state.isRefreshing;

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeader(
                  title: 'Usage & Billing',
                  subtitle:
                      'Transparent, usage-based pricing for financial regression testing.',
                  trailing: AppSecondaryButton(
                    label: isRefreshing ? 'Refreshing...' : 'Refresh',
                    icon: Icons.refresh,
                    onPressed: isRefreshing ? null : () => _cubit.refresh(),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                switch (state) {
                  BillingInitial() || BillingLoading() => const SizedBox(
                    height: 320,
                    child: AppLoadingIndicator(
                      message: 'Loading Stripe usage and invoice data...',
                    ),
                  ),
                  BillingError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _cubit.loadBilling(),
                  ),
                  BillingLoaded() => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PricingCard(config: state.config),
                      const SizedBox(height: AppSpacing.lg),
                      BillingSummaryCards(
                        usageSummary: state.usageSummary,
                        invoicePreview: state.invoicePreview,
                        invoiceList: state.invoiceList,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      UpcomingInvoiceCard(
                        preview: state.invoicePreview,
                        previewError: state.previewError,
                        retrievedAt: state.previewRetrievedAt,
                        localReportedMinor:
                            state.usageSummary?.totalReportedAmountMinor,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      InvoiceHistoryTable(
                        invoiceList: state.invoiceList,
                        errorMessage: state.invoicesError,
                        isPreparingPayable: state.isPreparingPayableInvoice,
                        canPreparePayable:
                            (state.invoiceList?.openCount ?? 0) == 0 &&
                            (state.usageSummary?.reportedCount ?? 0) > 0,
                        onPreparePayableInvoice: () async {
                          final inv = await _cubit.preparePayableInvoice();
                          if (inv != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Prepared payable invoice ${inv.stripeInvoiceId}.',
                                ),
                              ),
                            );
                          }
                        },
                        onViewInvoice: (inv) => context.go(
                          RouteNames.billingInvoiceDetails(inv.stripeInvoiceId),
                        ),
                        onPayInvoice: _openHostedInvoice,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      UsageHistoryTable(
                        events: state.filteredUsageEvents,
                        selectedStatus: state.usageStatusFilter,
                        errorMessage: state.usageError,
                        onStatusChanged: _cubit.setUsageStatusFilter,
                        onViewExecutionReport: (execId) =>
                            context.go(RouteNames.executionReport(execId)),
                      ),
                    ],
                  ),
                },
              ],
            ),
          );
        },
      ),
    );
  }
}
