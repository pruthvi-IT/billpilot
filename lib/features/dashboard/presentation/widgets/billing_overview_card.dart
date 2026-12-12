import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/dashboard_summary.dart';

class BillingOverviewCard extends StatelessWidget {
  const BillingOverviewCard({
    required this.billing,
    required this.onViewBilling,
    super.key,
  });

  final DashboardBillingOverview billing;
  final VoidCallback onViewBilling;

  @override
  Widget build(BuildContext context) {
    final unitPriceFormatted = AppFormatters.formatCurrencyMinor(
      billing.unitPriceMinor,
      currency: billing.currency,
    );
    final estimatedFormatted = AppFormatters.formatCurrencyMinor(
      billing.estimatedUpcomingChargesMinor,
      currency: billing.currency,
    );

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: SectionHeader(
                  title: 'Usage & Billing Overview',
                  subtitle: 'BillPilot Stripe Metered Billing',
                ),
              ),
              _buildPaymentBadge(billing.latestInvoiceStatus),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _BillingRow(
            label: 'Reported Billable Suites',
            value: '${billing.reportedBillableSuites}',
          ),
          const SizedBox(height: AppSpacing.sm),
          _BillingRow(
            label: 'Price Per Completed Suite',
            value: unitPriceFormatted,
          ),
          const SizedBox(height: AppSpacing.sm),
          _BillingRow(
            label: 'Estimated Upcoming Charges',
            value: estimatedFormatted,
            highlight: true,
          ),
          if (billing.latestInvoiceStatus != null) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: AppSpacing.sm),
            _BillingRow(
              label: 'Latest Invoice Status',
              value: billing.latestInvoiceStatus!.toUpperCase(),
            ),
            if (billing.latestInvoiceAmountPaidMinor != null &&
                billing.latestInvoiceStatus == 'paid') ...[
              const SizedBox(height: AppSpacing.xs),
              _BillingRow(
                label: 'Verified Paid Amount',
                value: AppFormatters.formatCurrencyMinor(
                  billing.latestInvoiceAmountPaidMinor!,
                  currency: billing.currency,
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: AppSecondaryButton(
              label: 'View Billing',
              icon: Icons.receipt_long_outlined,
              onPressed: onViewBilling,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentBadge(String? invoiceStatus) {
    if (invoiceStatus == 'paid') {
      return StatusBadge.fromBillingStatus(BillingStatus.paid);
    }
    if (invoiceStatus == 'open') {
      return StatusBadge.fromBillingStatus(BillingStatus.awaitingPayment);
    }
    if (billing.reportedBillableSuites > 0) {
      return StatusBadge.fromBillingStatus(BillingStatus.reported);
    }
    return StatusBadge.fromBillingStatus(BillingStatus.pending);
  }
}

class _BillingRow extends StatelessWidget {
  const _BillingRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          value,
          style: (highlight ? textTheme.titleMedium : textTheme.bodySmall)
              ?.copyWith(
                color: highlight ? AppColors.primary : AppColors.primaryText,
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}
