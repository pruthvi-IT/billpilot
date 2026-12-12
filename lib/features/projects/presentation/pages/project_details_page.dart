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
import '../../domain/entities/project.dart';
import '../cubit/project_details_cubit.dart';
import '../cubit/project_details_state.dart';
import '../widgets/project_form_dialog.dart';
import '../widgets/test_suite_status_badge.dart';

class ProjectDetailsPage extends StatefulWidget {
  const ProjectDetailsPage({required this.projectId, super.key});

  final String projectId;

  @override
  State<ProjectDetailsPage> createState() => _ProjectDetailsPageState();
}

class _ProjectDetailsPageState extends State<ProjectDetailsPage> {
  late final ProjectDetailsCubit _detailsCubit;

  @override
  void initState() {
    super.initState();
    _detailsCubit = getIt<ProjectDetailsCubit>();
    _detailsCubit.loadProject(widget.projectId);
  }

  @override
  void didUpdateWidget(covariant ProjectDetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectId != widget.projectId) {
      _detailsCubit.loadProject(widget.projectId);
    }
  }

  @override
  void dispose() {
    _detailsCubit.close();
    super.dispose();
  }

  Future<void> _openEditDialog(Project project) async {
    final updated = await showProjectFormDialog(
      context,
      existingProject: project,
    );
    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Project "${updated.name}" updated.')),
      );
      await _detailsCubit.loadProject(widget.projectId, isRefresh: true);
    }
  }

  void _navigateToNewTestSuite() {
    context.go(RouteNames.newSimulationForProject(widget.projectId));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _detailsCubit,
      child: BlocBuilder<ProjectDetailsCubit, ProjectDetailsState>(
        builder: (context, state) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go(RouteNames.projects),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Back to Projects'),
                ),
                const SizedBox(height: AppSpacing.sm),
                switch (state) {
                  ProjectDetailsInitial() ||
                  ProjectDetailsLoading() => const SizedBox(
                    height: 300,
                    child: AppLoadingIndicator(
                      message: 'Loading project details...',
                    ),
                  ),
                  ProjectDetailsError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _detailsCubit.loadProject(widget.projectId),
                  ),
                  ProjectDetailsLoaded(
                    :final project,
                    :final testSuites,
                    :final suitesErrorMessage,
                    :final isRefreshing,
                  ) =>
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PageHeader(
                          title: project.name,
                          subtitle:
                              project.description?.trim().isNotEmpty == true
                              ? project.description!
                              : 'No project description provided.',
                          trailing: Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              AppSecondaryButton(
                                label: isRefreshing
                                    ? 'Refreshing...'
                                    : 'Refresh',
                                icon: Icons.refresh,
                                onPressed: isRefreshing
                                    ? null
                                    : () => _detailsCubit.loadProject(
                                        widget.projectId,
                                        isRefresh: true,
                                      ),
                              ),
                              AppSecondaryButton(
                                label: 'Edit Project',
                                icon: Icons.edit_outlined,
                                onPressed: () => _openEditDialog(project),
                              ),
                              AppPrimaryButton(
                                label: 'New Test Suite',
                                icon: Icons.add,
                                onPressed: _navigateToNewTestSuite,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ContentCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SectionHeader(
                                title: 'Project Metadata',
                                subtitle:
                                    'Persisted workspace configuration in Supabase',
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Wrap(
                                spacing: AppSpacing.xl,
                                runSpacing: AppSpacing.md,
                                children: [
                                  _MetadataItem(
                                    label: 'Project ID',
                                    value: project.id,
                                  ),
                                  _MetadataItem(
                                    label: 'Created At',
                                    value: AppFormatters.formatDateTime(
                                      project.createdAt,
                                    ),
                                  ),
                                  _MetadataItem(
                                    label: 'Last Updated',
                                    value: AppFormatters.formatDateTime(
                                      project.updatedAt,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ContentCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: SectionHeader(
                                      title: 'Associated Test Suites',
                                      subtitle:
                                          'Billing policy and Stripe configuration suites under this project',
                                    ),
                                  ),
                                  Text(
                                    '${testSuites.length} total',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: AppColors.secondaryText,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              if (suitesErrorMessage != null)
                                AppErrorState(
                                  message: suitesErrorMessage,
                                  onRetry: () => _detailsCubit.loadProject(
                                    widget.projectId,
                                    isRefresh: true,
                                  ),
                                )
                              else if (testSuites.isEmpty)
                                AppEmptyState(
                                  icon: Icons.science_outlined,
                                  title: 'No test suites yet',
                                  description:
                                      'Test suite creation and Gemini policy extraction will be available in the next development step.',
                                  action: AppPrimaryButton(
                                    label: 'New Test Suite',
                                    icon: Icons.add,
                                    onPressed: _navigateToNewTestSuite,
                                  ),
                                )
                              else
                                Column(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < testSuites.length;
                                      i++
                                    ) ...[
                                      if (i > 0)
                                        const Divider(height: AppSpacing.lg),
                                      _TestSuiteRow(
                                        suite: testSuites[i],
                                        onOpen: () => context.go(
                                          RouteNames.simulationDetails(
                                            testSuites[i].id,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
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

class _MetadataItem extends StatelessWidget {
  const _MetadataItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.primaryText,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TestSuiteRow extends StatelessWidget {
  const _TestSuiteRow({required this.suite, required this.onOpen});

  final ProjectTestSuite suite;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                suite.name,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  Text(
                    'Created: ${AppFormatters.formatDateTime(suite.createdAt)}',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  Text(
                    'Updated: ${AppFormatters.formatDateTime(suite.updatedAt)}',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  if (suite.approvedAt != null)
                    Text(
                      'Approved: ${AppFormatters.formatDateTime(suite.approvedAt!)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        TestSuiteStatusBadge(status: suite.status),
        const SizedBox(width: AppSpacing.sm),
        OutlinedButton(onPressed: onOpen, child: const Text('Open')),
      ],
    );
  }
}
