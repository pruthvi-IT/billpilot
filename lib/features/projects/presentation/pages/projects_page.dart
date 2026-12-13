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
import '../../domain/entities/project.dart';
import '../cubit/projects_cubit.dart';
import '../cubit/projects_state.dart';
import '../widgets/project_form_dialog.dart';

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key});

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  late final ProjectsCubit _projectsCubit;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _projectsCubit = getIt<ProjectsCubit>();
    if (_projectsCubit.state is ProjectsInitial) {
      _projectsCubit.loadProjects();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _projectsCubit.close();
    super.dispose();
  }

  Future<void> _openCreateDialog() async {
    final created = await showProjectFormDialog(context);
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Project "${created.name}" created.')),
      );
      context.go(RouteNames.projectDetails(created.id));
    }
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
      await _projectsCubit.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _projectsCubit,
      child: BlocConsumer<ProjectsCubit, ProjectsState>(
        listener: (context, state) {
          if (state is ProjectsLoaded && state.refreshErrorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Refresh failed: ${state.refreshErrorMessage}'),
              ),
            );
          }
        },
        builder: (context, state) {
          final isRefreshing = state is ProjectsRefreshing;

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeader(
                  title: 'Projects',
                  subtitle:
                      'Manage billing validation workspaces and inspect their test suites.',
                  trailing: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      AppSecondaryButton(
                        label: isRefreshing ? 'Refreshing...' : 'Refresh',
                        icon: Icons.refresh,
                        onPressed: isRefreshing
                            ? null
                            : () => _projectsCubit.refresh(),
                      ),
                      AppPrimaryButton(
                        label: 'New Project',
                        icon: Icons.add,
                        onPressed: _openCreateDialog,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                switch (state) {
                  ProjectsInitial() || ProjectsLoading() => const SizedBox(
                    height: 300,
                    child: AppLoadingIndicator(message: 'Loading projects...'),
                  ),
                  ProjectsError(:final message) => AppErrorState(
                    message: message,
                    onRetry: () => _projectsCubit.loadProjects(),
                  ),
                  ProjectsEmpty() => ContentCard(
                    child: AppEmptyState(
                      icon: Icons.folder_open_outlined,
                      title: 'No projects yet',
                      description:
                          'Create your first billing validation project to start organizing policies and test suites.',
                      action: AppPrimaryButton(
                        label: 'Create First Project',
                        icon: Icons.add,
                        onPressed: _openCreateDialog,
                      ),
                    ),
                  ),
                  ProjectsRefreshing(:final previousPage, :final searchQuery) =>
                    _ProjectsContent(
                      page: previousPage,
                      filteredProjects: previousPage.items,
                      searchQuery: searchQuery,
                      searchController: _searchController,
                      onSearchChanged: _projectsCubit.updateSearchQuery,
                      onEditProject: _openEditDialog,
                      onOpenProject: (p) =>
                          context.go(RouteNames.projectDetails(p.id)),
                      onNextPage: _projectsCubit.nextPage,
                      onPreviousPage: _projectsCubit.previousPage,
                    ),
                  ProjectsLoaded(:final page, :final searchQuery) =>
                    _ProjectsContent(
                      page: page,
                      filteredProjects: state.filteredProjects,
                      searchQuery: searchQuery,
                      searchController: _searchController,
                      onSearchChanged: _projectsCubit.updateSearchQuery,
                      onEditProject: _openEditDialog,
                      onOpenProject: (p) =>
                          context.go(RouteNames.projectDetails(p.id)),
                      onNextPage: _projectsCubit.nextPage,
                      onPreviousPage: _projectsCubit.previousPage,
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

class _ProjectsContent extends StatelessWidget {
  const _ProjectsContent({
    required this.page,
    required this.filteredProjects,
    required this.searchQuery,
    required this.searchController,
    required this.onSearchChanged,
    required this.onEditProject,
    required this.onOpenProject,
    required this.onNextPage,
    required this.onPreviousPage,
  });

  final PaginatedProjects page;
  final List<Project> filteredProjects;
  final String searchQuery;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<Project> onEditProject;
  final ValueChanged<Project> onOpenProject;
  final VoidCallback onNextPage;
  final VoidCallback onPreviousPage;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isMobile = ResponsiveBreakpoints.of(context) == ScreenSize.mobile;
    final start = page.total == 0 ? 0 : page.offset + 1;
    final end = page.offset + page.items.length;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AppTextField(
              label: 'Search Projects',
              hintText: 'Filter by project name or description...',
              controller: searchController,
              prefixIcon: const Icon(Icons.search, size: 18),
              onChanged: onSearchChanged,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (filteredProjects.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: AppEmptyState(
                icon: Icons.search_off_outlined,
                title: 'No matching projects',
                description: 'Try clearing or adjusting your search query.',
              ),
            )
          else if (isMobile)
            Column(
              children: [
                for (var i = 0; i < filteredProjects.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.lg),
                  _MobileProjectCard(
                    project: filteredProjects[i],
                    onEdit: () => onEditProject(filteredProjects[i]),
                    onOpen: () => onOpenProject(filteredProjects[i]),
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
                    0: FlexColumnWidth(2.0),
                    1: FlexColumnWidth(2.6),
                    2: FlexColumnWidth(1.3),
                    3: FlexColumnWidth(1.3),
                    4: FlexColumnWidth(1.5),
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
                        _headerCell(context, 'Project Name'),
                        _headerCell(context, 'Description'),
                        _headerCell(context, 'Created'),
                        _headerCell(context, 'Updated'),
                        _headerCell(context, 'Actions'),
                      ],
                    ),
                    for (final project in filteredProjects)
                      TableRow(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        children: [
                          InkWell(
                            onTap: () => onOpenProject(project),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.md,
                                horizontal: AppSpacing.xs,
                              ),
                              child: Text(
                                project.name,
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
                              project.description?.trim().isNotEmpty == true
                                  ? project.description!
                                  : 'No description',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: project.description != null
                                    ? AppColors.primaryText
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
                              AppFormatters.formatShortDate(project.createdAt),
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatShortDate(project.updatedAt),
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
                            child: Wrap(
                              spacing: AppSpacing.xs,
                              children: [
                                TextButton(
                                  onPressed: () => onEditProject(project),
                                  child: const Text('Edit'),
                                ),
                                OutlinedButton(
                                  onPressed: () => onOpenProject(project),
                                  child: const Text('Open'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              Text(
                'Showing $start–$end of ${page.total} projects',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppSecondaryButton(
                    label: 'Previous',
                    onPressed: page.hasPreviousPage ? onPreviousPage : null,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppSecondaryButton(
                    label: 'Next',
                    onPressed: page.hasNextPage ? onNextPage : null,
                  ),
                ],
              ),
            ],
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

class _MobileProjectCard extends StatelessWidget {
  const _MobileProjectCard({
    required this.project,
    required this.onEdit,
    required this.onOpen,
  });

  final Project project;
  final VoidCallback onEdit;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          project.name,
          style: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
        if (project.description?.trim().isNotEmpty == true) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            project.description!,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Created ${AppFormatters.formatShortDate(project.createdAt)} · '
          'Updated ${AppFormatters.formatShortDate(project.updatedAt)}',
          style: textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            AppSecondaryButton(label: 'Edit', onPressed: onEdit),
            const SizedBox(width: AppSpacing.sm),
            AppPrimaryButton(label: 'Open', onPressed: onOpen),
          ],
        ),
      ],
    );
  }
}
