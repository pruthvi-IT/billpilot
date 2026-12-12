import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/billing_entities.dart';

class InvoiceHistoryTable extends StatelessWidget {
  const InvoiceHistoryTable({
    required this.invoiceList,
    required this.onViewInvoice,
    required this.onPayInvoice,
    required this.onPreparePayableInvoice,
    this.isPreparingPayable = false,
    this.canPreparePayable = false,
    this.errorMessage,
    super.key,
  });

  final BillingInvoiceListInfo? invoiceList;
  final ValueChanged<BillingInvoiceItem> onViewInvoice;
  final ValueChanged<BillingInvoiceItem> onPayInvoice;
  final VoidCallback onPreparePayableInvoice;
  final bool isPreparingPayable;
  final bool canPreparePayable;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isMobile = ResponsiveBreakpoints.of(context) == ScreenSize.mobile;
    final invoices = invoiceList?.items ?? const <BillingInvoiceItem>[];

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
                title: 'Stripe Invoice History',
                subtitle:
                    'Finalized metered invoices and webhook-verified payment status',
              ),
              if (canPreparePayable)
                AppSecondaryButton(
                  label: isPreparingPayable
                      ? 'Preparing Invoice...'
                      : 'Check for Open Invoice',
                  icon: Icons.receipt_outlined,
                  onPressed: isPreparingPayable
                      ? null
                      : onPreparePayableInvoice,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (errorMessage != null)
            Text(
              'Unable to load Stripe invoices: $errorMessage',
              style: textTheme.bodySmall?.copyWith(color: AppColors.error),
            )
          else if (invoices.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: AppEmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'No finalized invoices yet',
                description:
                    'Metered usage accumulates in your Upcoming Invoice Estimate until Stripe finalizes the monthly billing period.',
              ),
            )
          else if (isMobile)
            Column(
              children: [
                for (var i = 0; i < invoices.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.lg),
                  _MobileInvoiceTile(
                    invoice: invoices[i],
                    onView: () => onViewInvoice(invoices[i]),
                    onPay: invoices[i].isPayable
                        ? () => onPayInvoice(invoices[i])
                        : null,
                  ),
                ],
              ],
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 800),
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(1.8),
                    1: FlexColumnWidth(1.1),
                    2: FlexColumnWidth(1.1),
                    3: FlexColumnWidth(1.1),
                    4: FlexColumnWidth(1.1),
                    5: FlexColumnWidth(1.3),
                    6: FlexColumnWidth(1.7),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.border),
                        ),
                      ),
                      children: [
                        _headerCell(context, 'Stripe Invoice'),
                        _headerCell(context, 'Total'),
                        _headerCell(context, 'Paid'),
                        _headerCell(context, 'Remaining'),
                        _headerCell(context, 'Invoice Status'),
                        _headerCell(context, 'Payment'),
                        _headerCell(context, 'Actions'),
                      ],
                    ),
                    for (final inv in invoices)
                      TableRow(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  inv.stripeInvoiceId,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatShortDate(inv.createdAt),
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.secondaryText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatCurrencyMinor(
                                inv.amountDueMinor,
                                currency: inv.currency,
                              ),
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatCurrencyMinor(
                                inv.amountPaidMinor,
                                currency: inv.currency,
                              ),
                              style: textTheme.bodySmall,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatCurrencyMinor(
                                inv.amountRemainingMinor,
                                currency: inv.currency,
                              ),
                              style: textTheme.bodySmall,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: StatusBadge(
                              label: inv.status.toUpperCase(),
                              tone: inv.status == 'open'
                                  ? StatusTone.warning
                                  : (inv.status == 'paid'
                                        ? StatusTone.success
                                        : StatusTone.neutral),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: _paymentStatusBadge(inv),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Wrap(
                              spacing: AppSpacing.xs,
                              children: [
                                OutlinedButton(
                                  onPressed: () => onViewInvoice(inv),
                                  child: const Text('View'),
                                ),
                                if (inv.isPayable)
                                  FilledButton(
                                    onPressed: () => onPayInvoice(inv),
                                    child: const Text('Pay Invoice'),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _headerCell(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: AppSpacing.sm,
        left: AppSpacing.xs,
        right: AppSpacing.xs,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.secondaryText,
        ),
      ),
    );
  }
}

class _MobileInvoiceTile extends StatelessWidget {
  const _MobileInvoiceTile({
    required this.invoice,
    required this.onView,
    this.onPay,
  });

  final BillingInvoiceItem invoice;
  final VoidCallback onView;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          invoice.stripeInvoiceId,
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        _paymentStatusBadge(invoice),
        const SizedBox(height: 4),
        Text(
          'Total ${AppFormatters.formatCurrencyMinor(invoice.amountDueMinor, currency: invoice.currency)} · '
          'Remaining ${AppFormatters.formatCurrencyMinor(invoice.amountRemainingMinor, currency: invoice.currency)}',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            AppSecondaryButton(label: 'View Invoice', onPressed: onView),
            if (onPay != null)
              AppPrimaryButton(label: 'Pay Invoice', onPressed: onPay),
          ],
        ),
      ],
    );
  }
}

Widget _paymentStatusBadge(BillingInvoiceItem invoice) {
  if (invoice.isPaid) {
    return StatusBadge.fromBillingStatus(BillingStatus.paid);
  }
  if (invoice.status == 'open') {
    return StatusBadge.fromBillingStatus(BillingStatus.awaitingPayment);
  }
  return StatusBadge(
    label: invoice.status.toUpperCase(),
    tone: StatusTone.neutral,
  );
}
