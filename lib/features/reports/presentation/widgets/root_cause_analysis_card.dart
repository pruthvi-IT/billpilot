import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/financial_report.dart';
import 'recommendation_card.dart';

class RootCauseAnalysisCard extends StatelessWidget {
  const RootCauseAnalysisCard({
    required this.analysis,
    required this.isGenerating,
    required this.errorMessage,
    required this.onGenerateAnalysis,
    required this.onPrepareCorrectedDraft,
    required this.isCreatingDraft,
    super.key,
  });

  final BillingAnalysisItem? analysis;
  final bool isGenerating;
  final String? errorMessage;
  final VoidCallback onGenerateAnalysis;
  final VoidCallback? onPrepareCorrectedDraft;
  final bool isCreatingDraft;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ContentCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                children: [
                  const SectionHeader(
                    title: 'AI Root Cause Analysis & Recommendations',
                    subtitle:
                        'Gemini explains verified discrepancies and recommends configuration fixes without altering PASS/FAIL verdicts',
                  ),
                  if (analysis == null)
                    AppPrimaryButton(
                      label: isGenerating
                          ? 'Generating AI Analysis...'
                          : 'Generate AI Analysis',
                      icon: Icons.auto_awesome_outlined,
                      isLoading: isGenerating,
                      onPressed: isGenerating ? null : onGenerateAnalysis,
                    ),
                ],
              ),
              if (errorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.errorBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    errorMessage!,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
              if (isGenerating) ...[
                const SizedBox(height: AppSpacing.lg),
                const AppLoadingIndicator(
                  message:
                      'Analyzing verified financial evidence with Gemini...',
                ),
              ] else if (analysis == null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Click "Generate AI Analysis" to inspect root causes and suggested configuration fixes.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
              ] else ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.xs,
                  children: [
                    Text(
                      'Status: ${analysis!.status}',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (analysis!.analysisOutcome != null)
                      Text(
                        'Outcome: ${analysis!.analysisOutcome}',
                        style: textTheme.bodySmall,
                      ),
                    Text(
                      'Model: ${analysis!.modelName}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                    if (analysis!.responseTimeMs != null)
                      Text(
                        'Latency: ${analysis!.responseTimeMs}ms',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                  ],
                ),
                if (analysis!.assumptions.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Analysis Assumptions: ${analysis!.assumptions.join(' · ')}',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        if (!isGenerating && analysis != null) ...[
          for (final finding in analysis!.findings) ...[
            const SizedBox(height: AppSpacing.md),
            RecommendationCard(
              finding: finding,
              onPrepareCorrectedDraft:
                  finding.suggestedConfigurationChanges.isNotEmpty
                  ? onPrepareCorrectedDraft
                  : null,
              isCreatingDraft: isCreatingDraft,
            ),
          ],
        ],
      ],
    );
  }
}
