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
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/financial_report.dart';
import '../cubit/reports_cubit.dart';
import '../cubit/reports_state.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late final ReportsCubit _cubit;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cubit = getIt<ReportsCubit>();
    if (_cubit.state is ReportsInitial) {
      _cubit.loadReports();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocConsumer<ReportsCubit, ReportsState>(
        listener: (context, state) {
          if (state is ReportsLoaded && state.refreshErrorMessage != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.refreshErrorMessage!)));
          }
        },
        builder: (context, state) {
          final isRefreshing = state is ReportsRefreshing;
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeader(
                  title: 'Financial Validation Reports',
                  subtitle:
                      'Evidence-backed Stripe invoice comparisons and Gemini root cause analyses.',
                  trailing: AppSecondaryButton(
                    label: isRefreshing ? 'Refreshing...' : 'Refresh',
                    icon: Icons.refresh,
                    onPressed: isRefreshing ? null : () => _cubit.refresh(),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                switch (state) {
                  ReportsInitial() || ReportsLoading() => const SizedBox(
                    height: 300,
                    child: AppLoadingIndicator(
                      message: 'Loading financial verification reports...',
                    ),
                  ),
                  ReportsError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _cubit.loadReports(),
                  ),
                  ReportsEmpty() => ContentCard(
                    child: AppEmptyState(
                      icon: Icons.assessment_outlined,
                      title: 'No financial reports yet',
                      description:
                          'Complete a Stripe Test Clock simulation on an approved test suite to view verification reports here.',
                      action: AppPrimaryButton(
                        label: 'Go to Simulations',
                        onPressed: () => context.go(RouteNames.simulations),
                      ),
                    ),
                  ),
                  ReportsRefreshing(:final previous) => _ReportsContent(
                    loaded: previous,
                    searchController: _searchController,
                    onSearchChanged: _cubit.setSearchQuery,
                    onProjectChanged: _cubit.setProjectFilter,
                    onOutcomeChanged: _cubit.setOutcomeFilter,
                    onViewReport: (execId) =>
                        context.go(RouteNames.executionReport(execId)),
                  ),
                  ReportsLoaded() => _ReportsContent(
                    loaded: state,
                    searchController: _searchController,
                    onSearchChanged: _cubit.setSearchQuery,
                    onProjectChanged: _cubit.setProjectFilter,
                    onOutcomeChanged: _cubit.setOutcomeFilter,
                    onViewReport: (execId) =>
                        context.go(RouteNames.executionReport(execId)),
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

class _ReportsContent extends StatelessWidget {
  const _ReportsContent({
    required this.loaded,
    required this.searchController,
    required this.onSearchChanged,
    required this.onProjectChanged,
    required this.onOutcomeChanged,
    required this.onViewReport,
  });

  final ReportsLoaded loaded;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onProjectChanged;
  final ValueChanged<String?> onOutcomeChanged;
  final ValueChanged<String> onViewReport;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isMobile = ResponsiveBreakpoints.of(context) == ScreenSize.mobile;
    final items = loaded.filteredItems;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 260,
                child: AppTextField(
                  label: 'Search',
                  hintText: 'Filter by suite or project...',
                  controller: searchController,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  onChanged: onSearchChanged,
                ),
              ),
              SizedBox(
                width: 210,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Project', style: textTheme.labelLarge),
                    const SizedBox(height: AppSpacing.sm),
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: loaded.selectedProjectId,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All Projects'),
                        ),
                        for (final p in loaded.projects)
                          DropdownMenuItem<String?>(
                            value: p.id,
                            child: Text(p.name),
                          ),
                      ],
                      onChanged: onProjectChanged,
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Financial Outcome', style: textTheme.labelLarge),
                    const SizedBox(height: AppSpacing.sm),
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: loaded.selectedOutcome,
                      items: const [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All Outcomes'),
                        ),
                        DropdownMenuItem<String?>(
                          value: 'passed',
                          child: Text('Passed'),
                        ),
                        DropdownMenuItem<String?>(
                          value: 'failed',
                          child: Text('Discrepancy Detected'),
                        ),
                        DropdownMenuItem<String?>(
                          value: 'inconclusive',
                          child: Text('Inconclusive'),
                        ),
                      ],
                      onChanged: onOutcomeChanged,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: AppEmptyState(
                icon: Icons.filter_list_off_outlined,
                title: 'No matching reports',
                description: 'Try adjusting your search or filter selections.',
              ),
            )
          else if (isMobile)
            Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.lg),
                  _MobileReportCard(
                    item: items[i],
                    onView: () => onViewReport(items[i].report.executionId),
                  ),
                ],
              ],
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 820),
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2.1),
                    1: FlexColumnWidth(1.5),
                    2: FlexColumnWidth(1.3),
                    3: FlexColumnWidth(1.4),
                    4: FlexColumnWidth(1.2),
                    5: FlexColumnWidth(1.3),
                    6: FlexColumnWidth(1.2),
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
                        _headerCell(context, 'Outcome'),
                        _headerCell(context, 'Checks'),
                        _headerCell(context, 'Over / Under'),
                        _headerCell(context, 'AI Analysis'),
                        _headerCell(context, 'Executed'),
                        _headerCell(context, 'Action'),
                      ],
                    ),
                    for (final item in items)
                      TableRow(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.report.testSuiteName,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.projectName,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: StatusBadge.fromFinancialOutcome(
                              _parseOutcome(item.report.financialOutcome),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              '${item.report.passedAssertions} pass / ${item.report.failedAssertions} fail',
                              style: textTheme.bodySmall,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              '${AppFormatters.formatCurrencyMinor(item.report.totalOverbillingMinor, currency: item.report.currency)} / '
                              '${AppFormatters.formatCurrencyMinor(item.report.totalUnderbillingMinor, currency: item.report.currency)}',
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: item.report.totalOverbillingMinor > 0
                                    ? AppColors.error
                                    : AppColors.primaryText,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              item.report.analysisAvailable
                                  ? 'Available'
                                  : 'Not generated',
                              style: textTheme.bodySmall?.copyWith(
                                color: item.report.analysisAvailable
                                    ? AppColors.success
                                    : AppColors.secondaryText,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatShortDate(item.executedAt),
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
                            child: OutlinedButton(
                              onPressed: () =>
                                  onViewReport(item.report.executionId),
                              child: const Text('View Report'),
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

class _MobileReportCard extends StatelessWidget {
  const _MobileReportCard({required this.item, required this.onView});

  final ReportListingItem item;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.report.testSuiteName,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          item.projectName,
          style: textTheme.bodySmall?.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.sm),
        StatusBadge.fromFinancialOutcome(
          _parseOutcome(item.report.financialOutcome),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${item.report.passedAssertions} pass / ${item.report.failedAssertions} fail · '
          'Overbilling ${AppFormatters.formatCurrencyMinor(item.report.totalOverbillingMinor, currency: item.report.currency)}',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppPrimaryButton(label: 'View Report', onPressed: onView),
      ],
    );
  }
}

FinancialOutcome _parseOutcome(String raw) {
  return switch (raw) {
    'passed' => FinancialOutcome.passed,
    'failed' => FinancialOutcome.failed,
    _ => FinancialOutcome.inconclusive,
  };
}
