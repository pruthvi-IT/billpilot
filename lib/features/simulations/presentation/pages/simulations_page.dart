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
import '../../../projects/presentation/widgets/test_suite_status_badge.dart';
import '../../domain/entities/test_suite.dart';
import '../cubit/simulations_cubit.dart';
import '../cubit/simulations_state.dart';

class SimulationsPage extends StatefulWidget {
  const SimulationsPage({super.key});

  @override
  State<SimulationsPage> createState() => _SimulationsPageState();
}

class _SimulationsPageState extends State<SimulationsPage> {
  late final SimulationsCubit _cubit;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cubit = getIt<SimulationsCubit>();
    if (_cubit.state is SimulationsInitial) {
      _cubit.loadSimulations();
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
      child: BlocConsumer<SimulationsCubit, SimulationsState>(
        listener: (context, state) {
          if (state is SimulationsLoaded && state.refreshErrorMessage != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.refreshErrorMessage!)));
          }
        },
        builder: (context, state) {
          final isRefreshing = state is SimulationsRefreshing;

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeader(
                  title: 'Simulations & Test Suites',
                  subtitle:
                      'Create billing policies, analyze rules with Gemini, and approve test suites for Stripe simulation.',
                  trailing: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      AppSecondaryButton(
                        label: isRefreshing ? 'Refreshing...' : 'Refresh',
                        icon: Icons.refresh,
                        onPressed: isRefreshing ? null : () => _cubit.refresh(),
                      ),
                      AppPrimaryButton(
                        label: 'New Simulation',
                        icon: Icons.add,
                        onPressed: () => context.go(RouteNames.newSimulation),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                switch (state) {
                  SimulationsInitial() ||
                  SimulationsLoading() => const SizedBox(
                    height: 300,
                    child: AppLoadingIndicator(
                      message: 'Loading test suites...',
                    ),
                  ),
                  SimulationsError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _cubit.loadSimulations(),
                  ),
                  SimulationsEmpty(:final projects) => ContentCard(
                    child: AppEmptyState(
                      icon: Icons.science_outlined,
                      title: projects.isEmpty
                          ? 'Create a project first'
                          : 'No test suites yet',
                      description: projects.isEmpty
                          ? 'Create a billing validation project before adding your first test suite.'
                          : 'Create your first billing test suite to extract rules with Gemini and generate scenarios.',
                      action: AppPrimaryButton(
                        label: projects.isEmpty
                            ? 'Go to Projects'
                            : 'New Simulation',
                        icon: Icons.add,
                        onPressed: () => context.go(
                          projects.isEmpty
                              ? RouteNames.projects
                              : RouteNames.newSimulation,
                        ),
                      ),
                    ),
                  ),
                  SimulationsRefreshing(:final previous) => _SimulationsContent(
                    loaded: previous,
                    searchController: _searchController,
                    onSearchChanged: _cubit.setSearchQuery,
                    onProjectChanged: _cubit.setProjectFilter,
                    onStatusChanged: _cubit.setStatusFilter,
                    onOpenSuite: (id) =>
                        context.go(RouteNames.simulationDetails(id)),
                  ),
                  SimulationsLoaded() => _SimulationsContent(
                    loaded: state,
                    searchController: _searchController,
                    onSearchChanged: _cubit.setSearchQuery,
                    onProjectChanged: _cubit.setProjectFilter,
                    onStatusChanged: _cubit.setStatusFilter,
                    onOpenSuite: (id) =>
                        context.go(RouteNames.simulationDetails(id)),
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

class _SimulationsContent extends StatelessWidget {
  const _SimulationsContent({
    required this.loaded,
    required this.searchController,
    required this.onSearchChanged,
    required this.onProjectChanged,
    required this.onStatusChanged,
    required this.onOpenSuite,
  });

  final SimulationsLoaded loaded;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onProjectChanged;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<String> onOpenSuite;

  static const List<String> _statuses = [
    'draft',
    'analyzing',
    'needs_clarification',
    'ready_for_review',
    'approved',
    'failed',
  ];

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
                width: 280,
                child: AppTextField(
                  label: 'Search',
                  hintText: 'Filter by suite or project name...',
                  controller: searchController,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  onChanged: onSearchChanged,
                ),
              ),
              SizedBox(
                width: 220,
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
                width: 210,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Workflow Status', style: textTheme.labelLarge),
                    const SizedBox(height: AppSpacing.sm),
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: loaded.selectedStatus,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All Statuses'),
                        ),
                        for (final status in _statuses)
                          DropdownMenuItem<String?>(
                            value: status,
                            child: Text(status),
                          ),
                      ],
                      onChanged: onStatusChanged,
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
                title: 'No matching test suites',
                description:
                    'Try clearing your search or status/project filters.',
              ),
            )
          else if (isMobile)
            Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.lg),
                  _MobileSuiteCard(
                    item: items[i],
                    onOpen: () => onOpenSuite(items[i].suite.id),
                  ),
                ],
              ],
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 780),
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2.2),
                    1: FlexColumnWidth(1.5),
                    2: FlexColumnWidth(1.4),
                    3: FlexColumnWidth(1.4),
                    4: FlexColumnWidth(1.2),
                    5: FlexColumnWidth(1.1),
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
                        _headerCell(context, 'Test Suite Name'),
                        _headerCell(context, 'Project'),
                        _headerCell(context, 'Workflow Status'),
                        _headerCell(context, 'Approval'),
                        _headerCell(context, 'Updated'),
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
                          InkWell(
                            onTap: () => onOpenSuite(item.suite.id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.md,
                                horizontal: AppSpacing.xs,
                              ),
                              child: Text(
                                item.suite.name,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              item.projectName,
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
                            child: TestSuiteStatusBadge(
                              status: item.suite.status,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              item.suite.approvedAt != null
                                  ? 'Approved ${AppFormatters.formatShortDate(item.suite.approvedAt!)}'
                                  : 'Pending Approval',
                              style: textTheme.bodySmall?.copyWith(
                                color: item.suite.approvedAt != null
                                    ? AppColors.success
                                    : AppColors.secondaryText,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatShortDate(
                                item.suite.updatedAt,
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
                            child: OutlinedButton(
                              onPressed: () => onOpenSuite(item.suite.id),
                              child: Text(
                                item.suite.isApproved ? 'View' : 'Continue',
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

class _MobileSuiteCard extends StatelessWidget {
  const _MobileSuiteCard({required this.item, required this.onOpen});

  final TestSuiteListItem item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.suite.name,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          item.projectName,
          style: textTheme.bodySmall?.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.sm),
        TestSuiteStatusBadge(status: item.suite.status),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Updated ${AppFormatters.formatShortDate(item.suite.updatedAt)}',
          style: textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppPrimaryButton(
          label: item.suite.isApproved ? 'View Suite' : 'Continue Workflow',
          onPressed: onOpen,
        ),
      ],
    );
  }
}
