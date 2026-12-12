import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/layout_widgets.dart';

class WorkflowStepper extends StatelessWidget {
  const WorkflowStepper({
    required this.currentStep,
    required this.onStepTapped,
    super.key,
  });

  final int currentStep;
  final ValueChanged<int> onStepTapped;

  static const List<String> stepTitles = [
    'Billing Policy',
    'Proposed Configuration',
    'AI Analysis',
    'Scenario Review',
  ];

  @override
  Widget build(BuildContext context) {
    final screenSize = ResponsiveBreakpoints.of(context);
    final isCompact =
        screenSize == ScreenSize.mobile || screenSize == ScreenSize.tablet;
    final textTheme = Theme.of(context).textTheme;

    if (isCompact) {
      return ContentCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Step ${currentStep + 1} of ${stepTitles.length}: ${stepTitles[currentStep]}',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                for (var i = 0; i < stepTitles.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: InkWell(
                      onTap: () => onStepTapped(i),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: i <= currentStep
                              ? AppColors.primary
                              : AppColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    return ContentCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          for (var i = 0; i < stepTitles.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  color: i <= currentStep
                      ? AppColors.primary
                      : AppColors.border,
                ),
              ),
            InkWell(
              onTap: () => onStepTapped(i),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == currentStep
                            ? AppColors.primary
                            : (i < currentStep
                                  ? AppColors.successBg
                                  : AppColors.neutralBg),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == currentStep
                              ? AppColors.primary
                              : (i < currentStep
                                    ? AppColors.success
                                    : AppColors.border),
                        ),
                      ),
                      child: i < currentStep
                          ? const Icon(
                              Icons.check,
                              size: 14,
                              color: AppColors.success,
                            )
                          : Text(
                              '${i + 1}',
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: i == currentStep
                                    ? Colors.white
                                    : AppColors.secondaryText,
                              ),
                            ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      stepTitles[i],
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: i == currentStep
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: i == currentStep
                            ? AppColors.primaryText
                            : AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
