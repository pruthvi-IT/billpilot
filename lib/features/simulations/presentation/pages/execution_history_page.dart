import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/execution.dart';
import '../cubit/execution_history_cubit.dart';
import '../cubit/execution_history_state.dart';

class ExecutionHistoryPage extends StatefulWidget {
  const ExecutionHistoryPage({required this.suiteId, super.key});

  final String suiteId;

  @override
  State<ExecutionHistoryPage> createState() => _ExecutionHistoryPageState();
}

class _ExecutionHistoryPageState extends State<ExecutionHistoryPage> {
  late final ExecutionHistoryCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = getIt<ExecutionHistoryCubit>()..loadHistory(widget.suiteId);
  }

  @override
  void didUpdateWidget(covariant ExecutionHistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.suiteId != widget.suiteId) {
      _cubit.loadHistory(widget.suiteId);
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocBuilder<ExecutionHistoryCubit, ExecutionHistoryState>(
        builder: (context, state) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      context.go(RouteNames.simulationDetails(widget.suiteId)),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Back to Test Suite'),
                ),
                const SizedBox(height: AppSpacing.sm),
                switch (state) {
                  ExecutionHistoryInitial() ||
                  ExecutionHistoryLoading() => const SizedBox(
                    height: 300,
                    child: AppLoadingIndicator(
                      message: 'Loading execution history...',
                    ),
                  ),
                  ExecutionHistoryError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _cubit.loadHistory(widget.suiteId),
                  ),
                  ExecutionHistoryLoaded(
                    :final suite,
                    :final executions,
                    :final usageByExecutionId,
                  ) =>
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PageHeader(
                          title: '${suite.name} — Executions',
                          subtitle:
                              'Historical Stripe Test Clock runs and financial verification reports.',
                          trailing: AppSecondaryButton(
                            label: 'Refresh',
                            icon: Icons.refresh,
                            onPressed: () => _cubit.loadHistory(widget.suiteId),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (executions.isEmpty)
                          ContentCard(
                            child: AppEmptyState(
                              icon: Icons.history,
                              title: 'No executions recorded yet',
                              description:
                                  'Run this approved test suite to simulate billing periods in Stripe sandbox.',
                              action: AppPrimaryButton(
                                label: 'Open Test Suite',
                                onPressed: () => context.go(
                                  RouteNames.simulationDetails(suite.id),
                                ),
                              ),
                            ),
                          )
                        else
                          ContentCard(
                            child: Column(
                              children: [
                                for (var i = 0; i < executions.length; i++) ...[
                                  if (i > 0)
                                    const Divider(height: AppSpacing.lg),
                                  _ExecutionRow(
                                    execution: executions[i],
                                    usage: usageByExecutionId[executions[i].id],
                                  ),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                },
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ExecutionRow extends StatelessWidget {
  const _ExecutionRow({required this.execution, this.usage});

  final TestExecution execution;
  final ExecutionUsageInfo? usage;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Execution ${execution.id.substring(0, 8)}',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: 4,
              children: [
                Text(
                  'Started: ${execution.startedAt != null ? AppFormatters.formatDateTime(execution.startedAt!) : AppFormatters.formatDateTime(execution.createdAt)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
                Text(
                  'Duration: ${AppFormatters.formatDurationSeconds(execution.durationSeconds)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
                if (usage != null)
                  Text(
                    'Usage: ${usage!.status} (${AppFormatters.formatCurrencyMinor(usage!.unitPriceMinor * usage!.quantity, currency: usage!.currency)})',
                    style: textTheme.bodySmall?.copyWith(
                      color: usage!.status == 'reported'
                          ? AppColors.success
                          : AppColors.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusBadge.fromExecutionStatus(_parseStatus(execution.status)),
            AppSecondaryButton(
              label: 'View Progress',
              onPressed: () =>
                  context.go(RouteNames.executionDetails(execution.id)),
            ),
            if (execution.isCompleted)
              AppPrimaryButton(
                label: 'View Report',
                onPressed: () =>
                    context.go(RouteNames.executionReport(execution.id)),
              ),
          ],
        ),
      ],
    );
  }

  ExecutionStatus _parseStatus(String raw) {
    return switch (raw) {
      'pending' => ExecutionStatus.pending,
      'running' => ExecutionStatus.running,
      'completed' => ExecutionStatus.completed,
      'failed' => ExecutionStatus.failed,
      'cancelled' => ExecutionStatus.cancelled,
      _ => ExecutionStatus.pending,
    };
  }
}
