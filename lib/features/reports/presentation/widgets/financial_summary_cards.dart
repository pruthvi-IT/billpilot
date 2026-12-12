import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/responsive.dart';
import '../../../dashboard/presentation/widgets/summary_metric_card.dart';
import '../../domain/entities/financial_report.dart';

class FinancialSummaryCards extends StatelessWidget {
  const FinancialSummaryCards({required this.report, super.key});

  final ExecutionFinancialReport report;

  @override
  Widget build(BuildContext context) {
    final screenSize = ResponsiveBreakpoints.of(context);
    final isMobile = screenSize == ScreenSize.mobile;
    final inconclusive = report.errorAssertions + report.skippedAssertions;

    final cards = [
      SummaryMetricCard(
        label: 'Total Assertions',
        value: '${report.totalAssertions}',
        description: 'Deterministic financial checks evaluated',
        icon: Icons.fact_check_outlined,
        accentColor: AppColors.primary,
        accentBackground: AppColors.infoBg,
      ),
      SummaryMetricCard(
        label: 'Passed Assertions',
        value: '${report.passedAssertions}',
        description: 'Matched expected minor-unit totals',
        icon: Icons.check_circle_outline,
        accentColor: AppColors.success,
        accentBackground: AppColors.successBg,
      ),
      SummaryMetricCard(
        label: 'Failed Assertions',
        value: '${report.failedAssertions}',
        description: 'Detected billing discrepancies',
        icon: Icons.error_outline,
        accentColor: report.failedAssertions > 0
            ? AppColors.error
            : AppColors.secondaryText,
        accentBackground: report.failedAssertions > 0
            ? AppColors.errorBg
            : AppColors.neutralBg,
      ),
      SummaryMetricCard(
        label: 'Inconclusive Assertions',
        value: '$inconclusive',
        description: 'Missing evidence or skipped checks',
        icon: Icons.help_outline,
        accentColor: inconclusive > 0
            ? AppColors.warning
            : AppColors.secondaryText,
        accentBackground: inconclusive > 0
            ? AppColors.warningBg
            : AppColors.neutralBg,
      ),
      SummaryMetricCard(
        label: 'Sandbox Overbilling',
        value: AppFormatters.formatCurrencyMinor(
          report.totalOverbillingMinor,
          currency: report.currency,
        ),
        description: 'Excess invoice charges detected in sandbox',
        icon: Icons.trending_up_rounded,
        accentColor: report.totalOverbillingMinor > 0
            ? AppColors.error
            : AppColors.success,
        accentBackground: report.totalOverbillingMinor > 0
            ? AppColors.errorBg
            : AppColors.successBg,
      ),
      SummaryMetricCard(
        label: 'Sandbox Underbilling',
        value: AppFormatters.formatCurrencyMinor(
          report.totalUnderbillingMinor,
          currency: report.currency,
        ),
        description: 'Undercharged invoice amounts in sandbox',
        icon: Icons.trending_down_rounded,
        accentColor: report.totalUnderbillingMinor > 0
            ? AppColors.warning
            : AppColors.success,
        accentBackground: report.totalUnderbillingMinor > 0
            ? AppColors.warningBg
            : AppColors.successBg,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = isMobile ? 1 : (constraints.maxWidth >= 960 ? 3 : 2);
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
