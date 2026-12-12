import 'package:flutter/material.dart';

import '../../../../shared/widgets/status_badge.dart';

class TestSuiteStatusBadge extends StatelessWidget {
  const TestSuiteStatusBadge({required this.status, super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      'draft' => const StatusBadge(label: 'Draft', tone: StatusTone.neutral),
      'analyzing' => const StatusBadge(
        label: 'Analyzing',
        tone: StatusTone.info,
      ),
      'needs_clarification' => const StatusBadge(
        label: 'Needs Clarification',
        tone: StatusTone.warning,
      ),
      'ready_for_review' => const StatusBadge(
        label: 'Ready for Review',
        tone: StatusTone.info,
      ),
      'approved' => const StatusBadge(
        label: 'Approved',
        tone: StatusTone.success,
      ),
      'failed' => const StatusBadge(label: 'Failed', tone: StatusTone.error),
      _ => StatusBadge(label: status, tone: StatusTone.neutral),
    };
  }
}
