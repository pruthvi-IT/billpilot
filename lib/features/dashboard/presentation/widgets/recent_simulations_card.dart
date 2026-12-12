import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/dashboard_summary.dart';

class RecentSimulationsCard extends StatelessWidget {
  const RecentSimulationsCard({
    required this.simulations,
    required this.onOpenProject,
    this.onOpenSimulation,
    super.key,
  });

  final List<RecentSimulation> simulations;
  final void Function(String projectId) onOpenProject;
  final void Function(RecentSimulation simulation)? onOpenSimulation;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isMobile = ResponsiveBreakpoints.of(context) == ScreenSize.mobile;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Recent Simulations',
            subtitle:
                'Execution completion is tracked separately from deterministic financial outcomes',
          ),
          const SizedBox(height: AppSpacing.md),
          if (simulations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: AppEmptyState(
                icon: Icons.play_circle_outline,
                title: 'No simulations executed yet',
                description:
                    'Approve a test suite and run a Stripe Test Clock simulation to see verification results here.',
              ),
            )
          else if (isMobile)
            Column(
              children: [
                for (var i = 0; i < simulations.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.lg),
                  _MobileSimulationTile(
                    simulation: simulations[i],
                    onTap: () => onOpenSimulation != null
                        ? onOpenSimulation!(simulations[i])
                        : onOpenProject(simulations[i].projectId),
                  ),
                ],
              ],
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 760),
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2.2),
                    1: FlexColumnWidth(1.5),
                    2: FlexColumnWidth(1.4),
                    3: FlexColumnWidth(1.5),
                    4: FlexColumnWidth(1.1),
                    5: FlexColumnWidth(1.4),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.border),
                        ),
                      ),
                      children: [
                        _headerCell(context, 'Test Suite & Project'),
                        _headerCell(context, 'Execution Status'),
                        _headerCell(context, 'Financial Outcome'),
                        _headerCell(context, 'Checks (Pass / Fail)'),
                        _headerCell(context, 'Duration'),
                        _headerCell(context, 'Executed At'),
                      ],
                    ),
                    for (final sim in simulations)
                      TableRow(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        children: [
                          InkWell(
                            onTap: () => onOpenSimulation != null
                                ? onOpenSimulation!(sim)
                                : onOpenProject(sim.projectId),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.md,
                                horizontal: AppSpacing.xs,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sim.testSuiteName,
                                    style: textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryText,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    sim.projectName,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: StatusBadge.fromExecutionStatus(
                              _parseExecutionStatus(sim.executionStatus),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: StatusBadge.fromFinancialOutcome(
                              _parseFinancialOutcome(sim.financialOutcome),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              '${sim.passedChecks} passed / ${sim.failedChecks} failed',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.primaryText,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatDurationSeconds(
                                sim.durationSeconds,
                              ),
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatDateTime(sim.createdAt),
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _headerCell(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: AppSpacing.sm,
        left: AppSpacing.xs,
        right: AppSpacing.xs,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.secondaryText,
        ),
      ),
    );
  }
}

class _MobileSimulationTile extends StatelessWidget {
  const _MobileSimulationTile({required this.simulation, required this.onTap});

  final RecentSimulation simulation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              simulation.testSuiteName,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              simulation.projectName,
              style: textTheme.bodySmall?.copyWith(color: AppColors.primary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                StatusBadge.fromExecutionStatus(
                  _parseExecutionStatus(simulation.executionStatus),
                ),
                StatusBadge.fromFinancialOutcome(
                  _parseFinancialOutcome(simulation.financialOutcome),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${simulation.passedChecks} passed / ${simulation.failedChecks} failed · '
              '${AppFormatters.formatDurationSeconds(simulation.durationSeconds)} · '
              '${AppFormatters.formatDateTime(simulation.createdAt)}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

ExecutionStatus _parseExecutionStatus(String raw) {
  return switch (raw) {
    'pending' => ExecutionStatus.pending,
    'running' => ExecutionStatus.running,
    'completed' => ExecutionStatus.completed,
    'failed' => ExecutionStatus.failed,
    'cancelled' => ExecutionStatus.cancelled,
    _ => ExecutionStatus.pending,
  };
}

FinancialOutcome _parseFinancialOutcome(String raw) {
  return switch (raw) {
    'passed' => FinancialOutcome.passed,
    'failed' => FinancialOutcome.failed,
    _ => FinancialOutcome.inconclusive,
  };
}
