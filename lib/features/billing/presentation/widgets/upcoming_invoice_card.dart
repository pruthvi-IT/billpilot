import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/billing_entities.dart';

class UpcomingInvoiceCard extends StatelessWidget {
  const UpcomingInvoiceCard({
    this.preview,
    this.previewError,
    this.retrievedAt,
    this.localReportedMinor,
    super.key,
  });

  final InvoicePreviewInfo? preview;
  final String? previewError;
  final DateTime? retrievedAt;
  final int? localReportedMinor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ContentCard(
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
                title: 'Upcoming Invoice Estimate',
                subtitle:
                    'Live Stripe upcoming invoice preview (estimate only until billing period finalizes)',
              ),
              const StatusBadge(label: 'Estimate Only', tone: StatusTone.info),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (previewError != null && preview == null)
            Text(
              'Upcoming invoice preview unavailable: $previewError',
              style: textTheme.bodySmall?.copyWith(color: AppColors.warning),
            )
          else if (preview == null)
            Text(
              'No upcoming invoice preview data available.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.secondaryText,
              ),
            )
          else ...[
            Wrap(
              spacing: AppSpacing.xl,
              runSpacing: AppSpacing.md,
              children: [
                _PreviewField(
                  label: 'Billing Period',
                  value:
                      preview!.periodStartDate != null &&
                          preview!.periodEndDate != null
                      ? '${AppFormatters.formatShortDate(preview!.periodStartDate!)} – '
                            '${AppFormatters.formatShortDate(preview!.periodEndDate!)}'
                      : 'Current cycle',
                ),
                _PreviewField(
                  label: 'Subtotal',
                  value: AppFormatters.formatCurrencyMinor(
                    preview!.subtotalMinor,
                    currency: preview!.currency,
                  ),
                ),
                _PreviewField(
                  label: 'Estimated Total',
                  value: AppFormatters.formatCurrencyMinor(
                    preview!.totalMinor,
                    currency: preview!.currency,
                  ),
                ),
                if (retrievedAt != null)
                  _PreviewField(
                    label: 'Retrieved At',
                    value: AppFormatters.formatDateTime(retrievedAt!),
                  ),
              ],
            ),
            if (preview!.lines.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: AppSpacing.sm),
              for (final line in preview!.lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${line.description ?? 'Metered Usage'}'
                          '${line.quantity != null ? ' (qty ${line.quantity})' : ''}',
                          style: textTheme.bodySmall,
                        ),
                      ),
                      Text(
                        AppFormatters.formatCurrencyMinor(
                          line.amountMinor,
                          currency: line.currency,
                        ),
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (localReportedMinor != null &&
                localReportedMinor != preview!.amountDueMinor) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Note: Stripe meter aggregation may process asynchronously, so the upcoming preview may temporarily differ from local reported usage.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.warning,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _PreviewField extends StatelessWidget {
  const _PreviewField({required this.label, required this.value});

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
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
