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
import '../../../simulations/data/models/billing_configuration_model.dart';
import '../../../simulations/domain/entities/billing_configuration.dart';
import '../../../simulations/domain/entities/execution.dart';
import '../../domain/entities/financial_report.dart';
import '../cubit/financial_report_cubit.dart';
import '../cubit/financial_report_state.dart';
import '../cubit/root_cause_analysis_cubit.dart';
import '../cubit/root_cause_analysis_state.dart';
import '../widgets/assertion_results_table.dart';
import '../widgets/financial_impact_calculator.dart';
import '../widgets/financial_summary_cards.dart';
import '../widgets/invoice_evidence_panel.dart';
import '../widgets/root_cause_analysis_card.dart';

class FinancialReportPage extends StatefulWidget {
  const FinancialReportPage({required this.executionId, super.key});

  final String executionId;

  @override
  State<FinancialReportPage> createState() => _FinancialReportPageState();
}

class _FinancialReportPageState extends State<FinancialReportPage> {
  late final FinancialReportCubit _reportCubit;
  late final RootCauseAnalysisCubit _analysisCubit;
  VerificationResultItem? _selectedResult;

  @override
  void initState() {
    super.initState();
    _reportCubit = getIt<FinancialReportCubit>()
      ..loadReport(widget.executionId);
    _analysisCubit = getIt<RootCauseAnalysisCubit>();
  }

  @override
  void didUpdateWidget(covariant FinancialReportPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.executionId != widget.executionId) {
      _selectedResult = null;
      _reportCubit.loadReport(widget.executionId);
    }
  }

  @override
  void dispose() {
    _reportCubit.close();
    _analysisCubit.close();
    super.dispose();
  }

  Future<void> _handlePrepareCorrectedDraft(
    BuildContext context,
    FinancialReportLoaded loaded,
    BillingAnalysisItem analysis,
  ) async {
    final execution = loaded.execution;
    if (execution == null) {
      return;
    }
    final rawConfig = execution.inputSnapshot['proposed_configuration'];
    if (rawConfig is! Map<String, dynamic>) {
      return;
    }
    final baseConfig = BillingConfigurationModel.fromJson(rawConfig);
    final changes = analysis.allSuggestedChanges;
    final correctedConfig = FinancialReportCubit.applySuggestedChanges(
      baseConfig,
      changes,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => _CorrectedDraftConfirmationDialog(
        before: baseConfig,
        after: correctedConfig,
        changes: changes,
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    final created = await _reportCubit.createCorrectedDraft(
      correctedConfig: correctedConfig,
    );
    if (created != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Created corrected draft "${created.name}".')),
      );
      context.go(RouteNames.simulationDetails(created.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _reportCubit),
        BlocProvider.value(value: _analysisCubit),
      ],
      child: BlocConsumer<FinancialReportCubit, FinancialReportState>(
        listener: (context, state) {
          if (state is FinancialReportLoaded) {
            _analysisCubit.seedExisting(state.report.latestAnalysis);
            if (_selectedResult == null && state.report.results.isNotEmpty) {
              setState(() {
                _selectedResult = state.report.results.firstWhere(
                  (r) => r.status == 'fail',
                  orElse: () => state.report.results.first,
                );
              });
            }
            if (state.actionError != null) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.actionError!)));
            }
          }
        },
        builder: (context, state) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go(RouteNames.reports),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Back to Reports'),
                ),
                const SizedBox(height: AppSpacing.sm),
                switch (state) {
                  FinancialReportInitial() ||
                  FinancialReportLoading() => const SizedBox(
                    height: 320,
                    child: AppLoadingIndicator(
                      message: 'Loading financial verification report...',
                    ),
                  ),
                  FinancialReportError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _reportCubit.loadReport(widget.executionId),
                  ),
                  FinancialReportLoaded(
                    :final report,
                    :final execution,
                    :final usage,
                    :final isCreatingCorrectedDraft,
                  ) =>
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PageHeader(
                          title: report.testSuiteName,
                          subtitle:
                              'Execution ID: ${report.executionId}'
                              '${report.verifiedAt != null ? ' · Verified ${AppFormatters.formatDateTime(report.verifiedAt!)}' : ''}'
                              '${execution?.durationSeconds != null ? ' · Duration ${AppFormatters.formatDurationSeconds(execution!.durationSeconds)}' : ''}',
                          trailing: Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const SandboxEnvironmentLabel(),
                              StatusBadge.fromFinancialOutcome(
                                _parseOutcome(report.financialOutcome),
                              ),
                              if (usage != null) _usageBadge(usage),
                              if (execution != null)
                                AppSecondaryButton(
                                  label: 'Execution Details',
                                  onPressed: () => context.go(
                                    RouteNames.executionDetails(execution.id),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (report.totalOverbillingMinor > 0 ||
                            report.totalUnderbillingMinor > 0) ...[
                          _DiscrepancyHeroBanner(
                            report: report,
                            onInspectDiscrepancy: _selectedResult != null
                                ? () => _showEvidenceDialog(
                                    context,
                                    _selectedResult!,
                                    stripeTestClockId:
                                        execution?.stripeTestClockId,
                                    stripeCustomerId:
                                        execution?.stripeCustomerId,
                                    stripeSubscriptionId:
                                        execution?.stripeSubscriptionId,
                                    stripeEvidence: report.stripeEvidence,
                                  )
                                : null,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        FinancialSummaryCards(report: report),
                        const SizedBox(height: AppSpacing.lg),
                        AssertionResultsTable(
                          results: report.results,
                          selectedResultId: _selectedResult?.id,
                          onInspectEvidence: (item) {
                            setState(() => _selectedResult = item);
                            _showEvidenceDialog(
                              context,
                              item,
                              stripeTestClockId: execution?.stripeTestClockId,
                              stripeCustomerId: execution?.stripeCustomerId,
                              stripeSubscriptionId:
                                  execution?.stripeSubscriptionId,
                              stripeEvidence: report.stripeEvidence,
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        InvoiceEvidencePanel(
                          selectedResult: _selectedResult,
                          stripeTestClockId: execution?.stripeTestClockId,
                          stripeCustomerId: execution?.stripeCustomerId,
                          stripeSubscriptionId: execution?.stripeSubscriptionId,
                          stripeEvidence: report.stripeEvidence,
                        ),
                        if (report.totalOverbillingMinor > 0 ||
                            report.totalUnderbillingMinor > 0) ...[
                          const SizedBox(height: AppSpacing.lg),
                          FinancialImpactCalculator(
                            discrepancyMinor: report.totalOverbillingMinor > 0
                                ? report.totalOverbillingMinor
                                : report.totalUnderbillingMinor,
                            currency: report.currency,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        BlocBuilder<
                          RootCauseAnalysisCubit,
                          RootCauseAnalysisState
                        >(
                          builder: (context, analysisState) {
                            final activeAnalysis =
                                analysisState.analysis ?? report.latestAnalysis;
                            return RootCauseAnalysisCard(
                              analysis: activeAnalysis,
                              isGenerating: analysisState.isGenerating,
                              errorMessage: analysisState.errorMessage,
                              onGenerateAnalysis: () => _analysisCubit
                                  .generateAnalysis(widget.executionId),
                              onPrepareCorrectedDraft:
                                  (activeAnalysis != null && execution != null)
                                  ? () => _handlePrepareCorrectedDraft(
                                      context,
                                      state,
                                      activeAnalysis,
                                    )
                                  : null,
                              isCreatingDraft: isCreatingCorrectedDraft,
                            );
                          },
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

  FinancialOutcome _parseOutcome(String raw) {
    return switch (raw) {
      'passed' => FinancialOutcome.passed,
      'failed' => FinancialOutcome.failed,
      _ => FinancialOutcome.inconclusive,
    };
  }

  Widget _usageBadge(ExecutionUsageInfo usage) {
    return switch (usage.status) {
      'reported' => StatusBadge.fromBillingStatus(BillingStatus.reported),
      'failed' => StatusBadge.fromBillingStatus(BillingStatus.failed),
      _ => StatusBadge.fromBillingStatus(BillingStatus.pending),
    };
  }
}

class _CorrectedDraftConfirmationDialog extends StatelessWidget {
  const _CorrectedDraftConfirmationDialog({
    required this.before,
    required this.after,
    required this.changes,
  });

  final BillingConfiguration before;
  final BillingConfiguration after;
  final List<SuggestedConfigChangeItem> changes;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('Prepare Corrected Test Suite Draft'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, minWidth: 320),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BillPilot will create a new draft test suite preserving your original billing policy and applying the selected configuration changes. The original execution and report remain immutable.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Before → After Configuration',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final change in changes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    '• ${change.field}: ${change.currentValue} → ${change.suggestedValue}',
                    style: textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.infoBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Note: This creates a draft only and does not execute Stripe automatically. Running a new simulation after approval may generate another \$2.00 usage charge.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.primaryText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        AppSecondaryButton(
          label: 'Cancel',
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppPrimaryButton(
          label: 'Create Corrected Draft',
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}

void _showEvidenceDialog(
  BuildContext context,
  VerificationResultItem item, {
  String? stripeTestClockId,
  String? stripeCustomerId,
  String? stripeSubscriptionId,
  Map<String, dynamic>? stripeEvidence,
}) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Invoice Evidence — ${item.assertionKey}'),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: InvoiceEvidencePanel(
            selectedResult: item,
            stripeTestClockId: stripeTestClockId,
            stripeCustomerId: stripeCustomerId,
            stripeSubscriptionId: stripeSubscriptionId,
            stripeEvidence: stripeEvidence,
          ),
        ),
      ),
      actions: [
        AppSecondaryButton(
          label: 'Close',
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    ),
  );
}

class _DiscrepancyHeroBanner extends StatelessWidget {
  const _DiscrepancyHeroBanner({
    required this.report,
    required this.onInspectDiscrepancy,
  });

  final ExecutionFinancialReport report;
  final VoidCallback? onInspectDiscrepancy;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final hasOver = report.totalOverbillingMinor > 0;
    final amountFormatted = AppFormatters.formatCurrencyMinor(
      hasOver ? report.totalOverbillingMinor : report.totalUnderbillingMinor,
      currency: report.currency,
    );
    final accent = hasOver ? palette.error : palette.warning;
    final bg = hasOver ? palette.errorBg : palette.warningBg;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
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
              Icon(Icons.warning_amber_rounded, color: accent, size: 24),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasOver
                          ? '+$amountFormatted Sandbox Overbilling Detected'
                          : '-$amountFormatted Sandbox Underbilling Detected',
                      style: textTheme.titleMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${report.failedAssertions} of ${report.totalAssertions} deterministic assertions failed against Stripe sandbox invoices.',
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onInspectDiscrepancy != null)
            AppPrimaryButton(
              label: 'Inspect Failed Invoice',
              icon: Icons.receipt_long_outlined,
              onPressed: onInspectDiscrepancy,
            ),
        ],
      ),
    );
  }
}
