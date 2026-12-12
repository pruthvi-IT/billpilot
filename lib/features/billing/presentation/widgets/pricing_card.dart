import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../domain/entities/billing_entities.dart';

class PricingCard extends StatelessWidget {
  const PricingCard({this.config, super.key});

  final BillingConfigInfo? config;

  static const List<String> _includedFeatures = [
    'AI-powered billing policy analysis',
    'AI-generated financial test scenarios',
    'Stripe sandbox Test Clock simulations',
    'Deterministic minor-unit financial verification',
    'Evidence-backed financial reports & invoice inspection',
    'AI root cause analysis & configuration recommendations',
    'Historical execution records & audit trail',
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final priceText = config != null
        ? AppFormatters.formatCurrencyMinor(
            config!.unitPriceMinor,
            currency: config!.currency,
          )
        : r'$2.00';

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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Usage-Based Billing',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      const SandboxEnvironmentLabel(),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Charged only for eligible completed executions — never per assertion, policy edit, or report view.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.infoBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$priceText / completed test suite',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.xs,
            children: [
              for (final feature in _includedFeatures)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 16,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 6),
                    Text(feature, style: textTheme.bodySmall),
                  ],
                ),
            ],
          ),
          if (config != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Stripe Meter: ${config!.meterEventName} · '
              'Meter Reporting: ${config!.usageReportingEnabled ? 'Enabled' : 'Disabled'} · '
              'Config Validated: ${config!.valid ? 'Yes' : 'Attention needed'}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
