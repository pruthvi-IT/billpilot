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
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../projects/presentation/widgets/project_form_dialog.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../cubit/dashboard_cubit.dart';
import '../cubit/dashboard_state.dart';
import '../widgets/billing_overview_card.dart';
import '../widgets/recent_simulations_card.dart';
import '../widgets/summary_metric_card.dart';
import '../widgets/verification_progress_card.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final DashboardCubit _dashboardCubit;

  @override
  void initState() {
    super.initState();
    _dashboardCubit = getIt<DashboardCubit>();
    if (_dashboardCubit.state is DashboardInitial) {
      _dashboardCubit.loadDashboard();
    }
  }

  @override
  void dispose() {
    _dashboardCubit.close();
    super.dispose();
  }

  Future<void> _openCreateProjectDialog() async {
    final created = await showProjectFormDialog(context);
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Project "${created.name}" created.')),
      );
      context.go(RouteNames.projectDetails(created.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _dashboardCubit,
      child: BlocConsumer<DashboardCubit, DashboardState>(
        listener: (context, state) {
          if (state is DashboardLoaded && state.refreshErrorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Refresh failed: ${state.refreshErrorMessage}. Showing cached metrics.',
                ),
              ),
            );
          }
        },
        builder: (context, state) {
          final authState = context.watch<AuthCubit>().state;
          final user = authState is AuthAuthenticated ? authState.user : null;

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _WelcomeBanner(
                  userName: user?.name ?? 'BillPilot Workspace',
                  workspace: user?.workspace ?? 'Sandbox',
                  isRefreshing: state is DashboardRefreshing,
                  onRefresh: () => _dashboardCubit.refresh(),
                  onCreateProject: _openCreateProjectDialog,
                ),
                const SizedBox(height: AppSpacing.lg),
                switch (state) {
                  DashboardInitial() || DashboardLoading() => const SizedBox(
                    height: 320,
                    child: AppLoadingIndicator(
                      message: 'Loading live billing verification metrics...',
                    ),
                  ),
                  DashboardError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _dashboardCubit.loadDashboard(),
                  ),
                  DashboardEmpty(:final summary) => _DashboardEmptyBody(
                    summary: summary,
                    onCreateProject: _openCreateProjectDialog,
                    onViewProjects: () => context.go(RouteNames.projects),
                    onViewBilling: () => context.go(RouteNames.billing),
                  ),
                  DashboardRefreshing(:final previousSummary) =>
                    _DashboardLoadedBody(
                      summary: previousSummary,
                      onCreateProject: _openCreateProjectDialog,
                      onViewProjects: () => context.go(RouteNames.projects),
                      onViewBilling: () => context.go(RouteNames.billing),
                      onOpenProject: (id) =>
                          context.go(RouteNames.projectDetails(id)),
                    ),
                  DashboardLoaded(:final summary) => _DashboardLoadedBody(
                    summary: summary,
                    onCreateProject: _openCreateProjectDialog,
                    onViewProjects: () => context.go(RouteNames.projects),
                    onViewBilling: () => context.go(RouteNames.billing),
                    onOpenProject: (id) =>
                        context.go(RouteNames.projectDetails(id)),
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

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({
    required this.userName,
    required this.workspace,
    required this.isRefreshing,
    required this.onRefresh,
    required this.onCreateProject,
  });

  final String userName;
  final String workspace;
  final bool isRefreshing;
  final VoidCallback onRefresh;
  final VoidCallback onCreateProject;

  @override
  Widget build(BuildContext context) {
    return ContentCard(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.md,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    Text(
                      'Welcome back, $userName',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SandboxEnvironmentLabel(),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '$workspace Workspace · Validate subscription billing behavior before it reaches your customers.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AppSecondaryButton(
                label: isRefreshing ? 'Refreshing...' : 'Refresh',
                icon: Icons.refresh,
                onPressed: isRefreshing ? null : onRefresh,
              ),
              AppPrimaryButton(
                label: 'Create Project',
                icon: Icons.add,
                onPressed: onCreateProject,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashboardEmptyBody extends StatelessWidget {
  const _DashboardEmptyBody({
    required this.summary,
    required this.onCreateProject,
    required this.onViewProjects,
    required this.onViewBilling,
  });

  final DashboardSummary summary;
  final VoidCallback onCreateProject;
  final VoidCallback onViewProjects;
  final VoidCallback onViewBilling;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ContentCard(
          child: AppEmptyState(
            icon: Icons.rocket_launch_outlined,
            title: 'No billing validation projects yet',
            description:
                'Create your first project to define natural-language billing policies, simulate Stripe Test Clocks, and catch discrepancies before release.',
            action: AppPrimaryButton(
              label: 'Create First Project',
              icon: Icons.add,
              onPressed: onCreateProject,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _QuickActionsCard(
          onCreateProject: onCreateProject,
          onViewProjects: onViewProjects,
          onViewBilling: onViewBilling,
        ),
      ],
    );
  }
}

class _DashboardLoadedBody extends StatelessWidget {
  const _DashboardLoadedBody({
    required this.summary,
    required this.onCreateProject,
    required this.onViewProjects,
    required this.onViewBilling,
    required this.onOpenProject,
  });

  final DashboardSummary summary;
  final VoidCallback onCreateProject;
  final VoidCallback onViewProjects;
  final VoidCallback onViewBilling;
  final void Function(String projectId) onOpenProject;

  @override
  Widget build(BuildContext context) {
    final screenSize = ResponsiveBreakpoints.of(context);
    final isDesktop =
        screenSize == ScreenSize.desktop || screenSize == ScreenSize.laptop;
    final isMobile = screenSize == ScreenSize.mobile;

    final overbillingText = AppFormatters.formatCurrencyMinor(
      summary.detectedOverbillingMinor,
      currency: summary.currency,
    );

    final metricCards = [
      SummaryMetricCard(
        label: 'Total Projects',
        value: '${summary.totalProjects}',
        description: 'Active billing validation workspaces',
        icon: Icons.folder_outlined,
        accentColor: AppColors.primary,
        accentBackground: AppColors.infoBg,
      ),
      SummaryMetricCard(
        label: 'Completed Test Suites',
        value: '${summary.completedTestSuites}',
        description: 'Simulations completed in Stripe sandbox',
        icon: Icons.task_alt_outlined,
        accentColor: AppColors.success,
        accentBackground: AppColors.successBg,
      ),
      SummaryMetricCard(
        label: 'Failed Financial Checks',
        value: '${summary.failedFinancialChecks}',
        description: 'Assertions with invoice discrepancies',
        icon: Icons.warning_amber_rounded,
        accentColor: summary.failedFinancialChecks > 0
            ? AppColors.error
            : AppColors.secondaryText,
        accentBackground: summary.failedFinancialChecks > 0
            ? AppColors.errorBg
            : AppColors.neutralBg,
      ),
      SummaryMetricCard(
        label: 'Detected Overbilling',
        value: overbillingText,
        description: 'Sandbox-detected excess invoice charges',
        icon: Icons.payments_outlined,
        accentColor: summary.detectedOverbillingMinor > 0
            ? AppColors.error
            : AppColors.success,
        accentBackground: summary.detectedOverbillingMinor > 0
            ? AppColors.errorBg
            : AppColors.successBg,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = isMobile
                ? 1
                : (constraints.maxWidth >= 920 ? 4 : 2);
            final spacing = AppSpacing.md;
            final cardWidth =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final card in metricCards)
                  SizedBox(width: cardWidth, child: card),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: VerificationProgressCard(summary: summary),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                flex: 2,
                child: BillingOverviewCard(
                  billing: summary.billing,
                  onViewBilling: onViewBilling,
                ),
              ),
            ],
          )
        else ...[
          VerificationProgressCard(summary: summary),
          const SizedBox(height: AppSpacing.lg),
          BillingOverviewCard(
            billing: summary.billing,
            onViewBilling: onViewBilling,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        RecentSimulationsCard(
          simulations: summary.recentSimulations,
          onOpenProject: onOpenProject,
          onOpenSimulation: (sim) {
            if (sim.executionStatus == 'completed') {
              context.go(RouteNames.executionReport(sim.executionId));
            } else {
              context.go(RouteNames.executionDetails(sim.executionId));
            }
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        _QuickActionsCard(
          onCreateProject: onCreateProject,
          onViewProjects: onViewProjects,
          onViewBilling: onViewBilling,
        ),
      ],
    );
  }
}

class _QuickActionsCard extends StatelessWidget {
  const _QuickActionsCard({
    required this.onCreateProject,
    required this.onViewProjects,
    required this.onViewBilling,
  });

  final VoidCallback onCreateProject;
  final VoidCallback onViewProjects;
  final VoidCallback onViewBilling;

  @override
  Widget build(BuildContext context) {
    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Quick Actions',
            subtitle: 'Navigate core billing validation workflows',
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AppPrimaryButton(
                label: 'Create Project',
                icon: Icons.add,
                onPressed: onCreateProject,
              ),
              AppSecondaryButton(
                label: 'View Projects',
                icon: Icons.folder_open_outlined,
                onPressed: onViewProjects,
              ),
              AppSecondaryButton(
                label: 'View Billing',
                icon: Icons.credit_card_outlined,
                onPressed: onViewBilling,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
