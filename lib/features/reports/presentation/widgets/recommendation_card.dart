import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/financial_report.dart';

class RecommendationCard extends StatelessWidget {
  const RecommendationCard({
    required this.finding,
    required this.onPrepareCorrectedDraft,
    required this.isCreatingDraft,
    super.key,
  });

  final RootCauseFindingItem finding;
  final VoidCallback? onPrepareCorrectedDraft;
  final bool isCreatingDraft;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
              Text(
                finding.title,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  StatusBadge(
                    label: 'Severity: ${finding.severity.toUpperCase()}',
                    tone: finding.severity == 'high'
                        ? StatusTone.error
                        : (finding.severity == 'medium'
                              ? StatusTone.warning
                              : StatusTone.info),
                  ),
                  StatusBadge(
                    label:
                        'Confidence: ${finding.confidenceLevel.toUpperCase()}',
                    tone: finding.confidenceLevel == 'high'
                        ? StatusTone.success
                        : StatusTone.warning,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _SectionBlock(
            title: 'Verified Financial Discrepancy (Deterministic)',
            body: finding.verifiedDiscrepancy,
            accent: AppColors.error,
          ),
          const SizedBox(height: AppSpacing.sm),
          _SectionBlock(
            title: 'Possible Root Cause (AI-Inferred)',
            body: '${finding.inferredRootCause}\n${finding.confidenceReason}',
          ),
          if (finding.evidenceReferences.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Supporting Evidence References: ${finding.evidenceReferences.join(', ')}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
          if (finding.recommendedActions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Recommended Actions',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            for (final action in finding.recommendedActions)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('• $action', style: textTheme.bodySmall),
              ),
          ],
          if (finding.suggestedConfigurationChanges.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Suggested Configuration Changes',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final change in finding.suggestedConfigurationChanges)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.neutralBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${change.field}: ${change.currentValue} → ${change.suggestedValue} (${change.reason})',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.primaryText,
                  ),
                ),
              ),
            if (onPrepareCorrectedDraft != null) ...[
              const SizedBox(height: AppSpacing.sm),
              AppPrimaryButton(
                label: isCreatingDraft
                    ? 'Creating Corrected Draft...'
                    : 'Prepare Corrected Test Suite',
                icon: Icons.build_outlined,
                isLoading: isCreatingDraft,
                onPressed: isCreatingDraft ? null : onPrepareCorrectedDraft,
              ),
            ],
          ],
          if (finding.verificationSteps.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Verification Steps',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            for (final step in finding.verificationSteps)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('• $step', style: textTheme.bodySmall),
              ),
          ],
        ],
      ),
    );
  }
}

class _SectionBlock extends StatelessWidget {
  const _SectionBlock({required this.title, required this.body, this.accent});

  final String title;
  final String body;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: accent ?? AppColors.primaryText,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          body,
          style: textTheme.bodyMedium?.copyWith(color: AppColors.primaryText),
        ),
      ],
    );
  }
}
