import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../domain/entities/execution.dart';

class ExecutionTimeline extends StatelessWidget {
  const ExecutionTimeline({required this.execution, super.key});

  final TestExecution execution;

  @override
  Widget build(BuildContext context) {
    final stages = _buildConfirmedStages(execution);
    final textTheme = Theme.of(context).textTheme;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Simulation Progress Stages',
            subtitle:
                'Stages reflect backend-confirmed Stripe resource and verification state',
          ),
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < stages.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  stages[i].done
                      ? Icons.check_circle_rounded
                      : (stages[i].failed
                            ? Icons.error_rounded
                            : (stages[i].active
                                  ? Icons.pending_outlined
                                  : Icons.radio_button_unchecked)),
                  size: 18,
                  color: stages[i].done
                      ? AppColors.success
                      : (stages[i].failed
                            ? AppColors.error
                            : (stages[i].active
                                  ? AppColors.info
                                  : AppColors.secondaryText)),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    stages[i].label,
                    style: textTheme.bodyMedium?.copyWith(
                      color: stages[i].done || stages[i].active
                          ? AppColors.primaryText
                          : AppColors.secondaryText,
                      fontWeight: stages[i].active
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<({String label, bool done, bool active, bool failed})>
  _buildConfirmedStages(TestExecution execution) {
    final hasClock = execution.stripeTestClockId != null;
    final hasCustomer = execution.stripeCustomerId != null;
    final hasSubscription = execution.stripeSubscriptionId != null;
    final hasEvidence = execution.stripeEvidence != null;
    final isCompleted = execution.status == 'completed';
    final isFailed = execution.status == 'failed';

    return [
      (
        label: '1. Execution initialized & input snapshot persisted',
        done: true,
        active: execution.status == 'pending',
        failed: false,
      ),
      (
        label: '2. Stripe Test Clock provisioned',
        done: hasClock,
        active: execution.status == 'running' && !hasClock,
        failed: isFailed && !hasClock,
      ),
      (
        label: '3. Simulated customer & recurring subscription created',
        done: hasCustomer && hasSubscription,
        active: execution.status == 'running' && hasClock && !hasSubscription,
        failed: isFailed && hasClock && !hasSubscription,
      ),
      (
        label: '4. Test Clock advanced & Stripe invoice evidence collected',
        done: hasEvidence || isCompleted,
        active:
            execution.status == 'running' && hasSubscription && !hasEvidence,
        failed: isFailed && hasSubscription && !hasEvidence,
      ),
      (
        label: isCompleted
            ? '5. Deterministic financial verification completed'
            : (isFailed
                  ? '5. Execution failed'
                  : '5. Performing deterministic financial verification'),
        done: isCompleted,
        active:
            execution.status == 'awaiting_verification' ||
            (execution.status == 'running' && hasEvidence),
        failed: isFailed,
      ),
    ];
  }
}
