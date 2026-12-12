import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/execution.dart';

class ExecutionStatusCard extends StatelessWidget {
  const ExecutionStatusCard({
    required this.execution,
    this.usage,
    this.lastUpdatedAt,
    this.isPolling = false,
    super.key,
  });

  final TestExecution execution;
  final ExecutionUsageInfo? usage;
  final DateTime? lastUpdatedAt;
  final bool isPolling;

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
              const SectionHeader(
                title: 'Execution Status & Sandbox Resources',
                subtitle:
                    'Live Stripe Test Clock simulation state persisted in Supabase',
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isPolling) ...[
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Polling...',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.info,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  StatusBadge.fromExecutionStatus(
                    _parseExecutionStatus(execution.status),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.md,
            children: [
              _FieldItem(label: 'Execution ID', value: execution.id),
              _FieldItem(
                label: 'Started At',
                value: execution.startedAt != null
                    ? AppFormatters.formatDateTime(execution.startedAt!)
                    : 'Pending',
              ),
              _FieldItem(
                label: 'Duration',
                value: AppFormatters.formatDurationSeconds(
                  execution.durationSeconds,
                ),
              ),
              _FieldItem(
                label: 'Scenarios',
                value: execution.scenarioCount > 0
                    ? '${execution.scenarioCount}'
                    : '—',
              ),
              if (execution.currentStage != null)
                _FieldItem(label: 'Stage', value: execution.currentStage!),
              if (execution.currentStage != null)
                _FieldItem(
                  label: 'Stage',
                  value: execution.currentStage!,
                ),
              if (lastUpdatedAt != null)
                _FieldItem(
                  label: 'Latest Status Update',
                  value: AppFormatters.formatDateTime(lastUpdatedAt!),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.md,
            children: [
              _FieldItem(
                label: 'Stripe Test Clock ID',
                value: execution.stripeTestClockId ?? 'Not provisioned yet',
              ),
              _FieldItem(
                label: 'Stripe Customer ID',
                value: execution.stripeCustomerId ?? 'Not provisioned yet',
              ),
              _FieldItem(
                label: 'Stripe Subscription ID',
                value: execution.stripeSubscriptionId ?? 'Not provisioned yet',
              ),
              _FieldItem(
                label: 'Usage Billing Status',
                value: _usageLabel(execution, usage),
              ),
            ],
          ),
          if (execution.errorMessage != null &&
              execution.errorMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                execution.errorMessage!,
                style: textTheme.bodySmall?.copyWith(color: AppColors.error),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _usageLabel(TestExecution execution, ExecutionUsageInfo? usage) {
    if (usage != null) {
      final fee = AppFormatters.formatCurrencyMinor(
        usage.unitPriceMinor * usage.quantity,
        currency: usage.currency,
      );
      return switch (usage.status) {
        'reported' => 'Usage reported ($fee)',
        'pending' => 'Usage pending ($fee)',
        'failed' => 'Usage reporting failed (reconciliation required)',
        _ => usage.status,
      };
    }
    if (!execution.isCompleted) {
      return execution.isTerminal ? 'Not billable' : 'Pending completion';
    }
    return 'Eligible for billing';
  }

  ExecutionStatus _parseExecutionStatus(String raw) {
    return switch (raw) {
      'pending' || 'queued' => ExecutionStatus.pending,
      'running' => ExecutionStatus.running,
      'completed' => ExecutionStatus.completed,
      'failed' => ExecutionStatus.failed,
      'cancelled' => ExecutionStatus.cancelled,
      _ => ExecutionStatus.pending,
    };
  }
}

class _FieldItem extends StatelessWidget {
  const _FieldItem({required this.label, required this.value});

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
        SelectableText(
          value,
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.primaryText,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
