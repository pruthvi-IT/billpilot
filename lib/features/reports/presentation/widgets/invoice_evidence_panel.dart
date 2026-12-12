import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../domain/entities/financial_report.dart';

class InvoiceEvidencePanel extends StatelessWidget {
  const InvoiceEvidencePanel({
    required this.selectedResult,
    this.stripeTestClockId,
    this.stripeCustomerId,
    this.stripeSubscriptionId,
    this.stripeEvidence,
    super.key,
  });

  final VerificationResultItem? selectedResult;
  final String? stripeTestClockId;
  final String? stripeCustomerId;
  final String? stripeSubscriptionId;
  final Map<String, dynamic>? stripeEvidence;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ev = selectedResult?.evidence ?? const <String, dynamic>{};
    final invoiceId =
        selectedResult?.stripeInvoiceId ??
        ev['stripe_invoice_id'] as String? ??
        ev['id'] as String?;
    final currency =
        (ev['currency'] as String? ?? selectedResult?.currency ?? 'USD')
            .toUpperCase();

    String fmtMinor(dynamic raw) {
      if (raw is num) {
        return AppFormatters.formatCurrencyMinor(
          raw.toInt(),
          currency: currency,
        );
      }
      return '—';
    }

    final lines = (ev['lines'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);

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
              SectionHeader(
                title: 'Stripe Invoice Evidence',
                subtitle: selectedResult == null
                    ? 'Select an assertion row above to inspect its persisted Stripe invoice evidence'
                    : 'Persisted Stripe sandbox invoice for "${selectedResult!.assertionKey}"',
              ),
              if (invoiceId != null)
                AppSecondaryButton(
                  label: 'Copy Invoice ID',
                  icon: Icons.copy_outlined,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: invoiceId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Copied $invoiceId')),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (selectedResult == null || ev.isEmpty)
            Text(
              selectedResult == null
                  ? 'Click "Inspect" on any financial verification row to view the exact Stripe invoice payload, line items, and discount breakdown.'
                  : 'No Stripe invoice evidence was attached to this assertion.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.secondaryText,
              ),
            )
          else ...[
            Wrap(
              spacing: AppSpacing.xl,
              runSpacing: AppSpacing.md,
              children: [
                _EvItem(label: 'Stripe Invoice ID', value: invoiceId ?? '—'),
                _EvItem(
                  label: 'Invoice Number',
                  value: ev['number']?.toString() ?? '—',
                ),
                _EvItem(
                  label: 'Customer ID',
                  value: ev['customer']?.toString() ?? stripeCustomerId ?? '—',
                ),
                _EvItem(
                  label: 'Subscription ID',
                  value:
                      ev['subscription']?.toString() ??
                      stripeSubscriptionId ??
                      '—',
                ),
                _EvItem(
                  label: 'Test Clock ID',
                  value: stripeTestClockId ?? '—',
                ),
                _EvItem(
                  label: 'Invoice Status',
                  value: ev['status']?.toString() ?? '—',
                ),
                _EvItem(
                  label: 'Billing Reason',
                  value: ev['billing_reason']?.toString() ?? '—',
                ),
                _EvItem(label: 'Currency', value: currency),
                _EvItem(
                  label: 'Subtotal',
                  value: fmtMinor(ev['subtotal_minor'] ?? ev['subtotal']),
                ),
                _EvItem(
                  label: 'Discount Amount',
                  value: fmtMinor(
                    ev['discount_amount_minor'] ?? ev['total_discount_amount'],
                  ),
                ),
                _EvItem(
                  label: 'Invoice Total',
                  value: fmtMinor(ev['total_minor'] ?? ev['total']),
                ),
                _EvItem(
                  label: 'Amount Due',
                  value: fmtMinor(ev['amount_due_minor'] ?? ev['amount_due']),
                ),
                _EvItem(
                  label: 'Amount Paid (Collected)',
                  value: fmtMinor(ev['amount_paid_minor'] ?? ev['amount_paid']),
                ),
                if (stripeEvidence?['retrieved_at'] != null)
                  _EvItem(
                    label: 'Retrieved At',
                    value: stripeEvidence!['retrieved_at'].toString(),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Note: Invoice Total reflects the billed amount on the simulated Stripe invoice, which is tracked separately from collected customer payment (Amount Paid).',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Invoice Line Items',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          line['description']?.toString() ??
                              line['id']?.toString() ??
                              'Line item',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                      Text(
                        fmtMinor(line['amount_minor'] ?? line['amount']),
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _EvItem extends StatelessWidget {
  const _EvItem({required this.label, required this.value});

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
