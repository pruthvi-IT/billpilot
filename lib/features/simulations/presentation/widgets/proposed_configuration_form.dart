import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../domain/entities/billing_configuration.dart';

class ProposedConfigurationForm extends StatefulWidget {
  const ProposedConfigurationForm({
    required this.initialConfig,
    required this.isEditable,
    required this.isSaving,
    required this.onChanged,
    required this.onBack,
    required this.onSaveDraft,
    required this.onContinue,
    super.key,
  });

  final BillingConfiguration initialConfig;
  final bool isEditable;
  final bool isSaving;
  final ValueChanged<BillingConfiguration> onChanged;
  final VoidCallback onBack;
  final VoidCallback onSaveDraft;
  final VoidCallback onContinue;

  @override
  State<ProposedConfigurationForm> createState() =>
      _ProposedConfigurationFormState();
}

class _ProposedConfigurationFormState extends State<ProposedConfigurationForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _priceController;
  late final TextEditingController _trialDaysController;
  late final TextEditingController _discountPercentController;
  late bool _discountEnabled;
  late int _discountDurationMonths;

  @override
  void initState() {
    super.initState();
    _priceController = TextEditingController(
      text: AppFormatters.formatMinorUnitsInput(
        widget.initialConfig.recurringPriceMinor,
      ),
    );
    _trialDaysController = TextEditingController(
      text: '${widget.initialConfig.trialDays}',
    );
    _discountEnabled = widget.initialConfig.discountEnabled;
    _discountPercentController = TextEditingController(
      text: '${widget.initialConfig.discountPercent}',
    );
    _discountDurationMonths = widget.initialConfig.discountDurationMonths;
  }

  @override
  void dispose() {
    _priceController.dispose();
    _trialDaysController.dispose();
    _discountPercentController.dispose();
    super.dispose();
  }

  void _emitConfig() {
    final priceMinor =
        AppFormatters.parseCurrencyToMinorUnits(_priceController.text) ??
        widget.initialConfig.recurringPriceMinor;
    final trialDays =
        int.tryParse(_trialDaysController.text.trim()) ??
        widget.initialConfig.trialDays;
    final discountPercent = _discountEnabled
        ? (int.tryParse(_discountPercentController.text.trim()) ?? 0)
        : 0;
    final discountDuration = _discountEnabled ? 1 : 0;

    widget.onChanged(
      BillingConfiguration(
        currency: 'USD',
        recurringPriceMinor: priceMinor,
        billingInterval: 'month',
        trialDays: trialDays,
        discountEnabled: _discountEnabled,
        discountPercent: discountPercent,
        discountDurationMonths: discountDuration,
        taxEnabled: false,
        quantity: 1,
      ),
    );
  }

  void _loadCloudDeskExample() {
    setState(() {
      _priceController.text = '29.00';
      _trialDaysController.text = '14';
      _discountEnabled = false;
      _discountPercentController.text = '0';
      _discountDurationMonths = 0;
    });
    _emitConfig();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
                  title: 'Stage 2 — Proposed Stripe Configuration',
                  subtitle:
                      'Configure the proposed Stripe subscription settings independently. Differences from your billing policy are intentionally preserved for verification.',
                ),
                if (widget.isEditable)
                  AppSecondaryButton(
                    label: 'Load CloudDesk Config',
                    icon: Icons.tune_outlined,
                    onPressed: widget.isSaving ? null : _loadCloudDeskExample,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.md,
              children: [
                SizedBox(
                  width: 240,
                  child: _LockedOptionField(
                    label: 'Currency',
                    value: 'USD (United States Dollar)',
                    helper: 'MVP supports USD only',
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: AppTextField(
                    label: 'Monthly Subscription Price (USD)',
                    hintText: '29.00',
                    controller: _priceController,
                    enabled: widget.isEditable && !widget.isSaving,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => _emitConfig(),
                    validator: (value) {
                      final minor = AppFormatters.parseCurrencyToMinorUnits(
                        value ?? '',
                      );
                      if (minor == null || minor <= 0) {
                        return 'Enter a valid positive USD amount (e.g. 29.00).';
                      }
                      return null;
                    },
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: _LockedOptionField(
                    label: 'Billing Interval',
                    value: 'month (Monthly)',
                    helper: 'Annual/custom intervals unavailable in MVP',
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: AppTextField(
                    label: 'Free Trial Duration (Days)',
                    hintText: '14',
                    controller: _trialDaysController,
                    enabled: widget.isEditable && !widget.isSaving,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _emitConfig(),
                    validator: (value) {
                      final days = int.tryParse(value?.trim() ?? '');
                      if (days == null || days < 0 || days > 365) {
                        return 'Enter trial days between 0 and 365.';
                      }
                      return null;
                    },
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: _LockedOptionField(
                    label: 'Quantity',
                    value: '1 unit per subscription',
                    helper: 'Multi-seat quantity unavailable in MVP',
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: _LockedOptionField(
                    label: 'Taxes',
                    value: 'Disabled (false)',
                    helper: 'Stripe Tax calculation unavailable in MVP',
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: AppSpacing.md),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Enable First-Paid-Period Promotional Discount',
                style: textTheme.titleMedium,
              ),
              subtitle: Text(
                'When disabled, the first paid invoice is billed at full recurring price.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
              value: _discountEnabled,
              onChanged: (!widget.isEditable || widget.isSaving)
                  ? null
                  : (enabled) {
                      setState(() {
                        _discountEnabled = enabled;
                        if (enabled) {
                          if ((int.tryParse(_discountPercentController.text) ??
                                  0) <=
                              0) {
                            _discountPercentController.text = '20';
                          }
                          _discountDurationMonths = 1;
                        } else {
                          _discountPercentController.text = '0';
                          _discountDurationMonths = 0;
                        }
                      });
                      _emitConfig();
                    },
            ),
            if (_discountEnabled) ...[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.md,
                children: [
                  SizedBox(
                    width: 240,
                    child: AppTextField(
                      label: 'Discount Percentage (1–100%)',
                      hintText: '20',
                      controller: _discountPercentController,
                      enabled: widget.isEditable && !widget.isSaving,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _emitConfig(),
                      validator: (value) {
                        if (!_discountEnabled) return null;
                        final pct = int.tryParse(value?.trim() ?? '');
                        if (pct == null || pct < 1 || pct > 100) {
                          return 'Enter a percentage from 1 to 100.';
                        }
                        return null;
                      },
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: _LockedOptionField(
                      label: 'Discount Duration',
                      value: '$_discountDurationMonths paid month',
                      helper: 'Supports 1 paid billing period',
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                AppSecondaryButton(
                  label: 'Back to Policy',
                  icon: Icons.arrow_back,
                  onPressed: widget.isSaving ? null : widget.onBack,
                ),
                Wrap(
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
                                if (_formKey.currentState?.validate() ??
                                    false) {
                                  _emitConfig();
                                  widget.onSaveDraft();
                                }
                              },
                      ),
                    AppPrimaryButton(
                      label: 'Continue to AI Analysis',
                      icon: Icons.arrow_forward,
                      onPressed: widget.isSaving
                          ? null
                          : () {
                              if (!widget.isEditable) {
                                widget.onContinue();
                                return;
                              }
                              if (_formKey.currentState?.validate() ?? false) {
                                _emitConfig();
                                widget.onContinue();
                              }
                            },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LockedOptionField extends StatelessWidget {
  const _LockedOptionField({
    required this.label,
    required this.value,
    required this.helper,
  });

  final String label;
  final String value;
  final String helper;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: AppColors.neutralBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            value,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.primaryText,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          helper,
          style: textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
      ],
    );
  }
}
