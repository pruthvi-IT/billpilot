import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/test_scenario.dart';

class ScenarioCard extends StatelessWidget {
  const ScenarioCard({required this.scenario, super.key});

  final TestScenario scenario;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final expectedAmount = AppFormatters.formatCurrencyMinor(
      scenario.expectedAssertions.expectedAmountMinor,
      currency: scenario.expectedAssertions.currency,
    );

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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.infoBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '#${scenario.executionOrder}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      scenario.name,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusBadge(
                    label: _formatScenarioType(scenario.scenarioType),
                    tone: StatusTone.info,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.successBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Expected: $expectedAmount',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (scenario.description?.trim().isNotEmpty == true) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              scenario.description!,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            children: [
              _ParamChip(
                label: 'Trial Days',
                value: '${scenario.parameters.trialDays}',
              ),
              _ParamChip(
                label: 'Clock Advance',
                value: '${scenario.parameters.advanceDays} days',
              ),
              _ParamChip(
                label: 'Billing Cycle',
                value: '${scenario.parameters.billingCycleIndex}',
              ),
              _ParamChip(
                label: 'Assertion Key',
                value: scenario.expectedAssertions.assertionKey,
              ),
            ],
          ),
          if (scenario.expectedAssertions.descriptions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Expected Financial Assertions:',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            for (final desc in scenario.expectedAssertions.descriptions)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '• $desc',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.primaryText,
                  ),
                ),
              ),
          ],
          if (scenario.expectedAssertions.businessRationale.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Business Rationale: ${scenario.expectedAssertions.businessRationale}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatScenarioType(String type) {
    return switch (type) {
      'free_trial' => 'Free Trial',
      'first_paid_invoice' => 'First Paid Invoice',
      'subscription_renewal' => 'Subscription Renewal',
      _ => type,
    };
  }
}

class _ParamChip extends StatelessWidget {
  const _ParamChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Text(
      '$label: $value',
      style: textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
    );
  }
}
