import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../cubit/execution_cubit.dart';
import '../cubit/execution_state.dart';
import '../widgets/execution_status_card.dart';
import '../widgets/execution_timeline.dart';

class ExecutionProgressPage extends StatefulWidget {
  const ExecutionProgressPage({required this.executionId, super.key});

  final String executionId;

  @override
  State<ExecutionProgressPage> createState() => _ExecutionProgressPageState();
}

class _ExecutionProgressPageState extends State<ExecutionProgressPage> {
  late final ExecutionCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = getIt<ExecutionCubit>()..loadExecution(widget.executionId);
  }

  @override
  void didUpdateWidget(covariant ExecutionProgressPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.executionId != widget.executionId) {
      _cubit.loadExecution(widget.executionId);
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
      child: BlocListener<ExecutionCubit, ExecutionState>(
        listenWhen: (previous, current) =>
            previous is ExecutionLoaded &&
            !previous.execution.isTerminal &&
            current is ExecutionLoaded &&
            current.execution.isCompleted,
        listener: (context, state) {
          if (state is ExecutionLoaded && state.execution.isCompleted) {
            context.go(RouteNames.executionReport(state.execution.id));
          }
        },
        child: BlocBuilder<ExecutionCubit, ExecutionState>(
          builder: (context, state) {
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton.icon(
                    onPressed: () => context.go(RouteNames.simulations),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('Back to Simulations'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  switch (state) {
                    ExecutionInitial() ||
                    ExecutionLoading() ||
                    ExecutionStarting() => const SizedBox(
                      height: 320,
                      child: AppLoadingIndicator(
                        message: 'Loading Stripe simulation execution...',
                      ),
                    ),
                    ExecutionError(:final message) => AppErrorState(
                      message: message,
                      onRetry: () => _cubit.loadExecution(widget.executionId),
                    ),
                    ExecutionLoaded(
                      :final execution,
                      :final usage,
                      :final isPolling,
                      :final lastPollError,
                      :final lastUpdatedAt,
                    ) =>
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PageHeader(
                            title:
                                execution.snapshotSuiteName ??
                                'Stripe Simulation Execution',
                            subtitle:
                                'Leaving this page does not cancel the backend Stripe simulation. Reopen anytime via Execution History.',
                            trailing: Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                AppSecondaryButton(
                                  label: 'Refresh',
                                  icon: Icons.refresh,
                                  onPressed: () => _cubit.refresh(),
                                ),
                                AppSecondaryButton(
                                  label: 'Execution History',
                                  icon: Icons.history,
                                  onPressed: () => context.go(
                                    RouteNames.suiteExecutions(
                                      execution.testSuiteId,
                                    ),
                                  ),
                                ),
                                if (execution.isCompleted)
                                  AppPrimaryButton(
                                    label: 'View Financial Report',
                                    icon: Icons.assessment_outlined,
                                    onPressed: () => context.go(
                                      RouteNames.executionReport(execution.id),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (lastPollError != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: AppColors.warningBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Temporary polling issue: $lastPollError. Retrying with backoff...',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: AppColors.warning),
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          ExecutionStatusCard(
                            execution: execution,
                            usage: usage,
                            isPolling: isPolling,
                            lastUpdatedAt: lastUpdatedAt,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          ExecutionTimeline(execution: execution),
                        ],
                      ),
                  },
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
