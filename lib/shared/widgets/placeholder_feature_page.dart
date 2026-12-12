import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/layout_widgets.dart';
import '../../../../shared/widgets/state_views.dart';

class PlaceholderFeaturePage extends StatelessWidget {
  const PlaceholderFeaturePage({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.description,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String description;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: title,
            subtitle: subtitle,
            trailing: const SandboxEnvironmentLabel(label: 'Sandbox Workspace'),
          ),
          const SizedBox(height: AppSpacing.xl),
          ContentCard(
            child: AppEmptyState(
              icon: icon,
              title: '$title module ready',
              description: description,
            ),
          ),
        ],
      ),
    );
  }
}
