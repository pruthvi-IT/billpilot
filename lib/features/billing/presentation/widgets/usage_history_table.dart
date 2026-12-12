import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/entities/billing_entities.dart';

class UsageHistoryTable extends StatelessWidget {
  const UsageHistoryTable({
    required this.events,
    required this.selectedStatus,
    required this.onStatusChanged,
    required this.onViewExecutionReport,
    this.errorMessage,
    super.key,
  });

  final List<UsageEventItem> events;
  final String? selectedStatus;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<String> onViewExecutionReport;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isMobile = ResponsiveBreakpoints.of(context) == ScreenSize.mobile;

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
                title: 'Usage History',
                subtitle:
                    'Auditable record of billable test executions reported to Stripe Billing Meters',
              ),
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: selectedStatus,
                  items: const [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Usage Statuses'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'reported',
                      child: Text('Reported'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'pending',
                      child: Text('Pending'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'failed',
                      child: Text('Failed'),
                    ),
                  ],
                  onChanged: onStatusChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (errorMessage != null)
            Text(
              'Unable to load usage events: $errorMessage',
              style: textTheme.bodySmall?.copyWith(color: AppColors.error),
            )
          else if (events.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: AppEmptyState(
                icon: Icons.bolt_outlined,
                title: 'No billable usage events yet',
                description:
                    'Completed financial verification runs will appear here once recorded.',
              ),
            )
          else if (isMobile)
            Column(
              children: [
                for (var i = 0; i < events.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.lg),
                  _MobileUsageTile(
                    event: events[i],
                    onViewReport: () =>
                        onViewExecutionReport(events[i].executionId),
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
                    0: FlexColumnWidth(1.6),
                    1: FlexColumnWidth(1.5),
                    2: FlexColumnWidth(0.9),
                    3: FlexColumnWidth(1.1),
                    4: FlexColumnWidth(1.2),
                    5: FlexColumnWidth(1.4),
                    6: FlexColumnWidth(1.3),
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
                        _headerCell(context, 'Event ID'),
                        _headerCell(context, 'Execution ID'),
                        _headerCell(context, 'Qty'),
                        _headerCell(context, 'Charge'),
                        _headerCell(context, 'Status'),
                        _headerCell(context, 'Reported At'),
                        _headerCell(context, 'Action'),
                      ],
                    ),
                    for (final ev in events)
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
                            child: Text(
                              ev.stripeEventIdentifier,
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              ev.executionId.substring(0, 8),
                              style: textTheme.bodySmall,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              '${ev.quantity}',
                              style: textTheme.bodySmall,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              AppFormatters.formatCurrencyMinor(
                                ev.totalChargeMinor,
                                currency: ev.currency,
                              ),
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: _usageStatusBadge(ev.status),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              ev.reportedAt != null
                                  ? AppFormatters.formatDateTime(ev.reportedAt!)
                                  : AppFormatters.formatDateTime(ev.createdAt),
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
                                  onViewExecutionReport(ev.executionId),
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

class _MobileUsageTile extends StatelessWidget {
  const _MobileUsageTile({required this.event, required this.onViewReport});

  final UsageEventItem event;
  final VoidCallback onViewReport;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          event.stripeEventIdentifier,
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        _usageStatusBadge(event.status),
        const SizedBox(height: 4),
        Text(
          '${event.quantity} × ${AppFormatters.formatCurrencyMinor(event.unitPriceMinor, currency: event.currency)} · '
          '${AppFormatters.formatDateTime(event.reportedAt ?? event.createdAt)}',
          style: textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: onViewReport,
          child: const Text('View Report'),
        ),
      ],
    );
  }
}

Widget _usageStatusBadge(String status) {
  return switch (status) {
    'reported' => StatusBadge.fromBillingStatus(BillingStatus.reported),
    'failed' => StatusBadge.fromBillingStatus(BillingStatus.failed),
    _ => StatusBadge.fromBillingStatus(BillingStatus.pending),
  };
}
