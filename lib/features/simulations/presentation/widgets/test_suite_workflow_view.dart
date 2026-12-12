import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../projects/presentation/widgets/test_suite_status_badge.dart';
import '../../domain/entities/billing_configuration.dart';
import '../../domain/entities/billing_rules.dart';
import '../cubit/execution_cubit.dart';
import '../cubit/execution_state.dart';
import '../cubit/test_suite_workflow_cubit.dart';
import '../cubit/test_suite_workflow_state.dart';
import 'billing_policy_editor.dart';
import 'clarification_panel.dart';
import 'execution_confirmation_dialog.dart';
import 'extracted_rules_card.dart';
import 'proposed_configuration_form.dart';
import 'scenario_card.dart';
import 'workflow_stepper.dart';

class TestSuiteWorkflowView extends StatelessWidget {
  const TestSuiteWorkflowView({required this.title, super.key});

  final String title;

  Future<void> _handleBack(
    BuildContext context,
    TestSuiteWorkflowState state,
  ) async {
    if (state.hasUnsavedChanges) {
      final leave = await showAppConfirmationDialog(
        context,
        title: 'Discard unsaved changes?',
        message:
            'You have unsaved edits in this test suite. Leaving now will discard them.',
        confirmLabel: 'Discard & Leave',
      );
      if (!leave || !context.mounted) {
        return;
      }
    }
    context.go(RouteNames.simulations);
  }

  Future<void> _handleRunSimulation(
    BuildContext context,
    TestSuiteWorkflowState state,
  ) async {
    final suite = state.suite;
    if (suite == null || !suite.isApproved) {
      return;
    }

    final projectName =
        state.projects
            .where((p) => p.id == suite.projectId)
            .map((p) => p.name)
            .firstOrNull ??
        'Project';

    final confirmed = await showExecutionConfirmationDialog(
      context,
      suite: suite,
      projectName: projectName,
      scenarioCount: state.scenarios.length,
    );
    if (!confirmed || !context.mounted) {
      return;
    }

    final executionCubit = getIt<ExecutionCubit>();
    try {
      final execution = await executionCubit.startExecution(suite.id);
      if (!context.mounted) {
        return;
      }
      if (execution != null) {
        context.go(RouteNames.executionDetails(execution.id));
      } else {
        final execState = executionCubit.state;
        final msg = execState is ExecutionError
            ? execState.message
            : 'Failed to start Stripe simulation.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      await executionCubit.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TestSuiteWorkflowCubit, TestSuiteWorkflowState>(
      listener: (context, state) {
        if (state.infoMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.infoMessage!)));
        }
      },
      builder: (context, state) {
        final cubit = context.read<TestSuiteWorkflowCubit>();

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                onPressed: () => _handleBack(context, state),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Back to Simulations'),
              ),
              const SizedBox(height: AppSpacing.sm),
              PageHeader(
                title: state.suite?.name ?? title,
                subtitle: state.suite != null
                    ? 'Suite ID: ${state.suite!.id}'
                    : 'Create a billing policy, configure proposed Stripe settings, analyze with Gemini, and approve scenarios.',
                trailing: state.suite != null
                    ? TestSuiteStatusBadge(status: state.suite!.status)
                    : null,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (state.isInitializing)
                const SizedBox(
                  height: 320,
                  child: AppLoadingIndicator(
                    message: 'Loading simulation workflow...',
                  ),
                )
              else if (state.loadError != null)
                AppErrorState(
                  message: state.loadError!,
                  onRetry: () => context.go(RouteNames.simulations),
                )
              else ...[
                WorkflowStepper(
                  currentStep: state.currentStep,
                  onStepTapped: cubit.goToStep,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (state.actionError != null) ...[
                  _ErrorBanner(message: state.actionError!),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (state.isApproved && state.suite != null) ...[
                  _ApprovedBanner(
                    approvedAt:
                        state.suite!.approvedAt ?? state.suite!.updatedAt,
                    onRunSimulation: () => _handleRunSimulation(context, state),
                    onViewHistory: () =>
                        context.go(RouteNames.suiteExecutions(state.suite!.id)),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                switch (state.currentStep) {
                  0 => BillingPolicyEditor(
                    projects: state.projects,
                    selectedProjectId: state.selectedProjectId,
                    initialName: state.name,
                    initialPolicy: state.billingPolicy,
                    isEditable: state.isEditable,
                    isSaving: state.isSaving,
                    hasSavedSuite: state.suite != null,
                    onChanged: ({projectId, name, billingPolicy}) =>
                        cubit.updateDraft(
                          projectId: projectId,
                          name: name,
                          billingPolicy: billingPolicy,
                        ),
                    onSaveDraft: () => cubit.saveDraft(),
                    onContinue: () async {
                      if (state.isEditable &&
                          (state.suite == null || state.hasUnsavedChanges)) {
                        await cubit.saveDraft(advanceToNextStep: true);
                      } else {
                        cubit.goToStep(1);
                      }
                    },
                  ),
                  1 => ProposedConfigurationForm(
                    initialConfig: state.proposedConfiguration,
                    isEditable: state.isEditable,
                    isSaving: state.isSaving,
                    onChanged: (config) =>
                        cubit.updateDraft(proposedConfiguration: config),
                    onBack: () => cubit.goToStep(0),
                    onSaveDraft: () => cubit.saveDraft(),
                    onContinue: () async {
                      if (state.isEditable &&
                          (state.suite == null || state.hasUnsavedChanges)) {
                        await cubit.saveDraft(advanceToNextStep: true);
                      } else {
                        cubit.goToStep(2);
                      }
                    },
                  ),
                  2 => _AiAnalysisStage(state: state, cubit: cubit),
                  _ => _ScenarioReviewStage(state: state, cubit: cubit),
                },
              ],
            ],
          ),
        );
      },
    );
  }
}

class _AiAnalysisStage extends StatelessWidget {
  const _AiAnalysisStage({required this.state, required this.cubit});

  final TestSuiteWorkflowState state;
  final TestSuiteWorkflowCubit cubit;

  @override
  Widget build(BuildContext context) {
    final screenSize = ResponsiveBreakpoints.of(context);
    final isWide =
        screenSize == ScreenSize.desktop || screenSize == ScreenSize.laptop;
    final textTheme = Theme.of(context).textTheme;
    final suite = state.suite;
    final analysis = suite?.extractedAnalysis;
    final clarifications =
        analysis?.clarificationQuestions ?? suite?.clarificationQuestions ?? [];
    final unsupported = analysis?.unsupportedRequirements ?? const <String>[];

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
                    title: 'Stage 3 — Gemini AI Policy Analysis',
                    subtitle:
                        'Gemini extracts structured pricing rules, assumptions, and ambiguous requirements without altering your proposed Stripe configuration.',
                  ),
                  if (suite == null || suite.isAnalyzable)
                    AppPrimaryButton(
                      label: state.isAnalyzing
                          ? 'Analyzing with Gemini...'
                          : (analysis != null
                                ? 'Re-analyze Billing Policy'
                                : 'Analyze Billing Policy'),
                      icon: Icons.auto_awesome_outlined,
                      isLoading: state.isAnalyzing,
                      onPressed: state.isBusy ? null : cubit.analyzePolicy,
                    ),
                ],
              ),
              if (state.isAnalyzing) ...[
                const SizedBox(height: AppSpacing.xl),
                const AppLoadingIndicator(
                  message:
                      'Analyzing billing policy via Gemini (extracting rules and checking for ambiguity)...',
                ),
              ],
            ],
          ),
        ),
        if (!state.isAnalyzing && analysis != null) ...[
          const SizedBox(height: AppSpacing.lg),
          if (clarifications.isNotEmpty || unsupported.isNotEmpty) ...[
            ClarificationPanel(
              clarificationQuestions: clarifications,
              unsupportedRequirements: unsupported,
              onEditPolicy: state.isEditable ? () => cubit.goToStep(0) : null,
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          _IntentVsConfigStrip(
            analysis: analysis,
            proposed: state.proposedConfiguration,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: ExtractedRulesCard(analysis: analysis),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  flex: 2,
                  child: _OriginalPolicyCard(policy: state.billingPolicy),
                ),
              ],
            )
          else ...[
            ExtractedRulesCard(analysis: analysis),
            const SizedBox(height: AppSpacing.lg),
            _OriginalPolicyCard(policy: state.billingPolicy),
          ],
        ] else if (!state.isAnalyzing && analysis == null) ...[
          const SizedBox(height: AppSpacing.lg),
          ContentCard(
            child: Text(
              'Click "Analyze Billing Policy" above to send your policy to Gemini through the BillPilot backend.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            AppSecondaryButton(
              label: 'Back to Configuration',
              icon: Icons.arrow_back,
              onPressed: state.isBusy ? null : () => cubit.goToStep(1),
            ),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (suite != null && suite.canGenerateScenarios)
                  AppPrimaryButton(
                    label: state.isGeneratingScenarios
                        ? 'Generating Scenarios...'
                        : 'Generate Test Scenarios',
                    icon: Icons.science_outlined,
                    isLoading: state.isGeneratingScenarios,
                    onPressed: state.isBusy ? null : cubit.generateScenarios,
                  )
                else if (state.scenarios.isNotEmpty || state.isApproved)
                  AppPrimaryButton(
                    label: 'View Scenarios',
                    icon: Icons.arrow_forward,
                    onPressed: () => cubit.goToStep(3),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _OriginalPolicyCard extends StatelessWidget {
  const _OriginalPolicyCard({required this.policy});

  final String policy;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Original Billing Policy',
            subtitle: 'Natural-language input submitted for analysis',
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.neutralBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              policy,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.primaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScenarioReviewStage extends StatelessWidget {
  const _ScenarioReviewStage({required this.state, required this.cubit});

  final TestSuiteWorkflowState state;
  final TestSuiteWorkflowCubit cubit;

  @override
  Widget build(BuildContext context) {
    final suite = state.suite;
    final scenarios = state.scenarios;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ContentCard(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              const SectionHeader(
                title: 'Stage 4 — Scenario Review & Approval',
                subtitle:
                    'Review AI-generated scenarios and deterministic expected financial amounts before approving for Stripe Test Clock simulation.',
              ),
              if (suite != null && !suite.isApproved)
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (suite.canGenerateScenarios)
                      AppSecondaryButton(
                        label: state.isGeneratingScenarios
                            ? 'Regenerating...'
                            : 'Regenerate Scenarios',
                        icon: Icons.refresh,
                        onPressed: state.isBusy
                            ? null
                            : cubit.generateScenarios,
                      ),
                    if (scenarios.isNotEmpty)
                      AppPrimaryButton(
                        label: state.isApproving
                            ? 'Approving...'
                            : 'Approve Test Suite',
                        icon: Icons.verified_outlined,
                        isLoading: state.isApproving,
                        onPressed: state.isBusy ? null : cubit.approveSuite,
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (state.isGeneratingScenarios)
          const SizedBox(
            height: 240,
            child: AppLoadingIndicator(
              message:
                  'Generating scenarios with Gemini and computing deterministic expected assertions...',
            ),
          )
        else if (scenarios.isEmpty)
          ContentCard(
            child: AppEmptyState(
              icon: Icons.science_outlined,
              title: 'No scenarios generated yet',
              description:
                  'Return to Stage 3 and generate scenarios from your analyzed billing rules.',
              action: AppPrimaryButton(
                label: 'Go to AI Analysis',
                onPressed: () => cubit.goToStep(2),
              ),
            ),
          )
        else
          Column(
            children: [
              for (var i = 0; i < scenarios.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                ScenarioCard(scenario: scenarios[i]),
              ],
            ],
          ),
        const SizedBox(height: AppSpacing.lg),
        AppSecondaryButton(
          label: 'Back to AI Analysis',
          icon: Icons.arrow_back,
          onPressed: state.isBusy ? null : () => cubit.goToStep(2),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedBanner extends StatelessWidget {
  const _ApprovedBanner({
    required this.approvedAt,
    required this.onRunSimulation,
    required this.onViewHistory,
  });

  final DateTime approvedAt;
  final VoidCallback onRunSimulation;
  final VoidCallback onViewHistory;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.sm,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.verified_outlined,
                color: AppColors.success,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  'Approved on ${AppFormatters.formatDateTime(approvedAt)}. '
                  'Rules, proposed configuration, and scenarios are locked and ready for Stripe simulation.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AppSecondaryButton(
                label: 'Execution History',
                icon: Icons.history,
                onPressed: onViewHistory,
              ),
              AppPrimaryButton(
                label: 'Run Simulation',
                icon: Icons.play_arrow_rounded,
                onPressed: onRunSimulation,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IntentVsConfigStrip extends StatelessWidget {
  const _IntentVsConfigStrip({required this.analysis, required this.proposed});

  final BillingPolicyAnalysis analysis;
  final BillingConfiguration proposed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final rules = analysis.rules;

    final expectedDiscount = rules.firstPaidMonthDiscountPercent ?? 0;
    final proposedDiscount = proposed.discountEnabled
        ? proposed.discountPercent
        : 0;
    final discountMismatch = expectedDiscount != proposedDiscount;
    final priceMismatch =
        rules.recurringPriceMinor != null &&
        rules.recurringPriceMinor != proposed.recurringPriceMinor;
    final trialMismatch =
        rules.trialDays != null && rules.trialDays != proposed.trialDays;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                (discountMismatch || priceMismatch || trialMismatch)
                    ? Icons.compare_arrows_rounded
                    : Icons.check_circle_outline,
                size: 18,
                color: (discountMismatch || priceMismatch || trialMismatch)
                    ? palette.warning
                    : palette.success,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Policy Intent vs. Proposed Stripe Configuration',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              _ComparePill(
                label: 'Recurring Price',
                intent: rules.recurringPriceMinor != null
                    ? AppFormatters.formatCurrencyMinor(
                        rules.recurringPriceMinor!,
                        currency: rules.currency ?? 'USD',
                      )
                    : 'Not specified',
                actual: AppFormatters.formatCurrencyMinor(
                  proposed.recurringPriceMinor,
                  currency: proposed.currency,
                ),
                mismatch: priceMismatch,
              ),
              _ComparePill(
                label: 'Trial Days',
                intent: rules.trialDays != null
                    ? '${rules.trialDays}d'
                    : 'Not specified',
                actual: '${proposed.trialDays}d',
                mismatch: trialMismatch,
              ),
              _ComparePill(
                label: 'First-Month Discount',
                intent: expectedDiscount > 0 ? '$expectedDiscount%' : 'None',
                actual: proposedDiscount > 0
                    ? '$proposedDiscount%'
                    : 'Disabled',
                mismatch: discountMismatch,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ComparePill extends StatelessWidget {
  const _ComparePill({
    required this.label,
    required this.intent,
    required this.actual,
    required this.mismatch,
  });

  final String label;
  final String intent;
  final String actual;
  final bool mismatch;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: mismatch ? palette.warningBg : palette.neutralBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: mismatch
              ? palette.warning.withValues(alpha: 0.4)
              : palette.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: palette.secondaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Intent: $intent  |  Stripe: $actual',
            style: textTheme.bodySmall?.copyWith(
              color: mismatch ? palette.warning : palette.primaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
