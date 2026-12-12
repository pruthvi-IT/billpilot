import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/financial_report.dart';

class AssertionResultsTable extends StatelessWidget {
  const AssertionResultsTable({
    required this.results,
    required this.selectedResultId,
    required this.onInspectEvidence,
    super.key,
  });

  final List<VerificationResultItem> results;
  final String? selectedResultId;
  final ValueChanged<VerificationResultItem> onInspectEvidence;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final palette = context.palette;
    final isMobile = ResponsiveBreakpoints.of(context) == ScreenSize.mobile;

    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Deterministic Financial Verification Results',
            subtitle:
                'Exact integer minor-unit comparisons between approved expected rules and Stripe sandbox invoices',
          ),
          const SizedBox(height: AppSpacing.md),
          if (isMobile)
            Column(
              children: [
                for (var i = 0; i < results.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.lg),
                  _MobileAssertionCard(
                    item: results[i],
                    onInspectEvidence: () => onInspectEvidence(results[i]),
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
                    0: FlexColumnWidth(2.0),
                    1: FlexColumnWidth(1.2),
                    2: FlexColumnWidth(1.2),
                    3: FlexColumnWidth(1.3),
                    4: FlexColumnWidth(1.8),
                    5: FlexColumnWidth(1.0),
                    6: FlexColumnWidth(1.3),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: palette.border),
                        ),
                      ),
                      children: [
                        _headerCell(context, 'Assertion'),
                        _headerCell(context, 'Expected'),
                        _headerCell(context, 'Actual'),
                        _headerCell(context, 'Difference'),
                        _headerCell(context, 'Expected vs Actual'),
                        _headerCell(context, 'Result'),
                        _headerCell(context, 'Evidence'),
                      ],
                    ),
                    for (final item in results)
                      TableRow(
                        decoration: BoxDecoration(
                          color: item.id == selectedResultId
                              ? palette.infoBg.withValues(alpha: 0.35)
                              : null,
                          border: Border(
                            bottom: BorderSide(color: palette.border),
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
                                  item.assertionKey,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.primaryText,
                                  ),
                                ),
                                if (item.explanation != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    item.explanation!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: palette.secondaryText,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              _fmtAmount(
                                item.expectedAmountMinor,
                                item.currency,
                              ),
                              style: AppTypography.tabular(
                                (textTheme.bodySmall ?? const TextStyle())
                                    .copyWith(color: palette.primaryText),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              _fmtAmount(item.actualAmountMinor, item.currency),
                              style: AppTypography.tabular(
                                (textTheme.bodySmall ?? const TextStyle())
                                    .copyWith(
                                      color: palette.primaryText,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              _fmtDiff(
                                item.differenceAmountMinor,
                                item.currency,
                              ),
                              style: AppTypography.tabular(
                                (textTheme.bodySmall ?? const TextStyle())
                                    .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: _diffColor(
                                        item.differenceAmountMinor,
                                      ),
                                    ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: _ComparisonBars(
                              expectedMinor: item.expectedAmountMinor,
                              actualMinor: item.actualAmountMinor,
                              status: item.status,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: _resultBadge(item.status),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: OutlinedButton(
                              onPressed: () => onInspectEvidence(item),
                              child: const Text('Inspect'),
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

class _MobileAssertionCard extends StatelessWidget {
  const _MobileAssertionCard({
    required this.item,
    required this.onInspectEvidence,
  });

  final VerificationResultItem item;
  final VoidCallback onInspectEvidence;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.assertionKey,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _resultBadge(item.status),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Expected: ${_fmtAmount(item.expectedAmountMinor, item.currency)} · '
          'Actual: ${_fmtAmount(item.actualAmountMinor, item.currency)} · '
          'Diff: ${_fmtDiff(item.differenceAmountMinor, item.currency)}',
          style: textTheme.bodySmall?.copyWith(color: AppColors.primaryText),
        ),
        const SizedBox(height: AppSpacing.xs),
        _ComparisonBars(
          expectedMinor: item.expectedAmountMinor,
          actualMinor: item.actualAmountMinor,
          status: item.status,
        ),
        if (item.explanation != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            item.explanation!,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: onInspectEvidence,
          child: const Text('Inspect Evidence'),
        ),
      ],
    );
  }
}

class _ComparisonBars extends StatelessWidget {
  const _ComparisonBars({
    required this.expectedMinor,
    required this.actualMinor,
    required this.status,
  });

  final int? expectedMinor;
  final int? actualMinor;
  final String status;

  @override
  Widget build(BuildContext context) {
    if (expectedMinor == null || actualMinor == null) {
      return Text(
        'Evidence missing',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: AppColors.warning),
      );
    }
    final maxVal = math.max(expectedMinor!, actualMinor!);
    final expectedRatio = maxVal == 0 ? 0.0 : expectedMinor! / maxVal;
    final actualRatio = maxVal == 0 ? 0.0 : actualMinor! / maxVal;
    final actualColor = status == 'pass' ? AppColors.success : AppColors.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _BarLine(
          label: 'Exp',
          ratio: expectedRatio,
          color: AppColors.secondaryText,
        ),
        const SizedBox(height: 4),
        _BarLine(label: 'Act', ratio: actualRatio, color: actualColor),
      ],
    );
  }
}

class _BarLine extends StatelessWidget {
  const _BarLine({
    required this.label,
    required this.ratio,
    required this.color,
  });

  final String label;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 26,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 11,
              color: AppColors.secondaryText,
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: AppColors.neutralBg,
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String _fmtAmount(int? minor, String currency) {
  if (minor == null) return 'Missing';
  return AppFormatters.formatCurrencyMinor(minor, currency: currency);
}

String _fmtDiff(int? minor, String currency) {
  if (minor == null) return '—';
  if (minor > 0) {
    return '+${AppFormatters.formatCurrencyMinor(minor, currency: currency)} (Overbilling)';
  }
  if (minor < 0) {
    return '-${AppFormatters.formatCurrencyMinor(minor.abs(), currency: currency)} (Underbilling)';
  }
  return AppFormatters.formatCurrencyMinor(0, currency: currency);
}

Color _diffColor(int? minor) {
  if (minor == null) return AppColors.warning;
  if (minor > 0) return AppColors.error;
  if (minor < 0) return AppColors.warning;
  return AppColors.success;
}

Widget _resultBadge(String status) {
  return switch (status) {
    'pass' => const StatusBadge(label: 'PASS', tone: StatusTone.success),
    'fail' => const StatusBadge(label: 'FAIL', tone: StatusTone.error),
    'error' => const StatusBadge(label: 'ERROR', tone: StatusTone.warning),
    'skipped' => const StatusBadge(label: 'SKIPPED', tone: StatusTone.neutral),
    _ => StatusBadge(label: status.toUpperCase(), tone: StatusTone.neutral),
  };
}
