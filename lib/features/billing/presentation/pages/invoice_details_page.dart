import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/external_url_launcher.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/billing_entities.dart';
import '../cubit/invoice_details_cubit.dart';
import '../cubit/invoice_details_state.dart';

class InvoiceDetailsPage extends StatefulWidget {
  const InvoiceDetailsPage({required this.stripeInvoiceId, super.key});

  final String stripeInvoiceId;

  @override
  State<InvoiceDetailsPage> createState() => _InvoiceDetailsPageState();
}

class _InvoiceDetailsPageState extends State<InvoiceDetailsPage> {
  late final InvoiceDetailsCubit _cubit;
  late final ExternalUrlLauncher _urlLauncher;

  @override
  void initState() {
    super.initState();
    _cubit = getIt<InvoiceDetailsCubit>()..loadInvoice(widget.stripeInvoiceId);
    _urlLauncher = getIt<ExternalUrlLauncher>();
  }

  @override
  void didUpdateWidget(covariant InvoiceDetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stripeInvoiceId != widget.stripeInvoiceId) {
      _cubit.loadInvoice(widget.stripeInvoiceId);
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _openStripeUrl(String? url, String label) async {
    if (url == null || !_urlLauncher.isAllowedStripeUrl(url)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label URL is unavailable or invalid.')),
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
      child: BlocConsumer<InvoiceDetailsCubit, InvoiceDetailsState>(
        listener: (context, state) {
          if (state is InvoiceDetailsLoaded && state.actionError != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.actionError!)));
          }
        },
        builder: (context, state) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go(RouteNames.billing),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Back to Billing'),
                ),
                const SizedBox(height: AppSpacing.sm),
                switch (state) {
                  InvoiceDetailsInitial() ||
                  InvoiceDetailsLoading() => const SizedBox(
                    height: 300,
                    child: AppLoadingIndicator(
                      message: 'Loading Stripe invoice details...',
                    ),
                  ),
                  InvoiceDetailsError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _cubit.loadInvoice(widget.stripeInvoiceId),
                  ),
                  InvoiceDetailsLoaded(:final invoice, :final isRefreshing) =>
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PageHeader(
                          title: 'Invoice ${invoice.stripeInvoiceId}',
                          subtitle:
                              'Customer: ${invoice.stripeCustomerId} · '
                              'Created ${AppFormatters.formatDateTime(invoice.createdAt)}',
                          trailing: Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              AppSecondaryButton(
                                label: isRefreshing
                                    ? 'Refreshing...'
                                    : 'Refresh Payment Status',
                                icon: Icons.refresh,
                                onPressed: isRefreshing
                                    ? null
                                    : () => _cubit.loadInvoice(
                                        widget.stripeInvoiceId,
                                        isRefresh: true,
                                      ),
                              ),
                              AppSecondaryButton(
                                label: 'Copy Invoice ID',
                                icon: Icons.copy_outlined,
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(
                                      text: invoice.stripeInvoiceId,
                                    ),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Copied ${invoice.stripeInvoiceId}',
                                      ),
                                    ),
                                  );
                                },
                              ),
                              if (invoice.invoicePdf != null &&
                                  _urlLauncher.isAllowedStripeUrl(
                                    invoice.invoicePdf!,
                                  ))
                                AppSecondaryButton(
                                  label: 'Download PDF',
                                  icon: Icons.picture_as_pdf_outlined,
                                  onPressed: () => _openStripeUrl(
                                    invoice.invoicePdf,
                                    'Invoice PDF',
                                  ),
                                ),
                              if (invoice.isPayable)
                                AppPrimaryButton(
                                  label: 'Pay Invoice',
                                  icon: Icons.open_in_new,
                                  onPressed: () => _openStripeUrl(
                                    invoice.hostedInvoiceUrl,
                                    'Hosted Invoice',
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _InvoiceSummaryCard(invoice: invoice),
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

class _InvoiceSummaryCard extends StatelessWidget {
  const _InvoiceSummaryCard({required this.invoice});

  final BillingInvoiceItem invoice;

  @override
  Widget build(BuildContext context) {
    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              const SectionHeader(
                title: 'Invoice & Payment Breakdown',
                subtitle:
                    'Invoice lifecycle status is tracked separately from webhook-verified payment status',
              ),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  StatusBadge(
                    label: 'Invoice: ${invoice.status.toUpperCase()}',
                    tone: invoice.status == 'open'
                        ? StatusTone.warning
                        : (invoice.status == 'paid'
                              ? StatusTone.success
                              : StatusTone.neutral),
                  ),
                  StatusBadge.fromBillingStatus(
                    invoice.isPaid
                        ? BillingStatus.paid
                        : (invoice.status == 'open'
                              ? BillingStatus.awaitingPayment
                              : BillingStatus.pending),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.md,
            children: [
              _DetailField(
                label: 'Stripe Invoice ID',
                value: invoice.stripeInvoiceId,
              ),
              _DetailField(
                label: 'Customer ID',
                value: invoice.stripeCustomerId,
              ),
              _DetailField(
                label: 'Subscription ID',
                value: invoice.stripeSubscriptionId ?? '—',
              ),
              _DetailField(
                label: 'Currency',
                value: invoice.currency.toUpperCase(),
              ),
              _DetailField(
                label: 'Billing Period',
                value: invoice.periodStart != null && invoice.periodEnd != null
                    ? '${AppFormatters.formatShortDate(invoice.periodStart!)} – '
                          '${AppFormatters.formatShortDate(invoice.periodEnd!)}'
                    : '—',
              ),
              _DetailField(
                label: 'Invoice Total',
                value: AppFormatters.formatCurrencyMinor(
                  invoice.amountDueMinor,
                  currency: invoice.currency,
                ),
              ),
              _DetailField(
                label: 'Amount Paid',
                value: AppFormatters.formatCurrencyMinor(
                  invoice.amountPaidMinor,
                  currency: invoice.currency,
                ),
              ),
              _DetailField(
                label: 'Amount Remaining',
                value: AppFormatters.formatCurrencyMinor(
                  invoice.amountRemainingMinor,
                  currency: invoice.currency,
                ),
              ),
              if (invoice.paymentIntentId != null)
                _DetailField(
                  label: 'Payment Intent ID',
                  value: invoice.paymentIntentId!,
                ),
              if (invoice.paidAt != null)
                _DetailField(
                  label: 'Verified Paid At',
                  value: AppFormatters.formatDateTime(invoice.paidAt!),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailField extends StatelessWidget {
  const _DetailField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.primaryText,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
