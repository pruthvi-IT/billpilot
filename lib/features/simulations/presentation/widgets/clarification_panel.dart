import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';

class ClarificationPanel extends StatelessWidget {
  const ClarificationPanel({
    required this.clarificationQuestions,
    required this.unsupportedRequirements,
    required this.onEditPolicy,
    super.key,
  });

  final List<String> clarificationQuestions;
  final List<String> unsupportedRequirements;
  final VoidCallback? onEditPolicy;

  @override
  Widget build(BuildContext context) {
    if (clarificationQuestions.isEmpty && unsupportedRequirements.isEmpty) {
      return const SizedBox.shrink();
    }

    final textTheme = Theme.of(context).textTheme;
    final hasUnsupported = unsupportedRequirements.isNotEmpty;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasUnsupported
                    ? Icons.block_outlined
                    : Icons.help_outline_rounded,
                color: hasUnsupported ? AppColors.error : AppColors.warning,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  hasUnsupported
                      ? 'Unsupported Billing Requirements Detected'
                      : 'Clarification Needed Before Scenario Generation',
                  style: textTheme.titleMedium?.copyWith(
                    color: hasUnsupported ? AppColors.error : AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (unsupportedRequirements.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Unsupported requirements:',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final item in unsupportedRequirements)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '• $item',
                  style: textTheme.bodySmall?.copyWith(color: AppColors.error),
                ),
              ),
          ],
          if (clarificationQuestions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Please clarify the following in your billing policy:',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final q in clarificationQuestions)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '• $q',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.primaryText,
                  ),
                ),
              ),
          ],
          if (onEditPolicy != null) ...[
            const SizedBox(height: AppSpacing.lg),
            AppSecondaryButton(
              label: 'Edit Billing Policy',
              icon: Icons.edit_outlined,
              onPressed: onEditPolicy,
            ),
          ],
        ],
      ),
    );
  }
}
