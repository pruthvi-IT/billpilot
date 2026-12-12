import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

enum ExecutionStatus { pending, running, completed, failed, cancelled }

enum FinancialOutcome { passed, failed, inconclusive }

enum BillingStatus { pending, reported, failed, paid, awaitingPayment }

enum StatusTone { neutral, info, success, warning, error }

class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.label, required this.tone, super.key});

  factory StatusBadge.fromExecutionStatus(ExecutionStatus status) {
    return switch (status) {
      ExecutionStatus.pending => const StatusBadge(
        label: 'Pending',
        tone: StatusTone.neutral,
      ),
      ExecutionStatus.running => const StatusBadge(
        label: 'Running',
        tone: StatusTone.info,
      ),
      ExecutionStatus.completed => const StatusBadge(
        label: 'Execution Completed',
        tone: StatusTone.neutral,
      ),
      ExecutionStatus.failed => const StatusBadge(
        label: 'Execution Failed',
        tone: StatusTone.error,
      ),
      ExecutionStatus.cancelled => const StatusBadge(
        label: 'Cancelled',
        tone: StatusTone.warning,
      ),
    };
  }

  factory StatusBadge.fromFinancialOutcome(FinancialOutcome outcome) {
    return switch (outcome) {
      FinancialOutcome.passed => const StatusBadge(
        label: 'Passed',
        tone: StatusTone.success,
      ),
      FinancialOutcome.failed => const StatusBadge(
        label: 'Discrepancy Detected',
        tone: StatusTone.error,
      ),
      FinancialOutcome.inconclusive => const StatusBadge(
        label: 'Inconclusive',
        tone: StatusTone.warning,
      ),
    };
  }

  factory StatusBadge.fromBillingStatus(BillingStatus status) {
    return switch (status) {
      BillingStatus.pending => const StatusBadge(
        label: 'Pending',
        tone: StatusTone.neutral,
      ),
      BillingStatus.reported => const StatusBadge(
        label: 'Reported',
        tone: StatusTone.info,
      ),
      BillingStatus.failed => const StatusBadge(
        label: 'Failed',
        tone: StatusTone.error,
      ),
      BillingStatus.paid => const StatusBadge(
        label: 'Paid',
        tone: StatusTone.success,
      ),
      BillingStatus.awaitingPayment => const StatusBadge(
        label: 'Awaiting Payment',
        tone: StatusTone.warning,
      ),
    };
  }

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (bg, fg) = switch (tone) {
      StatusTone.neutral => (palette.neutralBg, palette.secondaryText),
      StatusTone.info => (palette.infoBg, palette.info),
      StatusTone.success => (palette.successBg, palette.success),
      StatusTone.warning => (palette.warningBg, palette.warning),
      StatusTone.error => (palette.errorBg, palette.error),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
      ),
    );
  }
}
