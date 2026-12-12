import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../domain/entities/dashboard_summary.dart';

class VerificationProgressCard extends StatelessWidget {
  const VerificationProgressCard({required this.summary, super.key});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final total = summary.totalEvaluatedAssertions;
    final passedPct = total > 0
        ? ((summary.passedFinancialChecks / total) * 100).round()
        : null;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: SectionHeader(
                  title: 'Financial Verification',
                  subtitle:
                      'Deterministic assertion outcomes across executed simulations',
                ),
              ),
              if (passedPct != null)
                Text(
                  '$passedPct% pass rate',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                  ),
                )
              else
                Text(
                  'No assertions yet',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: total == 0
                  ? Container(color: AppColors.neutralBg)
                  : Row(
                      children: [
                        if (summary.passedFinancialChecks > 0)
                          Expanded(
                            flex: summary.passedFinancialChecks,
                            child: Container(color: AppColors.success),
                          ),
                        if (summary.failedFinancialChecks > 0)
                          Expanded(
                            flex: summary.failedFinancialChecks,
                            child: Container(color: AppColors.error),
                          ),
                        if (summary.inconclusiveAssertions > 0)
                          Expanded(
                            flex: summary.inconclusiveAssertions,
                            child: Container(color: AppColors.warning),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              _LegendCount(
                color: AppColors.success,
                label: 'Passed Assertions',
                count: summary.passedFinancialChecks,
              ),
              _LegendCount(
                color: AppColors.error,
                label: 'Failed Assertions',
                count: summary.failedFinancialChecks,
              ),
              _LegendCount(
                color: AppColors.warning,
                label: 'Inconclusive',
                count: summary.inconclusiveAssertions,
              ),
              _LegendCount(
                color: AppColors.secondaryText,
                label: 'Total Evaluated',
                count: summary.totalEvaluatedAssertions,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.sm,
            children: [
              _DiscrepancyAmount(
                label: 'Sandbox-Detected Overbilling',
                amountMinor: summary.detectedOverbillingMinor,
                currency: summary.currency,
                color: summary.detectedOverbillingMinor > 0
                    ? AppColors.error
                    : AppColors.primaryText,
              ),
              _DiscrepancyAmount(
                label: 'Sandbox-Detected Underbilling',
                amountMinor: summary.detectedUnderbillingMinor,
                currency: summary.currency,
                color: summary.detectedUnderbillingMinor > 0
                    ? AppColors.warning
                    : AppColors.primaryText,
              ),
              _MetricInline(
                label: 'Inconclusive / Incomplete Executions',
                value: '${summary.inconclusiveExecutions}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendCount extends StatelessWidget {
  const _LegendCount({
    required this.color,
    required this.label,
    required this.count,
  });

  final Color color;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
        Text(
          '$count',
          style: textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
      ],
    );
  }
}

class _DiscrepancyAmount extends StatelessWidget {
  const _DiscrepancyAmount({
    required this.label,
    required this.amountMinor,
    required this.currency,
    required this.color,
  });

  final String label;
  final int amountMinor;
  final String currency;
  final Color color;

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
        Text(
          AppFormatters.formatCurrencyMinor(amountMinor, currency: currency),
          style: textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _MetricInline extends StatelessWidget {
  const _MetricInline({required this.label, required this.value});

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
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.primaryText,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
