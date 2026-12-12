import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../projects/domain/entities/project.dart';

class BillingPolicyEditor extends StatefulWidget {
  const BillingPolicyEditor({
    required this.projects,
    required this.selectedProjectId,
    required this.initialName,
    required this.initialPolicy,
    required this.isEditable,
    required this.isSaving,
    required this.hasSavedSuite,
    required this.onChanged,
    required this.onSaveDraft,
    required this.onContinue,
    super.key,
  });

  final List<Project> projects;
  final String? selectedProjectId;
  final String initialName;
  final String initialPolicy;
  final bool isEditable;
  final bool isSaving;
  final bool hasSavedSuite;
  final void Function({String? projectId, String? name, String? billingPolicy})
  onChanged;
  final VoidCallback onSaveDraft;
  final VoidCallback onContinue;

  static const String exampleName = 'CloudDesk Subscription Lifecycle';
  static const String examplePolicy =
      'Customers receive a 14-day free trial. The monthly subscription costs \$29. '
      'The first paid month receives a 20% discount. All subsequent renewals cost \$29. '
      'No taxes apply.';

  @override
  State<BillingPolicyEditor> createState() => _BillingPolicyEditorState();
}

class _BillingPolicyEditorState extends State<BillingPolicyEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _policyController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _policyController = TextEditingController(text: widget.initialPolicy);
  }

  @override
  void didUpdateWidget(covariant BillingPolicyEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialName != oldWidget.initialName &&
        widget.initialName != _nameController.text) {
      _nameController.text = widget.initialName;
    }
    if (widget.initialPolicy != oldWidget.initialPolicy &&
        widget.initialPolicy != _policyController.text) {
      _policyController.text = widget.initialPolicy;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _policyController.dispose();
    super.dispose();
  }

  void _loadExample() {
    _nameController.text = BillingPolicyEditor.exampleName;
    _policyController.text = BillingPolicyEditor.examplePolicy;
    widget.onChanged(
      name: BillingPolicyEditor.exampleName,
      billingPolicy: BillingPolicyEditor.examplePolicy,
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final charCount = _policyController.text.length;

    return ContentCard(
      child: Form(
        key: _formKey,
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
                  title: 'Stage 1 — Intended Billing Policy',
                  subtitle:
                      'Describe the expected business billing rules in plain language. This stays independent from your proposed Stripe configuration.',
                ),
                if (widget.isEditable)
                  AppSecondaryButton(
                    label: 'Load Example',
                    icon: Icons.auto_fix_high_outlined,
                    onPressed: widget.isSaving ? null : _loadExample,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Project', style: textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue:
                  widget.projects.any((p) => p.id == widget.selectedProjectId)
                  ? widget.selectedProjectId
                  : null,
              decoration: const InputDecoration(
                hintText: 'Select a billing validation project',
              ),
              items: widget.projects
                  .map(
                    (p) => DropdownMenuItem<String>(
                      value: p.id,
                      child: Text(p.name),
                    ),
                  )
                  .toList(growable: false),
              onChanged:
                  (!widget.isEditable ||
                      widget.hasSavedSuite ||
                      widget.isSaving)
                  ? null
                  : (value) => widget.onChanged(projectId: value),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please select a project.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Test Suite Name',
              hintText: 'e.g. CloudDesk Subscription Lifecycle',
              controller: _nameController,
              enabled: widget.isEditable && !widget.isSaving,
              onChanged: (v) => widget.onChanged(name: v),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return 'Test suite name is required.';
                }
                if (trimmed.length > 150) {
                  return 'Test suite name must be 150 characters or fewer.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Natural-Language Billing Policy',
              hintText:
                  'e.g. Customers receive a 14-day free trial. The monthly subscription costs \$29...',
              controller: _policyController,
              enabled: widget.isEditable && !widget.isSaving,
              maxLines: 6,
              onChanged: (v) {
                widget.onChanged(billingPolicy: v);
                setState(() {});
              },
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return 'Billing policy is required.';
                }
                if (trimmed.length > 10000) {
                  return 'Billing policy must be 10,000 characters or fewer.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Tip: Specify trial days, price, currency, first-month discounts, renewal price, quantity, and tax behavior.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  '$charCount / 10,000 chars',
                  style: textTheme.bodySmall?.copyWith(
                    color: charCount > 10000
                        ? AppColors.error
                        : AppColors.secondaryText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (widget.isEditable)
                  AppSecondaryButton(
                    label: widget.isSaving ? 'Saving...' : 'Save Draft',
                    icon: Icons.save_outlined,
                    onPressed: widget.isSaving
                        ? null
                        : () {
                            if (_formKey.currentState?.validate() ?? false) {
                              widget.onSaveDraft();
                            }
                          },
                  ),
                AppPrimaryButton(
                  label: 'Continue to Proposed Configuration',
                  icon: Icons.arrow_forward,
                  onPressed: widget.isSaving
                      ? null
                      : () {
                          if (!widget.isEditable ||
                              (_formKey.currentState?.validate() ?? false)) {
                            widget.onContinue();
                          }
                        },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
