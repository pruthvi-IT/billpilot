import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../domain/entities/project.dart';
import '../cubit/project_form_cubit.dart';
import '../cubit/project_form_state.dart';

Future<Project?> showProjectFormDialog(
  BuildContext context, {
  Project? existingProject,
}) {
  return showDialog<Project>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => BlocProvider(
      create: (_) => getIt<ProjectFormCubit>(),
      child: _ProjectFormDialog(existingProject: existingProject),
    ),
  );
}

class _ProjectFormDialog extends StatefulWidget {
  const _ProjectFormDialog({this.existingProject});

  final Project? existingProject;

  @override
  State<_ProjectFormDialog> createState() => _ProjectFormDialogState();
}

class _ProjectFormDialogState extends State<_ProjectFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;

  bool get _isEditing => widget.existingProject != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingProject?.name ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.existingProject?.description ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final cubit = context.read<ProjectFormCubit>();
    if (_isEditing) {
      cubit.submitUpdate(
        projectId: widget.existingProject!.id,
        name: _nameController.text,
        description: _descriptionController.text,
      );
    } else {
      cubit.submitCreate(
        name: _nameController.text,
        description: _descriptionController.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProjectFormCubit, ProjectFormState>(
      listener: (context, state) {
        if (state is ProjectFormSuccess) {
          Navigator.of(context).pop(state.project);
        }
      },
      builder: (context, state) {
        final isSubmitting = state is ProjectFormSubmitting;

        return AlertDialog(
          title: Text(_isEditing ? 'Edit Project' : 'Create Project'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, minWidth: 320),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isEditing
                        ? 'Update project details for your billing validation workspace.'
                        : 'Create a project to organize billing policies, Stripe simulations, and verification reports.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (state is ProjectFormFailure) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.errorBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        state.message,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: AppColors.error),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppTextField(
                    label: 'Project Name',
                    hintText: 'e.g. CloudDesk SaaS',
                    controller: _nameController,
                    enabled: !isSubmitting,
                    validator: (value) {
                      final trimmed = value?.trim() ?? '';
                      if (trimmed.isEmpty) {
                        return 'Project name is required.';
                      }
                      if (trimmed.length > 150) {
                        return 'Project name must be 150 characters or fewer.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'Description (Optional)',
                    hintText:
                        'Subscription billing validation before production release',
                    controller: _descriptionController,
                    enabled: !isSubmitting,
                    maxLines: 3,
                    validator: (value) {
                      if ((value?.trim().length ?? 0) > 2000) {
                        return 'Description must be 2000 characters or fewer.';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            AppSecondaryButton(
              label: 'Cancel',
              onPressed: isSubmitting
                  ? null
                  : () => Navigator.of(context).pop(),
            ),
            AppPrimaryButton(
              label: _isEditing ? 'Save Changes' : 'Create Project',
              isLoading: isSubmitting,
              onPressed: isSubmitting ? null : _submit,
            ),
          ],
        );
      },
    );
  }
}
