import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/responsive.dart';
import '../../../dashboard/presentation/widgets/summary_metric_card.dart';
import '../../domain/entities/billing_entities.dart';

class BillingSummaryCards extends StatelessWidget {
  const BillingSummaryCards({
    this.usageSummary,
    this.invoicePreview,
    this.invoiceList,
    super.key,
  });

  final UsageSummaryInfo? usageSummary;
  final InvoicePreviewInfo? invoicePreview;
  final BillingInvoiceListInfo? invoiceList;

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.of(context) == ScreenSize.mobile;

    final reportedCountText = usageSummary != null
        ? '${usageSummary!.reportedCount}'
        : 'Unavailable';
    final pendingCountText = usageSummary != null
        ? '${usageSummary!.pendingCount}'
        : 'Unavailable';

    final upcomingText = invoicePreview != null
        ? AppFormatters.formatCurrencyMinor(
            invoicePreview!.amountDueMinor,
            currency: invoicePreview!.currency,
          )
        : (usageSummary != null
              ? AppFormatters.formatCurrencyMinor(
                  usageSummary!.totalReportedAmountMinor,
                  currency: usageSummary!.currency,
                )
              : 'Unavailable');

    final outstandingText = invoiceList != null
        ? AppFormatters.formatCurrencyMinor(
            invoiceList!.totalOutstandingMinor,
            currency: invoiceList!.currency,
          )
        : 'Unavailable';

    final paidText = invoiceList != null
        ? AppFormatters.formatCurrencyMinor(
            invoiceList!.totalPaidMinor,
            currency: invoiceList!.currency,
          )
        : 'Unavailable';

    final cards = [
      SummaryMetricCard(
        label: 'Reported Billable Suites',
        value: reportedCountText,
        description: 'Usage units sent to Stripe Billing Meter',
        icon: Icons.bolt_outlined,
        accentColor: AppColors.primary,
        accentBackground: AppColors.infoBg,
      ),
      SummaryMetricCard(
        label: 'Pending Usage Events',
        value: pendingCountText,
        description: 'Awaiting Stripe meter confirmation',
        icon: Icons.schedule_outlined,
        accentColor: (usageSummary?.pendingCount ?? 0) > 0
            ? AppColors.warning
            : AppColors.secondaryText,
        accentBackground: (usageSummary?.pendingCount ?? 0) > 0
            ? AppColors.warningBg
            : AppColors.neutralBg,
      ),
      SummaryMetricCard(
        label: 'Estimated Upcoming Charges',
        value: upcomingText,
        description: 'Unfinalized current-period estimate',
        icon: Icons.trending_up_outlined,
        accentColor: AppColors.info,
        accentBackground: AppColors.infoBg,
      ),
      SummaryMetricCard(
        label: 'Outstanding Finalized Invoices',
        value: outstandingText,
        description: 'Open Stripe invoices awaiting payment',
        icon: Icons.receipt_long_outlined,
        accentColor: (invoiceList?.totalOutstandingMinor ?? 0) > 0
            ? AppColors.warning
            : AppColors.secondaryText,
        accentBackground: (invoiceList?.totalOutstandingMinor ?? 0) > 0
            ? AppColors.warningBg
            : AppColors.neutralBg,
      ),
      SummaryMetricCard(
        label: 'Verified Paid Amount',
        value: paidText,
        description: 'Confirmed settled via Stripe webhooks',
        icon: Icons.verified_outlined,
        accentColor: AppColors.success,
        accentBackground: AppColors.successBg,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = isMobile ? 1 : (constraints.maxWidth >= 1020 ? 5 : 2);
        const spacing = AppSpacing.md;
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards) SizedBox(width: cardWidth, child: card),
          ],
        );
      },
    );
  }
}
