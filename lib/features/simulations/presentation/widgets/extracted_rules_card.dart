import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../domain/entities/billing_rules.dart';

class ExtractedRulesCard extends StatelessWidget {
  const ExtractedRulesCard({required this.analysis, super.key});

  final BillingPolicyAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rules = analysis.rules;
    final currency = rules.currency ?? 'USD';

    String formatPrice(int? minor) => minor == null
        ? 'Not specified'
        : AppFormatters.formatCurrencyMinor(minor, currency: currency);

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'AI-Extracted Billing Rules',
            subtitle:
                'Explicit rules extracted by Gemini from your natural-language billing policy',
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.md,
            children: [
              _RuleItem(
                label: 'Currency',
                value: rules.currency ?? 'Not specified',
              ),
              _RuleItem(
                label: 'Monthly Subscription Price',
                value: formatPrice(rules.recurringPriceMinor),
              ),
              _RuleItem(
                label: 'Billing Interval',
                value: rules.billingInterval ?? 'Not specified',
              ),
              _RuleItem(
                label: 'Free Trial',
                value: rules.trialDays == null
                    ? 'Not specified'
                    : '${rules.trialDays} days',
              ),
              _RuleItem(
                label: 'First Paid Month Discount',
                value: rules.firstPaidMonthDiscountPercent == null
                    ? 'Not specified'
                    : '${rules.firstPaidMonthDiscountPercent}%',
              ),
              _RuleItem(
                label: 'Discount Duration',
                value: rules.discountDurationMonths == null
                    ? 'Not specified'
                    : '${rules.discountDurationMonths} paid period(s)',
              ),
              _RuleItem(
                label: 'Renewal Price',
                value: formatPrice(rules.renewalPriceMinor),
              ),
              _RuleItem(
                label: 'Quantity',
                value: rules.quantity == null
                    ? 'Not specified'
                    : '${rules.quantity}',
              ),
              _RuleItem(
                label: 'Taxes',
                value: rules.taxEnabled == null
                    ? 'Not specified'
                    : (rules.taxEnabled! ? 'Enabled' : 'Disabled'),
              ),
            ],
          ),
          if (analysis.assumptions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: AppSpacing.md),
            Text(
              'AI Assumptions (Separate from Explicit Rules)',
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.primaryText,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final assumption in analysis.assumptions)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• '),
                    Expanded(
                      child: Text(
                        assumption,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _RuleItem extends StatelessWidget {
  const _RuleItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: 200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.primaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
