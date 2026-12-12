import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/layout_widgets.dart';

class FinancialImpactCalculator extends StatefulWidget {
  const FinancialImpactCalculator({
    required this.discrepancyMinor,
    required this.currency,
    super.key,
  });

  final int discrepancyMinor;
  final String currency;

  @override
  State<FinancialImpactCalculator> createState() =>
      _FinancialImpactCalculatorState();
}

class _FinancialImpactCalculatorState extends State<FinancialImpactCalculator> {
  final _customersController = TextEditingController(text: '100');

  @override
  void dispose() {
    _customersController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final customerCount = int.tryParse(_customersController.text.trim()) ?? 0;
    final safeCount = customerCount < 0 ? 0 : customerCount;
    final totalImpactMinor = widget.discrepancyMinor * safeCount;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Hypothetical Financial Impact Estimator',
            subtitle:
                'Estimate potential sandbox-detected exposure across a hypothetical customer cohort (not actual production loss)',
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.md,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 220,
                child: AppTextField(
                  label: 'Hypothetical Affected Customers',
                  hintText: '100',
                  controller: _customersController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Verified Sandbox Discrepancy / Customer',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppFormatters.formatCurrencyMinor(
                      widget.discrepancyMinor,
                      currency: widget.currency,
                    ),
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hypothetical Potential Exposure',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppFormatters.formatCurrencyMinor(
                      totalImpactMinor,
                      currency: widget.currency,
                    ),
                    style: textTheme.headlineMedium?.copyWith(
                      color: totalImpactMinor > 0
                          ? AppColors.error
                          : AppColors.primaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
