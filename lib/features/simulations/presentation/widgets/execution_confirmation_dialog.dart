import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../domain/entities/test_suite.dart';

Future<bool> showExecutionConfirmationDialog(
  BuildContext context, {
  required TestSuite suite,
  required String projectName,
  required int scenarioCount,
  int unitPriceMinor = 200,
  String currency = 'USD',
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _ExecutionConfirmationDialog(
      suite: suite,
      projectName: projectName,
      scenarioCount: scenarioCount,
      unitPriceMinor: unitPriceMinor,
      currency: currency,
    ),
  );
  return result ?? false;
}

class _ExecutionConfirmationDialog extends StatelessWidget {
  const _ExecutionConfirmationDialog({
    required this.suite,
    required this.projectName,
    required this.scenarioCount,
    required this.unitPriceMinor,
    required this.currency,
  });

  final TestSuite suite;
  final String projectName;
  final int scenarioCount;
  final int unitPriceMinor;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final cfg = suite.proposedConfiguration;
    final priceFormatted = AppFormatters.formatCurrencyMinor(
      cfg.recurringPriceMinor,
      currency: cfg.currency,
    );
    final usageFeeFormatted = AppFormatters.formatCurrencyMinor(
      unitPriceMinor,
      currency: currency,
    );

    return AlertDialog(
      title: const Text('Confirm Stripe Sandbox Simulation'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, minWidth: 320),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BillPilot will create isolated Stripe sandbox Test Clock resources to simulate your proposed configuration.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _InfoRow(label: 'Project', value: projectName),
              _InfoRow(label: 'Test Suite', value: suite.name),
              _InfoRow(label: 'Scenarios', value: '$scenarioCount scenarios'),
              _InfoRow(
                label: 'Proposed Config',
                value:
                    '$priceFormatted/${cfg.billingInterval} · ${cfg.trialDays}d trial · '
                    '${cfg.discountEnabled ? '${cfg.discountPercent}% discount (${cfg.discountDurationMonths} mo)' : 'No discount'}',
              ),
              const _InfoRow(
                label: 'Environment',
                value: 'Stripe Sandbox (Isolated — production untouched)',
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.infoBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.info.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Usage Billing Policy ($usageFeeFormatted per completed suite)',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '• Completed simulations with detected financial discrepancies remain billable.\n'
                      '• Incomplete or infrastructure-failed executions are not billed.\n'
                      '• Duplicate usage charges for the same execution are prevented by the backend.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        AppSecondaryButton(
          label: 'Cancel',
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppPrimaryButton(
          label: 'Run Simulation',
          icon: Icons.play_arrow_rounded,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.primaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
