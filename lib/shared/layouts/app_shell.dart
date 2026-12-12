import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/route_names.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/responsive.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/auth/presentation/cubit/auth_state.dart';
import '../widgets/state_views.dart';
import 'app_header.dart';
import 'app_sidebar.dart';

class AppShell extends StatefulWidget {
  const AppShell({required this.currentRoute, required this.child, super.key});

  final String currentRoute;
  final Widget child;

  static const List<SidebarNavItem> navItems = [
    SidebarNavItem(
      label: 'Overview',
      route: RouteNames.dashboard,
      icon: Icons.dashboard_outlined,
    ),
    SidebarNavItem(
      label: 'Projects',
      route: RouteNames.projects,
      icon: Icons.folder_outlined,
    ),
    SidebarNavItem(
      label: 'Simulations',
      route: RouteNames.simulations,
      icon: Icons.science_outlined,
    ),
    SidebarNavItem(
      label: 'Reports',
      route: RouteNames.reports,
      icon: Icons.assessment_outlined,
    ),
    SidebarNavItem(
      label: 'Billing',
      route: RouteNames.billing,
      icon: Icons.credit_card_outlined,
    ),
  ];

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String _titleForRoute(String route) {
    for (final item in AppShell.navItems) {
      if (route.startsWith(item.route)) return item.label;
    }
    return 'BillPilot';
  }

  Future<void> _confirmAndLogout() async {
    final confirmed = await showAppConfirmationDialog(
      context,
      title: 'Sign out of BillPilot',
      message:
          'Your in-memory session will be cleared and you will need to sign in again.',
      confirmLabel: 'Sign out',
    );
    if (confirmed && mounted) {
      context.read<AuthCubit>().logout();
    }
  }

  void _navigateTo(String route) {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final expanded = ResponsiveBreakpoints.isExpandedSidebar(context);
    final authState = context.watch<AuthCubit>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;

    final sidebar = AppSidebar(
      items: AppShell.navItems,
      currentRoute: widget.currentRoute,
      user: user,
      onNavigate: _navigateTo,
      onLogout: _confirmAndLogout,
    );

    return Scaffold(
      key: _scaffoldKey,
      drawer: expanded ? null : Drawer(child: sidebar),
      body: Row(
        children: [
          if (expanded) sidebar,
          Expanded(
            child: Column(
              children: [
                AppHeader(
                  title: _titleForRoute(widget.currentRoute),
                  showMenuButton: !expanded,
                  user: user,
                  onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
                  onLogout: _confirmAndLogout,
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(
                      expanded ? AppSpacing.xxl : AppSpacing.lg,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1200),
                        child: widget.child,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
